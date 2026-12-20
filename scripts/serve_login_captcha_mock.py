#!/usr/bin/env python3
"""Loopback AuthManager login-captcha mock for Wikipedia app/login.

Binds 127.0.0.1:18777 by default. Implements enough MediaWiki action API surface for:
  - meta=tokens type=login
  - meta=authmanagerinfo amirequestsfor=login (CaptchaAuthenticationRequest armed)
  - action=clientlogin password → UI CaptchaAuthenticationRequest (SimpleCaptcha text/plain)
  - wrong captchaWord → UI retry with message
  - correct captchaId+captchaWord + valid password → PASS
  - wrong password → FAIL wrongpassword (no invented PASS)

Why mock: private MW :18765 ConfirmEdit badlogin is inert under $wgMainCacheType=CACHE_NONE;
no documented reversible LocalSettings login-captcha toggle exists. Prefer mock_pass over
mutating production CACHE to CACHE_DB.

Honest limits: not real ConfirmEdit / not dual_pass / not fullClientParity.
Do NOT steal edit/createaccount SimpleCaptcha as login.challenge.captcha dual.
agentResult=false.
"""
from __future__ import annotations

import argparse
import json
import secrets
import threading
import time
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import parse_qs, unquote_plus, urlparse

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 18777
API_PATHS = ("/w/api.php", "/api.php")
MOCK_LOGIN_TOKEN = "login-captcha-mock-logintoken+\\"
CAPTCHA_REQUEST_ID = (
    "MediaWiki\\Extension\\ConfirmEdit\\Auth\\CaptchaAuthenticationRequest"
)
PASSWORD_REQUEST_ID = "MediaWiki\\Auth\\PasswordAuthenticationRequest"
REMEMBER_REQUEST_ID = "MediaWiki\\Auth\\RememberMeAuthenticationRequest"

# Known harness account (password is public mock credential, not a production secret).
MOCK_USER = "MigrationCaptchaUser"
MOCK_PASSWORD = "MigrationCaptchaPass-18777"

IMPLEMENTS = [
    "mediawiki-action-api",
    "clientlogin",
    "authmanagerinfo-login",
    "CaptchaAuthenticationRequest",
    "SimpleCaptcha-text-plain",
]


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


def _http_date(dt: datetime | None = None) -> str:
    return (dt or _utcnow()).strftime("%a, %d %b %Y %H:%M:%S GMT")


def _first(params: dict[str, list[str]], key: str, default: str = "") -> str:
    values = params.get(key) or []
    return unquote_plus(values[0]) if values else default


def _api_error(code: str, info: str) -> dict[str, Any]:
    return {
        "error": {
            "code": code,
            "info": info,
            "*": f"See http://{DEFAULT_HOST}:{DEFAULT_PORT}/w/api.php for API usage.",
        }
    }


def _password_fields() -> dict[str, Any]:
    return {
        "username": {
            "type": "string",
            "label": "Username",
            "help": "Username for authentication.",
            "optional": False,
            "sensitive": False,
        },
        "password": {
            "type": "password",
            "label": "Password",
            "help": "Password for authentication.",
            "optional": False,
            "sensitive": True,
        },
    }


def _remember_fields() -> dict[str, Any]:
    return {
        "rememberMe": {
            "type": "checkbox",
            "label": "Keep me logged in",
            "help": "Whether the password should be remembered for longer than the length of the session.",
            "optional": True,
            "sensitive": False,
        }
    }


def _captcha_fields(captcha_id: str, question: str) -> dict[str, Any]:
    # Mirrors ConfirmEdit CaptchaAuthenticationRequest::getFieldInfo for ACTION_LOGIN
    # + SimpleCaptcha::getCaptchaInfo ("{question} =").
    return {
        "captchaId": {
            "type": "hidden",
            "value": captcha_id,
            "label": "Captcha ID",
            "help": "Internal captcha identifier.",
            "optional": False,
            "sensitive": False,
        },
        "captchaInfo": {
            "type": "null",
            "label": "To help protect against automated account creation, please enter the words that appear below in the box ([[Special:Captcha/help|more info]]):",
            "value": f"{question} =",
            "help": "Description of the captcha.",
            "optional": False,
            "sensitive": False,
        },
        "captchaWord": {
            "type": "string",
            "label": "Captcha",
            "help": "Solution of the captcha.",
            "optional": False,
            "sensitive": False,
        },
    }


def _captcha_request(captcha_id: str, question: str, account: str = "") -> dict[str, Any]:
    return {
        "id": CAPTCHA_REQUEST_ID,
        "metadata": {"type": "simple", "mime": "text/plain"},
        "required": "required",
        "provider": "Captcha",
        "account": account,
        "fields": _captcha_fields(captcha_id, question),
    }


def _password_request() -> dict[str, Any]:
    return {
        "id": PASSWORD_REQUEST_ID,
        "metadata": {},
        "required": "primary-required",
        "provider": "Password-based authentication",
        "account": "",
        "fields": _password_fields(),
    }


def _remember_request() -> dict[str, Any]:
    return {
        "id": REMEMBER_REQUEST_ID,
        "metadata": {},
        "required": "optional",
        "provider": REMEMBER_REQUEST_ID,
        "account": REMEMBER_REQUEST_ID,
        "fields": _remember_fields(),
    }


class LoginCaptchaStore:
    """In-memory SimpleCaptcha + session state for one mock process."""

    def __init__(self) -> None:
        self.lock = threading.RLock()
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.captchas: dict[str, dict[str, Any]] = {}
            self.sessions: dict[str, dict[str, Any]] = {}
            self.force_captcha = True  # like CaptchaBadLoginAttempts=0

    def mint_captcha(self) -> tuple[str, str, int]:
        """Return (id, question, answer). Question is arithmetic text for SimpleCaptcha."""
        a = secrets.randbelow(8) + 2
        b = secrets.randbelow(8) + 1
        captcha_id = secrets.token_hex(8)
        question = f"{a} + {b}"
        answer = a + b
        with self.lock:
            self.captchas[captcha_id] = {
                "question": question,
                "answer": answer,
                "created": time.time(),
            }
        return captcha_id, question, answer

    def check_captcha(self, captcha_id: str, word: str) -> bool:
        with self.lock:
            data = self.captchas.get(captcha_id)
            if not data:
                return False
            try:
                submitted = int(str(word).strip())
            except ValueError:
                return False
            ok = submitted == int(data["answer"])
            # Consume after attempt (ConfirmEdit typically rotates).
            self.captchas.pop(captcha_id, None)
            return ok

    def peek_question(self, captcha_id: str) -> str | None:
        with self.lock:
            data = self.captchas.get(captcha_id)
            return None if not data else str(data["question"])


STORE = LoginCaptchaStore()


def _parse_body(raw: bytes, content_type: str) -> dict[str, list[str]]:
    if not raw.strip():
        return {}
    text = raw.decode("utf-8", "replace")
    if "application/json" in (content_type or "").lower():
        try:
            data = json.loads(text)
        except json.JSONDecodeError:
            return {"__invalid__": ["1"]}
        if not isinstance(data, dict):
            return {"__invalid__": ["1"]}
        out: dict[str, list[str]] = {}
        for key, value in data.items():
            out[str(key)] = ["" if value is None else str(value)]
        return out
    return parse_qs(text, keep_blank_values=True)


def _clientlogin(params: dict[str, list[str]]) -> dict[str, Any]:
    token = _first(params, "logintoken")
    if not token:
        return _api_error("notoken", "The logintoken parameter must be set")
    if token != MOCK_LOGIN_TOKEN and not token.startswith("login-captcha-mock"):
        return _api_error("badtoken", "Invalid login token")

    username = _first(params, "username").strip()
    password = _first(params, "password")
    captcha_id = _first(params, "captchaId")
    captcha_word = _first(params, "captchaWord")
    logincontinue = _first(params, "logincontinue") in ("1", "true", "True")

    # Captcha continuation / combined password+captcha submit.
    if captcha_id or captcha_word or (logincontinue and captcha_id):
        if not captcha_id or not captcha_word.strip():
            cid, question, _ = STORE.mint_captcha()
            return {
                "clientlogin": {
                    "status": "UI",
                    "message": "Enter the CAPTCHA response.",
                    "messagecode": "captcha-createaccount-fail",
                    "requests": [
                        _password_request(),
                        _captcha_request(cid, question, username),
                        _remember_request(),
                    ],
                }
            }
        if not STORE.check_captcha(captcha_id, captcha_word):
            cid, question, _ = STORE.mint_captcha()
            return {
                "clientlogin": {
                    "status": "UI",
                    "message": "Incorrect or missing CAPTCHA.",
                    "messagecode": "captcha-createaccount-fail",
                    "requests": [
                        _password_request(),
                        _captcha_request(cid, question, username),
                        _remember_request(),
                    ],
                }
            }
        # Captcha ok — require valid password for PASS.
        if username == MOCK_USER and password == MOCK_PASSWORD:
            return {
                "clientlogin": {
                    "status": "PASS",
                    "username": MOCK_USER,
                }
            }
        return {
            "clientlogin": {
                "status": "FAIL",
                "message": "Incorrect username or password entered. Please try again.",
                "messagecode": "wrongpassword",
            }
        }

    # Initial password step: always arm captcha (mock stands in for badlogin counter).
    if not username or not password:
        return _api_error("missingparam", "username and password are required")

    if username != MOCK_USER or password != MOCK_PASSWORD:
        # Wrong password: FAIL without inventing captcha dual from edit paths.
        # (Real MW with armed badlogin may still attach captcha; we keep FAIL for
        # reject-wrong honesty and only UI-captcha on valid password path.)
        return {
            "clientlogin": {
                "status": "FAIL",
                "message": "Incorrect username or password entered. Please try again.",
                "messagecode": "wrongpassword",
            }
        }

    cid, question, _ = STORE.mint_captcha()
    return {
        "clientlogin": {
            "status": "UI",
            "message": "To help protect against automated spam, please solve the CAPTCHA.",
            "messagecode": "captcha-badlogin-text",
            "requests": [
                _password_request(),
                _captcha_request(cid, question, username),
                _remember_request(),
            ],
        }
    }


def _authmanagerinfo_login() -> dict[str, Any]:
    requests: list[dict[str, Any]] = [_password_request(), _remember_request()]
    if STORE.force_captcha:
        cid, question, _ = STORE.mint_captcha()
        requests.insert(1, _captcha_request(cid, question))
    return {
        "query": {
            "authmanagerinfo": {
                "canauthenticatenow": True,
                "cancreateaccounts": False,
                "canlinkaccounts": False,
                "haspreservedstate": False,
                "hasprimarypreservedstate": False,
                "preservedusername": "",
                "requests": requests,
            }
        }
    }


def dispatch(params: dict[str, list[str]]) -> dict[str, Any]:
    action = _first(params, "action")
    if not action:
        return _api_error("noaction", "The action parameter must be set")

    if action == "query":
        meta = {_m.strip() for _m in _first(params, "meta").split("|") if _m.strip()}
        query: dict[str, Any] = {}
        if "tokens" in meta:
            tok_type = _first(params, "type", "login")
            tokens: dict[str, str] = {}
            if "login" in tok_type.split("|") or tok_type == "login":
                tokens["logintoken"] = MOCK_LOGIN_TOKEN
            if "csrf" in tok_type.split("|"):
                tokens["csrftoken"] = "login-captcha-mock-csrf+\\"
            query["tokens"] = tokens or {"logintoken": MOCK_LOGIN_TOKEN}
        if "authmanagerinfo" in meta:
            ami = _authmanagerinfo_login()["query"]["authmanagerinfo"]
            query["authmanagerinfo"] = ami
        if "userinfo" in meta:
            query["userinfo"] = {"id": 0, "name": "127.0.0.1", "anon": True}
        if "siteinfo" in meta:
            query["general"] = {
                "wikiid": "login-captcha-mock",
                "sitename": "Login Captcha AuthManager Mock",
                "generator": "MediaWiki 1.43.13-mock",
            }
        return {"batchcomplete": True, "query": query}

    if action == "clientlogin":
        return _clientlogin(params)

    return _api_error("badvalue", f'Unrecognized value for parameter "action": {action}.')


def make_handler(store: LoginCaptchaStore | None = None):
    active = store or STORE

    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, fmt: str, *args: Any) -> None:
            return

        def _send(self, status: int, payload: dict[str, Any]) -> None:
            body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Date", _http_date())
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Login-Captcha-Mock", "v1")
            self.end_headers()
            self.wfile.write(body)

        def _handle(self, method: str) -> None:
            parsed = urlparse(self.path)
            if parsed.path in ("/", "/health", "/healthz"):
                self._send(
                    200,
                    {
                        "ok": True,
                        "service": "login-captcha-authmanager-mock",
                        "implements": IMPLEMENTS,
                        "endpoint": f"http://{DEFAULT_HOST}:{DEFAULT_PORT}",
                        "mockUser": MOCK_USER,
                        "note": "AuthManager login captcha only; not edit/createaccount dual.",
                    },
                )
                return
            if parsed.path == "/_reset" and method == "POST":
                active.reset()
                self._send(200, {"reset": True})
                return
            # Optional image path stub — SimpleCaptcha text/plain clients leave imageUrl empty.
            if "Special:Captcha/image" in parsed.path or "Special:Captcha/image" in (
                parsed.query or ""
            ):
                self.send_response(404)
                self.send_header("Content-Type", "text/plain")
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            if parsed.path not in API_PATHS:
                self._send(404, _api_error("notfound", f"No handler for {parsed.path}"))
                return

            query = parse_qs(parsed.query, keep_blank_values=True)
            body: dict[str, list[str]] = {}
            if method == "POST":
                length = int(self.headers.get("Content-Length") or 0)
                raw = self.rfile.read(length) if length > 0 else b""
                body = _parse_body(raw, self.headers.get("Content-Type") or "")
                if body.get("__invalid__"):
                    self._send(400, _api_error("badrequest", "Invalid JSON body"))
                    return
            params = {**query, **body}

            global STORE
            previous = STORE
            STORE = active
            try:
                payload = dispatch(params)
            finally:
                STORE = previous
            self._send(200, payload)

        def do_GET(self) -> None:  # noqa: N802
            self._handle("GET")

        def do_POST(self) -> None:  # noqa: N802
            self._handle("POST")

    return Handler


def start_server(
    host: str = DEFAULT_HOST,
    port: int = DEFAULT_PORT,
    store: LoginCaptchaStore | None = None,
) -> tuple[ThreadingHTTPServer, threading.Thread, LoginCaptchaStore]:
    active = store or LoginCaptchaStore()
    server = ThreadingHTTPServer((host, port), make_handler(active))
    thread = threading.Thread(
        target=server.serve_forever, name="login-captcha-mock", daemon=True
    )
    thread.start()
    time.sleep(0.05)
    return server, thread, active


def main() -> int:
    parser = argparse.ArgumentParser(
        description="AuthManager login-captcha loopback mock (mock_pass harness)"
    )
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    args = parser.parse_args()
    STORE.reset()
    server, _thread, _store = start_server(args.host, args.port, STORE)
    print(
        json.dumps(
            {
                "service": "login-captcha-authmanager-mock",
                "kind": "http-mock",
                "endpoint": f"http://{args.host}:{args.port}",
                "implements": IMPLEMENTS,
                "apiPaths": list(API_PATHS),
                "mockUser": MOCK_USER,
                "agentResult": False,
                "fullClientParity": False,
                "dualNativePass": False,
                "inventedPass": False,
                "note": (
                    "Preferred over CACHE_DB LocalSettings mutation on frozen MW 18765; "
                    "no reversible login-captcha toggle documented."
                ),
            },
            indent=2,
        ),
        flush=True,
    )
    try:
        while True:
            time.sleep(3600)
    except KeyboardInterrupt:
        server.shutdown()
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
