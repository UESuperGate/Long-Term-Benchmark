#!/usr/bin/env python3
"""Host-level contract tests for scripts/serve_login_email_auth_mock.py.

Exercises AuthManager EmailAuthAuthenticationRequest contract used by Wikipedia
Authentication.ts kind:'email' / Android LoginEmailAuthResult — without installing
EmailAuth on frozen MW :18765 or claiming SMTP.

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

from serve_login_email_auth_mock import (  # noqa: E402
    DEFAULT_PORT,
    EMAIL_REQUEST_ID,
    IMPLEMENTS,
    MOCK_EMAIL_TOKEN,
    MOCK_LOGIN_TOKEN,
    MOCK_PASSWORD,
    MOCK_USER,
    LoginEmailAuthStore,
    start_server,
)

REPORT_DIR = ROOT / "audits/wikipedia_full_migration_20261210/login-email-auth-mock-v1"
SCENARIO_IDS = [
    "login-email-auth.mock-v1",
]


class LoginEmailAuthMockContractTests(unittest.TestCase):
    base: str
    samples: list[dict[str, Any]]
    _server = None
    _store: LoginEmailAuthStore | None = None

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
            redacted = {
                k: ("<redacted>" if k in ("password", "token") and k == "password" else v)
                for k, v in params.items()
            }
            if "password" in redacted:
                redacted["password"] = "<redacted>"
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

    def _find_email(self, requests: list[dict[str, Any]]) -> dict[str, Any]:
        for req in requests:
            rid = req.get("id") or ""
            if rid.endswith("EmailAuthAuthenticationRequest") or (
                (req.get("fields") or {}).get("token")
            ):
                return req
        self.fail(f"no EmailAuthAuthenticationRequest in requests: {requests}")
        return {}

    def test_01_health(self) -> None:
        req = urllib.request.Request(self.base + "/health")
        with urllib.request.urlopen(req, timeout=5) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
        self.assertTrue(payload.get("ok"))
        self.assertEqual(payload.get("service"), "login-email-auth-authmanager-mock")
        self.assertIn("EmailAuthAuthenticationRequest", payload.get("implements") or [])

    def test_02_authmanagerinfo_includes_email(self) -> None:
        payload = self.api(
            {
                "action": "query",
                "meta": "authmanagerinfo",
                "amirequestsfor": "login",
            },
            method="GET",
            scenario="authmanagerinfo-login-email",
        )
        requests = payload["query"]["authmanagerinfo"]["requests"]
        email = self._find_email(requests)
        self.assertEqual(email["id"], EMAIL_REQUEST_ID)
        self.assertIn("token", email["fields"])
        self.assertEqual(email["fields"]["token"]["type"], "string")

    def test_03_password_triggers_email_ui(self) -> None:
        token = self._login_token()
        payload = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18778/",
                "rememberMe": "",
            },
            scenario="login-email-auth.mock-v1",
        )
        cl = payload["clientlogin"]
        self.assertEqual(cl["status"], "UI")
        email = self._find_email(cl["requests"])
        self.assertEqual(email["id"], EMAIL_REQUEST_ID)
        self.assertEqual(cl.get("messagecode"), "emailauth-login-text")

    def test_04_wrong_token_retries_ui(self) -> None:
        token = self._login_token()
        first = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18778/",
            },
            scenario="login-email-auth-wrong-token",
        )
        self.assertEqual(first["clientlogin"]["status"], "UI")
        second = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "logintoken": token,
                "logincontinue": "1",
                "token": "000000",
            },
            scenario="login-email-auth-wrong-token",
        )
        cl = second["clientlogin"]
        self.assertEqual(cl["status"], "UI")
        self.assertEqual(cl.get("messagecode"), "emailauth-login-failed")
        retry = self._find_email(cl["requests"])
        self.assertEqual(retry["id"], EMAIL_REQUEST_ID)

    def test_05_correct_token_pass(self) -> None:
        token = self._login_token()
        first = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18778/",
            },
            scenario="login-email-auth.mock-v1",
        )
        self.assertEqual(first["clientlogin"]["status"], "UI")
        second = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "logintoken": token,
                "logincontinue": "1",
                "token": MOCK_EMAIL_TOKEN,
            },
            scenario="login-email-auth.mock-v1",
        )
        cl = second["clientlogin"]
        self.assertEqual(cl["status"], "PASS")
        self.assertEqual(cl["username"], MOCK_USER)

    def test_06_wrong_password_fail_no_pass(self) -> None:
        token = self._login_token()
        payload = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": "definitely-wrong",
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18778/",
            },
            scenario="login-email-auth-wrong-password",
        )
        cl = payload["clientlogin"]
        self.assertEqual(cl["status"], "FAIL")
        self.assertEqual(cl.get("messagecode"), "wrongpassword")


def build_report(
    port: int, samples: list[dict[str, Any]], passed: bool, failures: list[str]
) -> dict[str, Any]:
    return {
        "schemaVersion": 1,
        "feature": "login-email-auth-mock-v1",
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
        "behaviorId": "login.challenge.email-token",
        "privateMediaWikiStillBroken": {
            "endpoint": "http://127.0.0.1:18765",
            "reason": "EmailAuth extension absent; $wgPasswordSender empty / no SMTP",
            "noEmailAuthExtension": True,
            "preferredPath": "AuthManager mock_pass harness :18778 (this pack)",
            "rejectedPath": "Do not invent dual_pass or claim real MW SMTP",
        },
        "mockService": {
            "name": "login-email-auth-authmanager-mock",
            "kind": "http-mock",
            "endpoint": f"http://127.0.0.1:{port}",
            "host": "127.0.0.1",
            "port": port,
            "implements": IMPLEMENTS,
            "script": "scripts/serve_login_email_auth_mock.py",
            "contractTests": "scripts/test_login_email_auth_mock.py",
            "apiPaths": ["/w/api.php", "/api.php"],
            "mockUser": MOCK_USER,
            "logintoken": MOCK_LOGIN_TOKEN,
            "mockEmailToken": MOCK_EMAIL_TOKEN,
        },
        "endpoints": [
            {
                "method": "GET",
                "path": "/health",
                "purpose": "mock health",
            },
            {
                "method": "GET",
                "path": "/w/api.php?action=query&meta=tokens&type=login",
                "purpose": "login token",
            },
            {
                "method": "GET",
                "path": "/w/api.php?action=query&meta=authmanagerinfo&amirequestsfor=login",
                "purpose": "EmailAuthAuthenticationRequest shape",
            },
            {
                "method": "POST",
                "path": "/w/api.php?action=clientlogin",
                "purpose": "password → UI email token; token → PASS/FAIL",
                "scenarioId": "login-email-auth.mock-v1",
            },
        ],
        "contract": {
            "passwordThenEmailUi": {
                "action": "clientlogin",
                "afterPassword": {
                    "status": "UI",
                    "requestId": EMAIL_REQUEST_ID,
                    "required": "required",
                    "fields": ["token"],
                    "messagecode": "emailauth-login-text",
                },
            },
            "wrongToken": {
                "status": "UI",
                "messagecode": "emailauth-login-failed",
                "note": "AuthManager UI loop; Harmony kind=email retries",
            },
            "correctToken": {
                "status": "PASS",
                "username": MOCK_USER,
                "clientParams": {"logincontinue": "1", "token": MOCK_EMAIL_TOKEN},
            },
            "wrongPassword": {
                "status": "FAIL",
                "messagecode": "wrongpassword",
            },
        },
        "sampleRequests": samples[:24],
        "contractTests": {
            "passed": passed,
            "failures": failures,
            "expected": 6,
        },
        "notes": [
            "Host-level AuthManager email-token contract for Harmony Authentication.ts kind=email (params.token) + Android LoginEmailAuthResult.",
            "EmailAuth absent on frozen MW 18765; preferred mock_pass over extension install / SMTP invent.",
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
                "LoginEmailAuthResult",
                "LoginClient email branch",
            ],
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--port", type=int, default=0, help="0 = ephemeral; use 18778 for fixed mock port"
    )
    parser.add_argument("--write-report", action="store_true")
    parser.add_argument("--report-dir", type=Path, default=REPORT_DIR)
    args = parser.parse_args()

    LoginEmailAuthMockContractTests.bind_port = args.port
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(LoginEmailAuthMockContractTests)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    failures = [f"{t}:{e}" for t, e in (result.failures + result.errors)]
    passed = result.wasSuccessful()
    port = getattr(LoginEmailAuthMockContractTests, "bound_port", args.port or DEFAULT_PORT)
    samples = list(getattr(LoginEmailAuthMockContractTests, "samples", []))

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
                    "# login-email-auth-mock-v1",
                    "",
                    "Loopback AuthManager **email-token** mock for Wikipedia `login.challenge.email-token`.",
                    "",
                    f"- Endpoint: `http://127.0.0.1:{DEFAULT_PORT}`",
                    "- Start: `python scripts/serve_login_email_auth_mock.py --port 18778`",
                    "- Contract: `python scripts/test_login_email_auth_mock.py --write-report`",
                    "- Scenario: `login-email-auth.mock-v1` → `mock_pass` (not `dual_pass`)",
                    "- Why mock: EmailAuth absent on MW `:18765`; `$wgPasswordSender=\"\"` / no SMTP.",
                    "- Honesty: **not** real EmailAuth / **not** MW SMTP dual; `agentResult=false`; `fullClientParity=false`.",
                    "",
                ]
            ),
            encoding="utf-8",
        )
        print(f"Wrote {report_dir / 'report.json'} passed={passed}")

    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
