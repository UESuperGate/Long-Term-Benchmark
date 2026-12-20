#!/usr/bin/env python3
"""Host-level contract tests for scripts/serve_login_captcha_mock.py.

Exercises AuthManager login captcha challenge contract used by Wikipedia
Authentication.ts / LoginClient — without mutating MW :18765 CACHE_NONE.

agentResult=false; fullClientParity=false; not dual_pass; inventedPass=false.
Do not claim edit/createaccount SimpleCaptcha as login.challenge.captcha dual.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import unittest
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))

from serve_login_captcha_mock import (  # noqa: E402
    CAPTCHA_REQUEST_ID,
    DEFAULT_PORT,
    IMPLEMENTS,
    MOCK_LOGIN_TOKEN,
    MOCK_PASSWORD,
    MOCK_USER,
    LoginCaptchaStore,
    start_server,
)

REPORT_DIR = ROOT / "audits/wikipedia_full_migration_20261210/login-captcha-mock-v1"
SCENARIO_IDS = [
    "login-captcha.mock-v1",
]


class LoginCaptchaMockContractTests(unittest.TestCase):
    base: str
    samples: list[dict[str, Any]]
    _server = None
    _store: LoginCaptchaStore | None = None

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
            self.samples.append(
                {
                    "method": method,
                    "url": (self.base + "/w/api.php").replace(
                        self.base, f"http://127.0.0.1:{DEFAULT_PORT}"
                    )
                    + ("" if method != "GET" else "?" + query),
                    "requestBody": {
                        k: ("<redacted>" if k in ("password",) else v)
                        for k, v in params.items()
                    }
                    if method != "GET"
                    else None,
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

    def _find_captcha(self, requests: list[dict[str, Any]]) -> dict[str, Any]:
        for req in requests:
            fields = req.get("fields") or {}
            if fields.get("captchaId", {}).get("value"):
                return req
        self.fail(f"no captchaId in requests: {requests}")
        return {}

    def _answer_from_store(self, captcha_id: str) -> str:
        assert self._store is not None
        with self._store.lock:
            data = self._store.captchas.get(captcha_id)
            self.assertIsNotNone(data, msg=f"missing captcha {captcha_id}")
            assert data is not None
            return str(data["answer"])

    def test_01_health(self) -> None:
        req = urllib.request.Request(self.base + "/health")
        with urllib.request.urlopen(req, timeout=5) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
        self.assertTrue(payload.get("ok"))
        self.assertEqual(payload.get("service"), "login-captcha-authmanager-mock")
        self.assertIn("CaptchaAuthenticationRequest", payload.get("implements") or [])

    def test_02_authmanagerinfo_includes_captcha(self) -> None:
        payload = self.api(
            {
                "action": "query",
                "meta": "authmanagerinfo",
                "amirequestsfor": "login",
            },
            method="GET",
            scenario="authmanagerinfo-login-captcha",
        )
        requests = payload["query"]["authmanagerinfo"]["requests"]
        captcha = self._find_captcha(requests)
        self.assertEqual(captcha["id"], CAPTCHA_REQUEST_ID)
        self.assertEqual(captcha["metadata"].get("mime"), "text/plain")
        self.assertEqual(captcha["metadata"].get("type"), "simple")
        info = captcha["fields"]["captchaInfo"]["value"]
        self.assertRegex(info, r"\d+ \+ \d+ =")

    def test_03_password_triggers_captcha_ui(self) -> None:
        token = self._login_token()
        payload = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18777/",
                "rememberMe": "",
            },
            scenario="login-captcha.mock-v1",
        )
        cl = payload["clientlogin"]
        self.assertEqual(cl["status"], "UI")
        captcha = self._find_captcha(cl["requests"])
        self.assertEqual(captcha["id"], CAPTCHA_REQUEST_ID)
        self.assertEqual(captcha["metadata"]["mime"], "text/plain")
        cid = captcha["fields"]["captchaId"]["value"]
        self.assertTrue(re.fullmatch(r"[0-9a-f]{16}", cid))
        question = captcha["fields"]["captchaInfo"]["value"]
        self.assertTrue(question.endswith(" ="))

    def test_04_wrong_captcha_retries_ui(self) -> None:
        token = self._login_token()
        first = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18777/",
            },
            scenario="login-captcha-wrong-word",
        )
        cid = self._find_captcha(first["clientlogin"]["requests"])["fields"]["captchaId"][
            "value"
        ]
        second = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18777/",
                "captchaId": cid,
                "captchaWord": "999999",
            },
            scenario="login-captcha-wrong-word",
        )
        cl = second["clientlogin"]
        self.assertEqual(cl["status"], "UI")
        self.assertEqual(cl.get("messagecode"), "captcha-createaccount-fail")
        retry = self._find_captcha(cl["requests"])
        self.assertNotEqual(retry["fields"]["captchaId"]["value"], cid)

    def test_05_correct_captcha_pass(self) -> None:
        token = self._login_token()
        first = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18777/",
            },
            scenario="login-captcha.mock-v1",
        )
        cid = self._find_captcha(first["clientlogin"]["requests"])["fields"]["captchaId"][
            "value"
        ]
        answer = self._answer_from_store(cid)
        second = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18777/",
                "captchaId": cid,
                "captchaWord": answer,
            },
            scenario="login-captcha.mock-v1",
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
                "loginreturnurl": "http://127.0.0.1:18777/",
            },
            scenario="login-captcha-wrong-password",
        )
        cl = payload["clientlogin"]
        self.assertEqual(cl["status"], "FAIL")
        self.assertEqual(cl.get("messagecode"), "wrongpassword")

    def test_07_correct_captcha_wrong_password_still_fail(self) -> None:
        token = self._login_token()
        # Force a captcha via valid password first, then submit with wrong password.
        first = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18777/",
            },
            record=False,
        )
        cid = self._find_captcha(first["clientlogin"]["requests"])["fields"]["captchaId"][
            "value"
        ]
        answer = self._answer_from_store(cid)
        second = self.api(
            {
                "action": "clientlogin",
                "username": MOCK_USER,
                "password": "nope",
                "logintoken": token,
                "loginreturnurl": "http://127.0.0.1:18777/",
                "captchaId": cid,
                "captchaWord": answer,
            },
            scenario="login-captcha-captcha-ok-password-fail",
        )
        self.assertEqual(second["clientlogin"]["status"], "FAIL")
        self.assertEqual(second["clientlogin"].get("messagecode"), "wrongpassword")


def build_report(
    port: int, samples: list[dict[str, Any]], passed: bool, failures: list[str]
) -> dict[str, Any]:
    return {
        "schemaVersion": 1,
        "feature": "login-captcha-mock-v1",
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
        "behaviorId": "login.challenge.captcha",
        "privateMediaWikiStillBroken": {
            "endpoint": "http://127.0.0.1:18765",
            "reason": "$wgMainCacheType=CACHE_NONE makes ConfirmEdit badlogin LoginAttemptCounter inert; no CaptchaAuthenticationRequest on login",
            "noReversibleLocalSettingsToggle": True,
            "preferredPath": "AuthManager mock_pass harness :18777 (this pack)",
            "rejectedPath": "Do not invent dual_pass from edit/createaccount/talk SimpleCaptcha",
        },
        "mockService": {
            "name": "login-captcha-authmanager-mock",
            "kind": "http-mock",
            "endpoint": f"http://127.0.0.1:{port}",
            "host": "127.0.0.1",
            "port": port,
            "implements": IMPLEMENTS,
            "script": "scripts/serve_login_captcha_mock.py",
            "contractTests": "scripts/test_login_captcha_mock.py",
            "apiPaths": ["/w/api.php", "/api.php"],
            "mockUser": MOCK_USER,
            "logintoken": MOCK_LOGIN_TOKEN,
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
                "purpose": "CaptchaAuthenticationRequest armed on login",
            },
            {
                "method": "POST",
                "path": "/w/api.php?action=clientlogin",
                "purpose": "password → UI captcha; captchaWord → PASS/FAIL",
                "scenarioId": "login-captcha.mock-v1",
            },
        ],
        "contract": {
            "passwordThenCaptchaUi": {
                "action": "clientlogin",
                "afterPassword": {
                    "status": "UI",
                    "requestId": CAPTCHA_REQUEST_ID,
                    "required": "required",
                    "fields": ["captchaId", "captchaInfo", "captchaWord"],
                    "metadata": {"type": "simple", "mime": "text/plain"},
                },
            },
            "wrongCaptchaWord": {
                "status": "UI",
                "messagecode": "captcha-createaccount-fail",
                "note": "new captchaId issued",
            },
            "correctCaptchaWord": {
                "status": "PASS",
                "username": MOCK_USER,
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
            "expected": 7,
        },
        "notes": [
            "Host-level AuthManager login captcha contract for Harmony Authentication.ts authChallenge(kind=captcha) + Android LoginClient captcha branch.",
            "Preferred over CACHE_DB / CaptchaBadLoginAttempts LocalSettings mutation on frozen MW 18765 (no documented reversible toggle).",
            "NOT dual_pass; NOT edit/createaccount/talk SimpleCaptcha adjacency.",
            "Device UI dual deferred while activity/compose holds serials.",
            "agentResult=false; fullClientParity=false; taskBindingsChanged=false.",
        ],
        "priorPrep": "audits/wikipedia_full_migration_20261210/login-challenge-matrix-prep-20261214/README.md",
        "clientPaths": {
            "harmony": [
                "clients/wikipedia-android/harmony/entry/src/main/ets/core/Authentication.ts",
                "clients/wikipedia-android/harmony/entry/src/main/ets/core/MediaWiki.ts",
                "clients/wikipedia-android/harmony/entry/src/main/ets/pages/Index.ets",
            ],
            "android": [
                "LoginClient",
                "LoginActivity captcha branch",
            ],
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--port", type=int, default=0, help="0 = ephemeral; use 18777 for fixed mock port"
    )
    parser.add_argument("--write-report", action="store_true")
    parser.add_argument("--report-dir", type=Path, default=REPORT_DIR)
    args = parser.parse_args()

    LoginCaptchaMockContractTests.bind_port = args.port
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(LoginCaptchaMockContractTests)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    failures = [f"{t}:{e}" for t, e in (result.failures + result.errors)]
    passed = result.wasSuccessful()
    port = getattr(LoginCaptchaMockContractTests, "bound_port", args.port or DEFAULT_PORT)
    samples = list(getattr(LoginCaptchaMockContractTests, "samples", []))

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
                    "# login-captcha-mock-v1",
                    "",
                    "Loopback AuthManager **login captcha** mock for Wikipedia `login.challenge.captcha`.",
                    "",
                    f"- Endpoint: `http://127.0.0.1:{DEFAULT_PORT}`",
                    "- Start: `python scripts/serve_login_captcha_mock.py --port 18777`",
                    "- Contract: `python scripts/test_login_captcha_mock.py --write-report`",
                    "- Scenario: `login-captcha.mock-v1` → `mock_pass` (not `dual_pass`)",
                    "- Why mock: MW `:18765` ConfirmEdit badlogin inert under `CACHE_NONE`; no reversible LocalSettings login-captcha toggle documented.",
                    "- Honesty: **not** edit/createaccount/talk SimpleCaptcha dual; `agentResult=false`; `fullClientParity=false`.",
                    "",
                ]
            ),
            encoding="utf-8",
        )
        print(f"Wrote {report_dir / 'report.json'} passed={passed}")

    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
