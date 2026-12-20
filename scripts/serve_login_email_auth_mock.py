#!/usr/bin/env python3
"""Loopback AuthManager email-token mock for Wikipedia app/login.

Binds 127.0.0.1:18778 by default. Implements enough MediaWiki action API surface for:
  - meta=tokens type=login
  - meta=authmanagerinfo amirequestsfor=login
  - action=clientlogin password → UI EmailAuthAuthenticationRequest (field token)
  - wrong token + logincontinue → UI retry
  - correct token + logincontinue → PASS
  - wrong password → FAIL wrongpassword (no invented PASS)

Why mock: EmailAuth extension absent on frozen MW :18765; $wgPasswordSender="" / no SMTP.
Prefer mock_pass AuthManager shape matching Harmony Authentication.ts kind:'email'
(params.token) over installing EmailAuth or claiming real mail dual.

Honest limits: not real EmailAuth / not dual_pass / not fullClientParity / no real MW SMTP.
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
DEFAULT_PORT = 18778
API_PATHS = ("/w/api.php", "/api.php")
MOCK_LOGIN_TOKEN = "login-email-auth-mock-logintoken+\\"
EMAIL_REQUEST_ID = "MediaWiki\\Extension\\EmailAuth\\EmailAuthAuthenticationRequest"
PASSWORD_REQUEST_ID = "MediaWiki\\Auth\\PasswordAuthenticationRequest"
REMEMBER_REQUEST_ID = "MediaWiki\\Auth\\RememberMeAuthenticationRequest"

# Known harness account (password/token are public mock credentials, not production secrets).
MOCK_USER = "MigrationEmailAuthUser"
MOCK_PASSWORD = "MigrationEmailAuthPass-18778"
MOCK_EMAIL_TOKEN = "18778001"

IMPLEMENTS = [
    "mediawiki-action-api",
    "clientlogin",
    "authmanagerinfo-login",
    "EmailAuthAuthenticationRequest",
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


def _email_fields() -> dict[str, Any]:
    # Mirrors EmailAuthAuthenticationRequest field shape consumed by
    # Harmony authParameters(kind='email') → params.token + logincontinue=1.
    return {
        "token": {
            "type": "string",
            "label": "Verification code",
            "help": "Enter the verification code that was sent to your email.",
            "optional": False,
            "sensitive": False,
        }
    }


def _email_request(account: str = "") -> dict[str, Any]:
    return {
        "id": EMAIL_REQUEST_ID,
        "metadata": {},
        "required": "required",
        "provider": "Email authentication",
        "account": account,
        "fields": _email_fields(),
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


class LoginEmailAuthStore:
    """In-memory email-token + session state for one mock process."""

    def __init__(self) -> None:
        self.lock = threading.RLock()
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.pending: dict[str, dict[str, Any]] = {}
            self.issued_token = MOCK_EMAIL_TOKEN
            self.force_email = True

    def begin_challenge(self, username: str) -> str:
        with self.lock:
            sid = secrets.token_hex(8)
            self.pending[sid] = {
                "username": username,
                "token": self.issued_token,
                "created": time.time(),
            }
            return self.issued_token

    def check_token(self, username: str, token: str) -> bool:
        with self.lock:
            expected = self.issued_token
            return bool(username) and token.strip() == expected


STORE = LoginEmailAuthStore()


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
    if token != MOCK_LOGIN_TOKEN and not token.startswith("login-email-auth-mock"):
        return _api_error("badtoken", "Invalid login token")

    username = _first(params, "username").strip()
    password = _first(params, "password")
    email_token = _first(params, "token")
    logincontinue = _first(params, "logincontinue") in ("1", "true", "True")

    # Email continue step (Harmony kind=email → logincontinue + token).
    if logincontinue or email_token:
        if not email_token.strip():
            return {
                "clientlogin": {
                    "status": "UI",
                    "message": "Enter the verification code that was sent to your email.",
                    "messagecode": "emailauth-login-text",
                    "requests": [
                        _email_request(username or MOCK_USER),
                        _remember_request(),
                    ],
                }
            }
        account = username or MOCK_USER
        if not STORE.check_token(account, email_token):
            return {
                "clientlogin": {
                    "status": "UI",
                    "message": "Verification failed.",
                    "messagecode": "emailauth-login-failed",
                    "requests": [
                        _email_request(account),
                        _remember_request(),
                    ],
                }
            }
        return {
            "clientlogin": {
                "status": "PASS",
                "username": MOCK_USER,
            }
        }

    # Initial password step: arm EmailAuth UI when credentials match.
    if not username or not password:
        return _api_error("missingparam", "username and password are required")

    if username != MOCK_USER or password != MOCK_PASSWORD:
        return {
            "clientlogin": {
                "status": "FAIL",
                "message": "Incorrect username or password entered. Please try again.",
                "messagecode": "wrongpassword",
            }
        }

    STORE.begin_challenge(username)
    return {
        "clientlogin": {
            "status": "UI",
            "message": "Enter the verification code that was sent to your email.",
            "messagecode": "emailauth-login-text",
            "requests": [
                _email_request(username),
                _remember_request(),
            ],
        }
    }


def _authmanagerinfo_login() -> dict[str, Any]:
    requests: list[dict[str, Any]] = [_password_request(), _remember_request()]
    if STORE.force_email:
        requests.insert(1, _email_request())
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
                tokens["csrftoken"] = "login-email-auth-mock-csrf+\\"
            query["tokens"] = tokens or {"logintoken": MOCK_LOGIN_TOKEN}
        if "authmanagerinfo" in meta:
            ami = _authmanagerinfo_login()["query"]["authmanagerinfo"]
            query["authmanagerinfo"] = ami
        if "userinfo" in meta:
            query["userinfo"] = {"id": 0, "name": "127.0.0.1", "anon": True}
        if "siteinfo" in meta:
            query["general"] = {
                "wikiid": "login-email-auth-mock",
                "sitename": "Login EmailAuth AuthManager Mock",
                "generator": "MediaWiki 1.43.13-mock",
            }
        return {"batchcomplete": True, "query": query}

    if action == "clientlogin":
        return _clientlogin(params)

    return _api_error("badvalue", f'Unrecognized value for parameter "action": {action}.')


def make_handler(store: LoginEmailAuthStore | None = None):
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
            self.send_header("X-Login-Email-Auth-Mock", "v1")
            self.end_headers()
            self.wfile.write(body)

        def _handle(self, method: str) -> None:
            parsed = urlparse(self.path)
            if parsed.path in ("/", "/health", "/healthz"):
                self._send(
                    200,
                    {
                        "ok": True,
                        "service": "login-email-auth-authmanager-mock",
                        "implements": IMPLEMENTS,
                        "endpoint": f"http://{DEFAULT_HOST}:{DEFAULT_PORT}",
                        "mockUser": MOCK_USER,
                        "note": (
                            "AuthManager EmailAuthAuthenticationRequest only; "
                            "not real EmailAuth extension / not MW SMTP."
                        ),
                    },
                )
                return
            if parsed.path == "/_reset" and method == "POST":
                active.reset()
                self._send(200, {"reset": True})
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
    store: LoginEmailAuthStore | None = None,
) -> tuple[ThreadingHTTPServer, threading.Thread, LoginEmailAuthStore]:
    active = store or LoginEmailAuthStore()
    server = ThreadingHTTPServer((host, port), make_handler(active))
    thread = threading.Thread(
        target=server.serve_forever, name="login-email-auth-mock", daemon=True
    )
    thread.start()
    time.sleep(0.05)
    return server, thread, active


def main() -> int:
    parser = argparse.ArgumentParser(
        description="AuthManager login email-token loopback mock (mock_pass harness)"
    )
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    args = parser.parse_args()
    STORE.reset()
    server, _thread, _store = start_server(args.host, args.port, STORE)
    print(
        json.dumps(
            {
                "service": "login-email-auth-authmanager-mock",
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
                    "EmailAuth absent on frozen MW 18765; no SMTP. "
                    "mock_pass AuthManager shape only — not real mail dual."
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
