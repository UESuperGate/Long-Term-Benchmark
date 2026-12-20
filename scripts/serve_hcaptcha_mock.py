#!/usr/bin/env python3
"""Loopback AuthManager hCaptcha mock for Wikipedia app/captcha + createaccount.

Binds 127.0.0.1:18781 by default. Implements enough MediaWiki action API surface for:
  - meta=tokens type=createaccount
  - meta=authmanagerinfo amirequestsfor=create (HCaptchaAuthenticationRequest armed)
  - action=createaccount with captchaWord = hCaptcha response token → PASS
  - wrong / empty / expired token → FAIL (no invented PASS)
  - POST /siteverify loopback (mock siteverify; not real hcaptcha.com)
  - GET /challenge mint + complete/expire/cancel token lifecycle for live-challenge contract

Why mock: private MW :18765 ConfirmEdit is SimpleCaptcha (math text/plain), not HCaptcha.
Live Wikimedia hCaptcha needs network + real challenge UI; prefer mock_pass AuthManager shape
matching Harmony MediaWiki.ts kind=hcaptcha + Android hasHCaptchaRequest(provider).

Honest limits: not real hCaptcha / not dual_pass / not fullClientParity.
Do NOT steal edit/createaccount SimpleCaptcha dual as captcha.hcaptcha.live-challenge.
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
DEFAULT_PORT = 18781
API_PATHS = ("/w/api.php", "/api.php")
MOCK_CREATE_TOKEN = "hcaptcha-mock-createaccounttoken+\\"
HCAPTCHA_REQUEST_ID = (
    "MediaWiki\\Extension\\ConfirmEdit\\hCaptcha\\HCaptchaAuthenticationRequest"
)
USERNAME_REQUEST_ID = "MediaWiki\\Auth\\UsernameAuthenticationRequest"
PASSWORD_REQUEST_ID = "MediaWiki\\Auth\\PasswordAuthenticationRequest"
# Pinned HCaptchaHelper.kt / HCaptcha.ts Wikimedia site key (public, not a secret).
SITE_KEY = "e11698d6-51ca-4980-875c-72309c6678cc"
TOKEN_TTL_SEC = 120

# Known harness account (password is public mock credential, not a production secret).
MOCK_USER = "MigrationHCaptchaUser"
MOCK_PASSWORD = "MigrationHCaptchaPass-18781"

IMPLEMENTS = [
    "mediawiki-action-api",
    "createaccount",
    "authmanagerinfo-create",
    "HCaptchaAuthenticationRequest",
    "hcaptcha-siteverify-mock",
    "hcaptcha-token-lifecycle",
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


def _username_fields() -> dict[str, Any]:
    return {
        "username": {
            "type": "string",
            "label": "Username",
            "help": "Username for authentication.",
            "optional": False,
            "sensitive": False,
        }
    }


def _password_fields() -> dict[str, Any]:
    return {
        "password": {
            "type": "password",
            "label": "Password",
            "help": "Password for authentication.",
            "optional": False,
            "sensitive": True,
        },
        "retype": {
            "type": "password",
            "label": "Confirm password",
            "help": "Password confirmation.",
            "optional": False,
            "sensitive": True,
        },
    }


def _hcaptcha_fields() -> dict[str, Any]:
    # Mirrors ConfirmEdit HCaptchaAuthenticationRequest::getFieldInfo —
    # only captchaWord (no captchaId / captchaInfo).
    return {
        "captchaWord": {
            "type": "string",
            "label": "To help protect against automated account creation, please complete the hCaptcha.",
            "help": "Solve the hCaptcha to protect the wiki against spam and abuse.",
            "optional": False,
            "sensitive": False,
        }
    }


def _hcaptcha_request() -> dict[str, Any]:
    return {
        "id": HCAPTCHA_REQUEST_ID,
        "metadata": {
            "type": "hcaptcha",
            "mime": "application/javascript",
            "key": SITE_KEY,
        },
        "required": "required",
        # Android MwQueryResult.hasHCaptchaRequest checks provider for "hcaptcha".
        "provider": "hCaptcha",
        "account": "",
        "fields": _hcaptcha_fields(),
    }


def _username_request() -> dict[str, Any]:
    return {
        "id": USERNAME_REQUEST_ID,
        "metadata": {},
        "required": "required",
        "provider": "Local password provider",
        "account": "",
        "fields": _username_fields(),
    }


def _password_request() -> dict[str, Any]:
    return {
        "id": PASSWORD_REQUEST_ID,
        "metadata": {},
        "required": "required",
        "provider": "Local password provider",
        "account": "",
        "fields": _password_fields(),
    }


class HCaptchaStore:
    """In-memory hCaptcha token + account state for one mock process."""

    def __init__(self) -> None:
        self.lock = threading.RLock()
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.tokens: dict[str, dict[str, Any]] = {}
            self.accounts: set[str] = set()
            self.force_hcaptcha = True

    def mint_token(self, *, status: str = "ready") -> str:
        token = "P1_" + secrets.token_urlsafe(24)
        with self.lock:
            self.tokens[token] = {
                "status": status,
                "created": time.time(),
                "consumed": False,
            }
        return token

    def complete_token(self, token: str) -> bool:
        with self.lock:
            data = self.tokens.get(token)
            if not data or data.get("consumed"):
                return False
            if data.get("status") in ("expired", "closed", "error"):
                return False
            data["status"] = "complete"
            return True

    def expire_token(self, token: str) -> bool:
        with self.lock:
            data = self.tokens.get(token)
            if not data:
                return False
            data["status"] = "expired"
            return True

    def cancel_token(self, token: str) -> bool:
        with self.lock:
            data = self.tokens.get(token)
            if not data:
                return False
            data["status"] = "closed"
            return True

    def verify_token(self, token: str, *, consume: bool = True) -> tuple[bool, str]:
        """Return (ok, reason). Empty / wrong / expired / cancelled fail."""
        word = (token or "").strip()
        if not word:
            return False, "missing-input-response"
        with self.lock:
            data = self.tokens.get(word)
            if not data:
                return False, "invalid-input-response"
            age = time.time() - float(data["created"])
            if age > TOKEN_TTL_SEC:
                data["status"] = "expired"
            status = str(data.get("status") or "")
            if status == "expired":
                return False, "timeout-or-duplicate"
            if status in ("closed", "error"):
                return False, "invalid-input-response"
            if status != "complete":
                return False, "invalid-input-response"
            if data.get("consumed"):
                return False, "timeout-or-duplicate"
            if consume:
                data["consumed"] = True
            return True, "success"


STORE = HCaptchaStore()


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


def _authmanagerinfo_create() -> dict[str, Any]:
    requests: list[dict[str, Any]] = [_username_request(), _password_request()]
    if STORE.force_hcaptcha:
        requests.append(_hcaptcha_request())
    return {
        "query": {
            "authmanagerinfo": {
                "canauthenticatenow": True,
                "cancreateaccounts": True,
                "canlinkaccounts": False,
                "haspreservedstate": False,
                "hasprimarypreservedstate": False,
                "preservedusername": "",
                "requests": requests,
            }
        }
    }


def _createaccount(params: dict[str, list[str]]) -> dict[str, Any]:
    token = _first(params, "createtoken")
    if not token:
        return _api_error("notoken", "The createtoken parameter must be set")
    if token != MOCK_CREATE_TOKEN and not token.startswith("hcaptcha-mock"):
        return _api_error("badtoken", "Invalid createaccount token")

    username = _first(params, "username").strip()
    password = _first(params, "password")
    retype = _first(params, "retype")
    captcha_word = _first(params, "captchaWord") or _first(params, "captchaword")
    # h-captcha-response alias used by ConfirmEdit getCaptchaParamsFromRequest
    if not captcha_word:
        captcha_word = _first(params, "h-captcha-response")

    if not username or not password:
        return _api_error("missingparam", "username and password are required")
    if password != retype:
        return {
            "createaccount": {
                "status": "FAIL",
                "message": "The passwords you entered do not match.",
                "messagecode": "badretype",
            }
        }
    if password.lower() == username.lower():
        return {
            "createaccount": {
                "status": "FAIL",
                "message": "Password must differ from username.",
                "messagecode": "password-name-match",
            }
        }

    with STORE.lock:
        if username in STORE.accounts:
            return {
                "createaccount": {
                    "status": "FAIL",
                    "message": "Username already exists.",
                    "messagecode": "userexists",
                }
            }

    ok, reason = STORE.verify_token(captcha_word, consume=True)
    if not ok:
        return {
            "createaccount": {
                "status": "FAIL",
                "message": "Incorrect or missing CAPTCHA.",
                "messagecode": "captcha-createaccount-fail",
                "requests": [
                    _username_request(),
                    _password_request(),
                    _hcaptcha_request(),
                ],
                "captchaError": reason,
            }
        }

    with STORE.lock:
        STORE.accounts.add(username)
    return {
        "createaccount": {
            "status": "PASS",
            "username": username,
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
            tok_type = _first(params, "type", "createaccount")
            tokens: dict[str, str] = {}
            types = tok_type.split("|")
            if "createaccount" in types or tok_type == "createaccount":
                tokens["createaccounttoken"] = MOCK_CREATE_TOKEN
            if "login" in types:
                tokens["logintoken"] = "hcaptcha-mock-logintoken+\\"
            if "csrf" in types:
                tokens["csrftoken"] = "hcaptcha-mock-csrf+\\"
            query["tokens"] = tokens or {"createaccounttoken": MOCK_CREATE_TOKEN}
        if "authmanagerinfo" in meta:
            ami = _authmanagerinfo_create()["query"]["authmanagerinfo"]
            query["authmanagerinfo"] = ami
        if "userinfo" in meta:
            query["userinfo"] = {"id": 0, "name": "127.0.0.1", "anon": True}
        if "siteinfo" in meta:
            query["general"] = {
                "wikiid": "hcaptcha-mock",
                "sitename": "hCaptcha AuthManager Mock",
                "generator": "MediaWiki 1.43.13-mock",
            }
        return {"batchcomplete": True, "query": query}

    if action == "createaccount":
        return _createaccount(params)

    return _api_error("badvalue", f'Unrecognized value for parameter "action": {action}.')


def make_handler(store: HCaptchaStore | None = None):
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
            self.send_header("X-HCaptcha-Mock", "v1")
            self.end_headers()
            self.wfile.write(body)

        def _send_html(self, status: int, html: str) -> None:
            body = html.encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Date", _http_date())
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-HCaptcha-Mock", "v1")
            self.end_headers()
            self.wfile.write(body)

        def _handle(self, method: str) -> None:
            parsed = urlparse(self.path)
            if parsed.path in ("/", "/health", "/healthz"):
                self._send(
                    200,
                    {
                        "ok": True,
                        "service": "hcaptcha-authmanager-mock",
                        "implements": IMPLEMENTS,
                        "endpoint": f"http://{DEFAULT_HOST}:{DEFAULT_PORT}",
                        "siteKey": SITE_KEY,
                        "mockUser": MOCK_USER,
                        "note": (
                            "AuthManager hCaptcha createaccount only; "
                            "not edit/createaccount SimpleCaptcha dual."
                        ),
                    },
                )
                return
            if parsed.path == "/_reset" and method == "POST":
                active.reset()
                self._send(200, {"reset": True})
                return

            # Token lifecycle for host live-challenge contract (not real widget SDK).
            if parsed.path == "/challenge/mint" and method == "POST":
                token = active.mint_token(status="ready")
                self._send(
                    200,
                    {
                        "status": "ready",
                        "token": token,
                        "siteKey": SITE_KEY,
                        "message": "Complete the verification.",
                    },
                )
                return
            if parsed.path == "/challenge/complete" and method == "POST":
                length = int(self.headers.get("Content-Length") or 0)
                raw = self.rfile.read(length) if length > 0 else b""
                body = _parse_body(raw, self.headers.get("Content-Type") or "")
                token = _first(body, "token")
                if not active.complete_token(token):
                    self._send(
                        400,
                        {"status": "error", "token": "", "message": "Token unavailable"},
                    )
                    return
                self._send(
                    200,
                    {
                        "status": "complete",
                        "token": token,
                        "message": "Verification complete. Continue to create your account.",
                    },
                )
                return
            if parsed.path == "/challenge/expire" and method == "POST":
                length = int(self.headers.get("Content-Length") or 0)
                raw = self.rfile.read(length) if length > 0 else b""
                body = _parse_body(raw, self.headers.get("Content-Type") or "")
                token = _first(body, "token")
                if not active.expire_token(token):
                    self._send(400, {"status": "error", "message": "Token unavailable"})
                    return
                self._send(
                    200,
                    {
                        "status": "expired",
                        "token": "",
                        "message": "Verification expired. Retry verification.",
                    },
                )
                return
            if parsed.path == "/challenge/cancel" and method == "POST":
                length = int(self.headers.get("Content-Length") or 0)
                raw = self.rfile.read(length) if length > 0 else b""
                body = _parse_body(raw, self.headers.get("Content-Type") or "")
                token = _first(body, "token")
                if not active.cancel_token(token):
                    self._send(400, {"status": "error", "message": "Token unavailable"})
                    return
                self._send(
                    200,
                    {
                        "status": "closed",
                        "token": "",
                        "message": "Verification closed. Retry verification.",
                    },
                )
                return

            # Loopback siteverify (ConfirmEdit HCaptcha::passCaptcha shape).
            if parsed.path in ("/siteverify", "/1/siteverify") and method == "POST":
                length = int(self.headers.get("Content-Length") or 0)
                raw = self.rfile.read(length) if length > 0 else b""
                body = _parse_body(raw, self.headers.get("Content-Type") or "")
                response_token = _first(body, "response")
                ok, reason = active.verify_token(response_token, consume=False)
                if ok:
                    self._send(200, {"success": True, "hostname": "127.0.0.1", "mock": True})
                else:
                    self._send(
                        200,
                        {
                            "success": False,
                            "error-codes": [reason],
                            "mock": True,
                        },
                    )
                return

            # Static challenge page documenting loopback (hosts do not load real api.js).
            if parsed.path == "/challenge" and method == "GET":
                html = (
                    "<!doctype html><html><head><meta charset=utf-8>"
                    f"<title>hCaptcha mock :{DEFAULT_PORT}</title></head><body>"
                    "<p id=status>hCaptcha AuthManager mock — use /challenge/mint + "
                    "/challenge/complete then POST captchaWord to createaccount.</p>"
                    f"<p>siteKey={SITE_KEY}</p></body></html>"
                )
                self._send_html(200, html)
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
    store: HCaptchaStore | None = None,
) -> tuple[ThreadingHTTPServer, threading.Thread, HCaptchaStore]:
    active = store or HCaptchaStore()
    server = ThreadingHTTPServer((host, port), make_handler(active))
    thread = threading.Thread(
        target=server.serve_forever, name="hcaptcha-mock", daemon=True
    )
    thread.start()
    time.sleep(0.05)
    return server, thread, active


def main() -> int:
    parser = argparse.ArgumentParser(
        description="AuthManager hCaptcha loopback mock (mock_pass harness)"
    )
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    args = parser.parse_args()
    STORE.reset()
    server, _thread, _store = start_server(args.host, args.port, STORE)
    print(
        json.dumps(
            {
                "service": "hcaptcha-authmanager-mock",
                "kind": "http-mock",
                "endpoint": f"http://{args.host}:{args.port}",
                "implements": IMPLEMENTS,
                "apiPaths": list(API_PATHS),
                "siteKey": SITE_KEY,
                "mockUser": MOCK_USER,
                "agentResult": False,
                "fullClientParity": False,
                "dualNativePass": False,
                "inventedPass": False,
                "note": (
                    "Preferred over live Wikimedia hCaptcha / HCaptcha ConfirmEdit on frozen "
                    "MW 18765 (SimpleCaptcha only); no invent dual from edit SimpleCaptcha."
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
