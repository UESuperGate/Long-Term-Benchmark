#!/usr/bin/env python3
"""Loopback AuthManager in-login password-reset mock for Wikipedia app/login.

Binds 127.0.0.1:18779 by default. Implements enough MediaWiki action API surface for:
  - meta=tokens type=login
  - meta=authmanagerinfo amirequestsfor=login
  - action=clientlogin with temporary password → UI PasswordAuthenticationRequest
    (password + retype) — Harmony authChallenge maps this to kind:'password-reset'
  - matching new password + retype → PASS
  - mismatched retype → FAIL (server-side; client also checks)
  - wrong temporary password → FAIL wrongpassword

Also exposes an honest TERMINAL stub for Special:PasswordReset / resetpassword email
delivery (no SMTP; mirrors frozen MW :18765 $wgPasswordSender="").

Why mock: in-login TemporaryPassword → new-password UI needs inject tooling on real MW;
Special email path is dead without SMTP. Prefer mock_pass AuthManager shape over
claiming real mail dual.

Honest limits: not real TemporaryPasswordPrimaryAuthenticationProvider /
not dual_pass / not fullClientParity / no real MW SMTP.
agentResult=false.
"""
from __future__ import annotations

import argparse
import json
import threading
import time
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import parse_qs, unquote_plus, urlparse

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 18779
API_PATHS = ("/w/api.php", "/api.php")
MOCK_LOGIN_TOKEN = "login-password-reset-mock-logintoken+\\"
PASSWORD_REQUEST_ID = "MediaWiki\\Auth\\PasswordAuthenticationRequest"
REMEMBER_REQUEST_ID = "MediaWiki\\Auth\\RememberMeAuthenticationRequest"

# Known harness account: temporary password triggers reset UI (public mock credentials).
MOCK_USER = "MigrationTempPasswordUser"
MOCK_TEMP_PASSWORD = "MigrationTempPass-18779"
MOCK_NEW_PASSWORD = "MigrationNewPass-18779"

IMPLEMENTS = [
    "mediawiki-action-api",
    "clientlogin",
    "authmanagerinfo-login",
    "PasswordAuthenticationRequest-reset",
    "temporary-password-inject-mock",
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


def _password_fields(*, require_retype: bool = False) -> dict[str, Any]:
    fields: dict[str, Any] = {
        "username": {
            "type": "string",
            "label": "Username",
            "help": "Username for authentication.",
            "optional": False,
            "sensitive": False,
        },
        "password": {
            "type": "password",
            "label": "New password" if require_retype else "Password",
            "help": (
                "New password to set after temporary-password login."
                if require_retype
                else "Password for authentication."
            ),
            "optional": False,
            "sensitive": True,
        },
    }
    if require_retype:
        fields["retype"] = {
            "type": "password",
            "label": "Retype password",
            "help": "Enter the same password again.",
            "optional": False,
            "sensitive": True,
        }
    return fields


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


def _password_request(*, require_retype: bool = False, account: str = "") -> dict[str, Any]:
    return {
        "id": PASSWORD_REQUEST_ID,
        "metadata": {"temporaryPassword": True} if require_retype else {},
        "required": "required" if require_retype else "primary-required",
        "provider": "Password-based authentication",
        "account": account,
        "fields": _password_fields(require_retype=require_retype),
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


class LoginPasswordResetStore:
    """In-memory temp-password → new-password session state."""

    def __init__(self) -> None:
        self.lock = threading.RLock()
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.awaiting_new_password: set[str] = set()
            self.final_password = MOCK_NEW_PASSWORD
            self.created = time.time()

    def mark_temp_ok(self, username: str) -> None:
        with self.lock:
            self.awaiting_new_password.add(username)

    def clear_temp(self, username: str) -> None:
        with self.lock:
            self.awaiting_new_password.discard(username)

    def needs_reset(self, username: str) -> bool:
        with self.lock:
            return username in self.awaiting_new_password


STORE = LoginPasswordResetStore()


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
    if token != MOCK_LOGIN_TOKEN and not token.startswith("login-password-reset-mock"):
        return _api_error("badtoken", "Invalid login token")

    username = _first(params, "username").strip()
    password = _first(params, "password")
    retype = _first(params, "retype")
    logincontinue = _first(params, "logincontinue") in ("1", "true", "True")

    # New-password step after temporary-password UI (Harmony kind=password-reset).
    if retype or (logincontinue and STORE.needs_reset(username or MOCK_USER)):
        account = username or MOCK_USER
        if not password or not retype:
            return {
                "clientlogin": {
                    "status": "UI",
                    "message": "Please choose a new password.",
                    "messagecode": "resetpass-temp-emailed",
                    "requests": [
                        _password_request(require_retype=True, account=account),
                        _remember_request(),
                    ],
                }
            }
        if password != retype:
            return {
                "clientlogin": {
                    "status": "FAIL",
                    "message": "The passwords you entered do not match.",
                    "messagecode": "badretype",
                }
            }
        if len(password) < 8:
            return {
                "clientlogin": {
                    "status": "FAIL",
                    "message": "Password is too short.",
                    "messagecode": "passwordtooshort",
                }
            }
        # Accept any matching new password of sufficient length (inject/mock path).
        STORE.clear_temp(account)
        STORE.final_password = password
        return {
            "clientlogin": {
                "status": "PASS",
                "username": MOCK_USER,
            }
        }

    if not username or not password:
        return _api_error("missingparam", "username and password are required")

    if username != MOCK_USER or password != MOCK_TEMP_PASSWORD:
        return {
            "clientlogin": {
                "status": "FAIL",
                "message": "Incorrect username or password entered. Please try again.",
                "messagecode": "wrongpassword",
            }
        }

    # Temporary password accepted → force new-password + retype UI.
    STORE.mark_temp_ok(username)
    return {
        "clientlogin": {
            "status": "UI",
            "message": "You logged in with a temporary password. Please choose a new password.",
            "messagecode": "resetpass-temp-emailed",
            "requests": [
                _password_request(require_retype=True, account=username),
                _remember_request(),
            ],
        }
    }


def _authmanagerinfo_login() -> dict[str, Any]:
    return {
        "query": {
            "authmanagerinfo": {
                "canauthenticatenow": True,
                "cancreateaccounts": False,
                "canlinkaccounts": False,
                "haspreservedstate": False,
                "hasprimarypreservedstate": False,
                "preservedusername": "",
                "requests": [
                    _password_request(require_retype=False),
                    _remember_request(),
                ],
            }
        }
    }


def _resetpassword_terminal(params: dict[str, list[str]]) -> dict[str, Any]:
    """Honest TERMINAL for Special:PasswordReset / action=resetpassword email path."""
    user = _first(params, "user") or _first(params, "username")
    email = _first(params, "email")
    return {
        "resetpassword": {
            "status": "Fail",
            "message": (
                "Password reset email cannot be sent: no SMTP / empty $wgPasswordSender "
                "(mirrors private MW 18765). Special:PasswordReset email path is TERMINAL "
                "until mail is configured. Use in-login temporary-password mock instead."
            ),
            "messagecode": "passwordreset-emailerror",
            "terminal": True,
            "reason": "no-smtp",
            "user": user or None,
            "email": email or None,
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
                tokens["csrftoken"] = "login-password-reset-mock-csrf+\\"
            query["tokens"] = tokens or {"logintoken": MOCK_LOGIN_TOKEN}
        if "authmanagerinfo" in meta:
            ami = _authmanagerinfo_login()["query"]["authmanagerinfo"]
            query["authmanagerinfo"] = ami
        if "userinfo" in meta:
            query["userinfo"] = {"id": 0, "name": "127.0.0.1", "anon": True}
        if "siteinfo" in meta:
            query["general"] = {
                "wikiid": "login-password-reset-mock",
                "sitename": "Login Password-Reset AuthManager Mock",
                "generator": "MediaWiki 1.43.13-mock",
            }
        return {"batchcomplete": True, "query": query}

    if action == "clientlogin":
        return _clientlogin(params)

    if action == "resetpassword":
        return _resetpassword_terminal(params)

    return _api_error("badvalue", f'Unrecognized value for parameter "action": {action}.')


def make_handler(store: LoginPasswordResetStore | None = None):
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
            self.send_header("X-Login-Password-Reset-Mock", "v1")
            self.end_headers()
            self.wfile.write(body)

        def _handle(self, method: str) -> None:
            parsed = urlparse(self.path)
            if parsed.path in ("/", "/health", "/healthz"):
                self._send(
                    200,
                    {
                        "ok": True,
                        "service": "login-password-reset-authmanager-mock",
                        "implements": IMPLEMENTS,
                        "endpoint": f"http://{DEFAULT_HOST}:{DEFAULT_PORT}",
                        "mockUser": MOCK_USER,
                        "note": (
                            "In-login TemporaryPassword → PasswordAuthenticationRequest "
                            "retype UI only; Special email path TERMINAL (no SMTP)."
                        ),
                        "specialPasswordResetEmail": "TERMINAL",
                    },
                )
                return
            if parsed.path == "/_reset" and method == "POST":
                active.reset()
                self._send(200, {"reset": True})
                return
            # Special:PasswordReset HTML stub — honest TERMINAL bookkeeping.
            if "Special:PasswordReset" in parsed.path or "Special:PasswordReset" in (
                parsed.query or ""
            ):
                body = (
                    "TERMINAL: Special:PasswordReset email delivery unavailable "
                    "(no SMTP / empty PasswordSender). Use in-login temp-password mock."
                ).encode("utf-8")
                self.send_response(503)
                self.send_header("Content-Type", "text/plain; charset=utf-8")
                self.send_header("Content-Length", str(len(body)))
                self.send_header("X-Password-Reset-Email", "TERMINAL")
                self.end_headers()
                self.wfile.write(body)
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
    store: LoginPasswordResetStore | None = None,
) -> tuple[ThreadingHTTPServer, threading.Thread, LoginPasswordResetStore]:
    active = store or LoginPasswordResetStore()
    server = ThreadingHTTPServer((host, port), make_handler(active))
    thread = threading.Thread(
        target=server.serve_forever, name="login-password-reset-mock", daemon=True
    )
    thread.start()
    time.sleep(0.05)
    return server, thread, active


def main() -> int:
    parser = argparse.ArgumentParser(
        description="AuthManager login password-reset loopback mock (mock_pass harness)"
    )
    parser.add_argument("--host", default=DEFAULT_HOST)
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    args = parser.parse_args()
    STORE.reset()
    server, _thread, _store = start_server(args.host, args.port, STORE)
    print(
        json.dumps(
            {
                "service": "login-password-reset-authmanager-mock",
                "kind": "http-mock",
                "endpoint": f"http://{args.host}:{args.port}",
                "implements": IMPLEMENTS,
                "apiPaths": list(API_PATHS),
                "mockUser": MOCK_USER,
                "specialPasswordResetEmail": "TERMINAL",
                "agentResult": False,
                "fullClientParity": False,
                "dualNativePass": False,
                "inventedPass": False,
                "note": (
                    "In-login temp-password → new+retype UI mock_pass; "
                    "Special:PasswordReset email TERMINAL (no SMTP on MW 18765)."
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
