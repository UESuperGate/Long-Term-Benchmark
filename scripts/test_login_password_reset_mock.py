#!/usr/bin/env python3
"""Host-level contract tests for scripts/serve_login_password_reset_mock.py.

Exercises AuthManager in-login TemporaryPassword → PasswordAuthenticationRequest
(new+retype) contract used by Wikipedia Authentication.ts kind:'password-reset' /
Android LoginResetPasswordResult — without real SMTP or claiming Special email dual.

Also records Special:PasswordReset / action=resetpassword as TERMINAL (no SMTP).

agentResult=false; fullClientParity=false; not dual_pass; inventedPass=false.
"""
from __future__ import annotations

import argparse
import json
import sys
import unittest
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))

from serve_login_password_reset_mock import (  # noqa: E402
    DEFAULT_PORT,
    IMPLEMENTS,
    MOCK_LOGIN_TOKEN,
    MOCK_NEW_PASSWORD,
    MOCK_TEMP_PASSWORD,
    MOCK_USER,
    PASSWORD_REQUEST_ID,
    LoginPasswordResetStore,
    start_server,
)

REPORT_DIR = (
    ROOT / "audits/wikipedia_full_migration_20261210/login-password-reset-mock-v1"
)
SCENARIO_IDS = [
    "login-password-reset.mock-v1",
]


class LoginPasswordResetMockContractTests(unittest.TestCase):
    base: str
    samples: list[dict[str, Any]]
    _server = None
    _store: LoginPasswordResetStore | None = None

    @classmethod
    def setUpClass(cls) -> None:
        port = getattr(cls, "bind_port", 0)
        cls._server, _thread, cls._store = start_server("127.0.0.1", port)
        bound = cls._server.server_address[1]
        cls.base = f"http://127.0.0.1:{bound}"
        cls.samples = []
        cls.bound_port = bound

    @classmethod
    def tearDownClass(cls) -> None:
        if cls._server is not None:
            cls._server.shutdown()
            cls._server.server_close()

    def setUp(self) -> None:
        assert self._store is not None
        self._store.reset()

    def api(
        self,
        params: dict[str, str],
        *,
        method: str = "POST",
        expect_error: str | None = None,
        record: bool = True,
        scenario: str | None = None,
    ) -> dict[str, Any]:
        query = urllib.parse.urlencode({**params, "format": "json", "formatversion": "2"})
        url = self.base + "/w/api.php"
        data = None
        if method == "GET":
            url = url + "?" + query
        else:
            data = query.encode("utf-8")
        req = urllib.request.Request(url, data=data, method=method)
        if data is not None:
            req.add_header("Content-Type", "application/x-www-form-urlencoded")
        try:
            with urllib.request.urlopen(req, timeout=5) as resp:
                status = resp.status
                raw = resp.read().decode("utf-8")
                headers = {k.lower(): v for k, v in resp.headers.items()}
        except urllib.error.HTTPError as exc:
            status = exc.code
            raw = exc.read().decode("utf-8")
            headers = {k.lower(): v for k, v in (exc.headers.items() if exc.headers else [])}
        payload = json.loads(raw) if raw.strip() else {}
        if record:
            redacted = dict(params)
            for key in ("password", "retype"):
                if key in redacted:
                    redacted[key] = "<redacted>"
            self.samples.append(
                {
                    "method": method,
                    "url": (self.base + "/w/api.php").replace(
                        self.base, f"http://127.0.0.1:{DEFAULT_PORT}"
                    )
                    + ("" if method != "GET" else "?" + query),
                    "requestBody": redacted if method != "GET" else None,
                    "status": status,
                    "responseBody": payload,
                    "dateHeader": headers.get("date"),
                    "scenarioId": scenario,
                }
            )
        self.assertEqual(status, 200, msg=f"{method} api -> HTTP {status}: {payload}")
        err = (payload.get("error") or {}).get("code")
        if expect_error:
            self.assertEqual(err, expect_error, msg=payload)
        else:
            self.assertIsNone(err, msg=payload)
        return payload

    def _login_token(self) -> str:
        payload = self.api(
            {"action": "query", "meta": "tokens", "type": "login"},
            method="GET",
            scenario="login-token",
        )
        token = payload["query"]["tokens"]["logintoken"]
        self.assertTrue(token)
        return token

    def _find_reset_request(self, requests: list[dict[str, Any]]) -> dict[str, Any]:
        for req in requests:
            fields = req.get("fields") or {}
            if "retype" in fields and (req.get("id") or "").endswith(
                "PasswordAuthenticationRequest"
            ):
                return req
        self.fail(f"no PasswordAuthenticationRequest+retype in requests: {requests}")
        return {}

    def test_01_health(self) -> None:
        req = urllib.request.Request(self.base + "/health")
        with urllib.request.urlopen(req, timeout=5) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
        self.assertTrue(payload.get("ok"))
        self.assertEqual(payload.get("service"), "login-password-reset-authmanager-mock")
        self.assertEqual(payload.get("specialPasswordResetEmail"), "TERMINAL")
        self.assertIn("PasswordAuthenticationRequest-reset", payload.get("implements") or [])

    def test_02_temp_password_triggers_reset_ui(self) -> None:
        token = self._login_token()
        payload = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_TEMP_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18779/",
                "rememberMe": "",
            },
            scenario="login-password-reset.mock-v1",
        )
        cl = payload["clientlogin"]
        self.assertEqual(cl["status"], "UI")
        reset = self._find_reset_request(cl["requests"])
        self.assertEqual(reset["id"], PASSWORD_REQUEST_ID)
        self.assertIn("password", reset["fields"])
        self.assertIn("retype", reset["fields"])
        self.assertEqual(cl.get("messagecode"), "resetpass-temp-emailed")

    def test_03_mismatch_retype_fail(self) -> None:
        token = self._login_token()
        first = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_TEMP_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18779/",
            },
            scenario="login-password-reset-mismatch",
        )
        self.assertEqual(first["clientlogin"]["status"], "UI")
        second = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_NEW_PASSWORD,
                "retype": "does-not-match",
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18779/",
            },
            scenario="login-password-reset-mismatch",
        )
        cl = second["clientlogin"]
        self.assertEqual(cl["status"], "FAIL")
        self.assertEqual(cl.get("messagecode"), "badretype")

    def test_04_matching_new_password_pass(self) -> None:
        token = self._login_token()
        first = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_TEMP_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18779/",
            },
            scenario="login-password-reset.mock-v1",
        )
        self.assertEqual(first["clientlogin"]["status"], "UI")
        second = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_NEW_PASSWORD,
                "retype": MOCK_NEW_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18779/",
            },
            scenario="login-password-reset.mock-v1",
        )
        cl = second["clientlogin"]
        self.assertEqual(cl["status"], "PASS")
        self.assertEqual(cl["username"], MOCK_USER)

    def test_05_wrong_temp_password_fail(self) -> None:
        token = self._login_token()
        payload = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": "definitely-wrong",
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18779/",
            },
            scenario="login-password-reset-wrong-temp",
        )
        cl = payload["clientlogin"]
        self.assertEqual(cl["status"], "FAIL")
        self.assertEqual(cl.get("messagecode"), "wrongpassword")

    def test_06_special_email_resetpassword_terminal(self) -> None:
        payload = self.api(
            {
                "action": "resetpassword",
                "user": MOCK_USER,
                "email": "nobody@example.invalid",
            },
            scenario="special-password-reset-email-terminal",
        )
        rp = payload["resetpassword"]
        self.assertEqual(rp.get("status"), "Fail")
        self.assertTrue(rp.get("terminal"))
        self.assertEqual(rp.get("reason"), "no-smtp")
        self.assertEqual(rp.get("messagecode"), "passwordreset-emailerror")

    def test_07_special_password_reset_html_terminal(self) -> None:
        req = urllib.request.Request(self.base + "/w/index.php?title=Special:PasswordReset")
        try:
            with urllib.request.urlopen(req, timeout=5) as resp:
                status = resp.status
                body = resp.read().decode("utf-8")
                headers = {k.lower(): v for k, v in resp.headers.items()}
        except urllib.error.HTTPError as exc:
            status = exc.code
            body = exc.read().decode("utf-8")
            headers = {k.lower(): v for k, v in (exc.headers.items() if exc.headers else [])}
        self.assertEqual(status, 503)
        self.assertEqual(headers.get("x-password-reset-email"), "TERMINAL")
        self.assertIn("TERMINAL", body)
        self.assertIn("no SMTP", body)
        self.samples.append(
            {
                "method": "GET",
                "url": f"http://127.0.0.1:{DEFAULT_PORT}/w/index.php?title=Special:PasswordReset",
                "requestBody": None,
                "status": status,
                "responseBody": {"text": body, "terminal": True},
                "scenarioId": "special-password-reset-email-terminal",
            }
        )


def build_report(
    port: int, samples: list[dict[str, Any]], passed: bool, failures: list[str]
) -> dict[str, Any]:
    return {
        "schemaVersion": 1,
        "feature": "login-password-reset-mock-v1",
        "kind": "http-mock-harness",
        "passed": passed,
        "verdict": "PASS" if passed else "FAIL",
        "ticketVerdict": "PASS" if passed else "FAIL",
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "dualNativePass": False,
        "inventedPass": False,
        "mockPass": passed,
        "deviceUsed": False,
        "hdcOrEmulator": False,
        "scenarioIds": SCENARIO_IDS,
        "behaviorId": "login.challenge.password-reset",
        "privateMediaWikiStillBroken": {
            "endpoint": "http://127.0.0.1:18765",
            "reason": (
                "$wgPasswordSender empty / no SMTP — Special:PasswordReset email dead; "
                "in-login TemporaryPassword inject not wired on frozen wiki"
            ),
            "specialPasswordResetEmail": "TERMINAL",
            "preferredPath": "AuthManager temp-password mock_pass harness :18779 (this pack)",
            "rejectedPath": "Do not invent dual_pass or claim real MW SMTP",
        },
        "terminalPaths": [
            {
                "id": "special-password-reset-email",
                "status": "TERMINAL",
                "reason": "no-smtp / empty $wgPasswordSender on MW 18765",
                "surfaces": [
                    "action=resetpassword",
                    "Special:PasswordReset",
                ],
                "note": "Honest bookkeeping only; in-login mock_pass is the acceptance path.",
            }
        ],
        "mockService": {
            "name": "login-password-reset-authmanager-mock",
            "kind": "http-mock",
            "endpoint": f"http://127.0.0.1:{port}",
            "host": "127.0.0.1",
            "port": port,
            "implements": IMPLEMENTS,
            "script": "scripts/serve_login_password_reset_mock.py",
            "contractTests": "scripts/test_login_password_reset_mock.py",
            "apiPaths": ["/w/api.php", "/api.php"],
            "mockUser": MOCK_USER,
            "logintoken": MOCK_LOGIN_TOKEN,
            "mockTempPassword": MOCK_TEMP_PASSWORD,
            "mockNewPassword": MOCK_NEW_PASSWORD,
        },
        "endpoints": [
            {
                "method": "GET",
                "path": "/health",
                "purpose": "mock health + Special email TERMINAL flag",
            },
            {
                "method": "GET",
                "path": "/w/api.php?action=query&meta=tokens&type=login",
                "purpose": "login token",
            },
            {
                "method": "POST",
                "path": "/w/api.php?action=clientlogin",
                "purpose": "temp password → UI PasswordAuthenticationRequest retype; new+retype → PASS",
                "scenarioId": "login-password-reset.mock-v1",
            },
            {
                "method": "POST",
                "path": "/w/api.php?action=resetpassword",
                "purpose": "Special email path TERMINAL (no SMTP)",
            },
            {
                "method": "GET",
                "path": "/w/index.php?title=Special:PasswordReset",
                "purpose": "HTML Special email TERMINAL 503",
            },
        ],
        "contract": {
            "tempPasswordThenResetUi": {
                "action": "clientlogin",
                "afterTempPassword": {
                    "status": "UI",
                    "requestId": PASSWORD_REQUEST_ID,
                    "required": "required",
                    "fields": ["username", "password", "retype"],
                    "messagecode": "resetpass-temp-emailed",
                    "harmonyKind": "password-reset",
                },
            },
            "mismatchRetype": {
                "status": "FAIL",
                "messagecode": "badretype",
            },
            "matchingNewPassword": {
                "status": "PASS",
                "username": MOCK_USER,
            },
            "wrongTempPassword": {
                "status": "FAIL",
                "messagecode": "wrongpassword",
            },
            "specialEmailReset": {
                "status": "TERMINAL",
                "messagecode": "passwordreset-emailerror",
                "reason": "no-smtp",
            },
        },
        "sampleRequests": samples[:24],
        "contractTests": {
            "passed": passed,
            "failures": failures,
            "expected": 7,
        },
        "notes": [
            "Host-level AuthManager in-login password-reset contract for Harmony Authentication.ts kind=password-reset (password+retype) + Android LoginResetPasswordResult.",
            "Special:PasswordReset / action=resetpassword email path marked TERMINAL (no SMTP); not claimed as dual or invent PASS.",
            "NOT dual_pass; NOT real MW SMTP; device UI dual deferred.",
            "agentResult=false; fullClientParity=false; taskBindingsChanged=false.",
        ],
        "priorPrep": "audits/wikipedia_full_migration_20261210/login-challenge-matrix-prep-20261214/README.md",
        "clientPaths": {
            "harmony": [
                "clients/wikipedia-android/harmony/entry/src/main/ets/core/Authentication.ts",
                "clients/wikipedia-android/harmony/entry/src/main/ets/pages/Index.ets",
            ],
            "android": [
                "LoginResetPasswordResult",
                "ResetPasswordActivity",
            ],
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--port", type=int, default=0, help="0 = ephemeral; use 18779 for fixed mock port"
    )
    parser.add_argument("--write-report", action="store_true")
    parser.add_argument("--report-dir", type=Path, default=REPORT_DIR)
    args = parser.parse_args()

    LoginPasswordResetMockContractTests.bind_port = args.port
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(
        LoginPasswordResetMockContractTests
    )
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    failures = [f"{t}:{e}" for t, e in (result.failures + result.errors)]
    passed = result.wasSuccessful()
    port = getattr(
        LoginPasswordResetMockContractTests, "bound_port", args.port or DEFAULT_PORT
    )
    samples = list(getattr(LoginPasswordResetMockContractTests, "samples", []))

    if args.write_report:
        report_dir = args.report_dir
        report_dir.mkdir(parents=True, exist_ok=True)
        report = build_report(DEFAULT_PORT, samples, passed, failures)
        report["mockService"]["endpoint"] = f"http://127.0.0.1:{DEFAULT_PORT}"
        report["mockService"]["port"] = DEFAULT_PORT
        report["mockService"]["testBindPort"] = port
        (report_dir / "report.json").write_text(
            json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        (report_dir / "README.md").write_text(
            "\n".join(
                [
                    "# login-password-reset-mock-v1",
                    "",
                    "Loopback AuthManager **in-login password-reset** mock for Wikipedia `login.challenge.password-reset`.",
                    "",
                    f"- Endpoint: `http://127.0.0.1:{DEFAULT_PORT}`",
                    "- Start: `python scripts/serve_login_password_reset_mock.py --port 18779`",
                    "- Contract: `python scripts/test_login_password_reset_mock.py --write-report`",
                    "- Scenario: `login-password-reset.mock-v1` → `mock_pass` (not `dual_pass`)",
                    "- Flow: temporary password → UI `PasswordAuthenticationRequest` (password+retype) → PASS",
                    "- **TERMINAL:** Special:PasswordReset / `action=resetpassword` email (no SMTP / empty `$wgPasswordSender`)",
                    "- Honesty: **not** real MW SMTP dual; `agentResult=false`; `fullClientParity=false`.",
                    "",
                ]
            ),
            encoding="utf-8",
        )
        print(f"Wrote {report_dir / 'report.json'} passed={passed}")

    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
