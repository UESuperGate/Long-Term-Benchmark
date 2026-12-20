#!/usr/bin/env python3
"""Host-level contract tests for scripts/serve_hcaptcha_mock.py.

Exercises AuthManager hCaptcha createaccount + token lifecycle used by Wikipedia
HCaptcha.ts / HCaptchaHelper + MediaWiki.ts kind=hcaptcha — without live
hcaptcha.wikimedia.org or mutating MW :18765 ConfirmEdit away from SimpleCaptcha.

agentResult=false; fullClientParity=false; not dual_pass; inventedPass=false.
Do not claim edit/createaccount SimpleCaptcha as captcha.hcaptcha.live-challenge dual.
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

from serve_hcaptcha_mock import (  # noqa: E402
    DEFAULT_PORT,
    HCAPTCHA_REQUEST_ID,
    IMPLEMENTS,
    MOCK_CREATE_TOKEN,
    MOCK_PASSWORD,
    MOCK_USER,
    SITE_KEY,
    HCaptchaStore,
    start_server,
)

REPORT_DIR = ROOT / "audits/wikipedia_full_migration_20261210/captcha-hcaptcha-mock-v1"
SCENARIO_IDS = [
    "hcaptcha-live.mock-v1",
]


class HCaptchaMockContractTests(unittest.TestCase):
    base: str
    samples: list[dict[str, Any]]
    _server = None
    _store: HCaptchaStore | None = None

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

    def _http(
        self,
        path: str,
        *,
        method: str = "GET",
        params: dict[str, str] | None = None,
        form: dict[str, str] | None = None,
        expect_status: int = 200,
        record: bool = True,
        scenario: str | None = None,
        redacted_keys: tuple[str, ...] = ("password", "retype"),
    ) -> dict[str, Any]:
        url = self.base + path
        data = None
        if method == "GET" and params:
            url = url + "?" + urllib.parse.urlencode(params)
        elif method == "POST":
            body = form if form is not None else (params or {})
            data = urllib.parse.urlencode(body).encode("utf-8")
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
        payload = json.loads(raw) if raw.strip().startswith("{") else {"raw": raw}
        if record:
            recorded_body = None
            if method == "POST":
                src = form if form is not None else (params or {})
                recorded_body = {
                    k: ("<redacted>" if k in redacted_keys else v) for k, v in src.items()
                }
            self.samples.append(
                {
                    "method": method,
                    "url": (self.base + path).replace(
                        self.base, f"http://127.0.0.1:{DEFAULT_PORT}"
                    ),
                    "requestBody": recorded_body,
                    "status": status,
                    "responseBody": payload,
                    "dateHeader": headers.get("date"),
                    "scenarioId": scenario,
                }
            )
        self.assertEqual(status, expect_status, msg=f"{method} {path} -> HTTP {status}: {payload}")
        return payload

    def api(
        self,
        params: dict[str, str],
        *,
        method: str = "POST",
        expect_error: str | None = None,
        record: bool = True,
        scenario: str | None = None,
    ) -> dict[str, Any]:
        query = {**params, "format": "json", "formatversion": "2"}
        payload = self._http(
            "/w/api.php",
            method=method,
            params=query if method == "GET" else None,
            form=query if method == "POST" else None,
            record=record,
            scenario=scenario,
        )
        err = (payload.get("error") or {}).get("code")
        if expect_error:
            self.assertEqual(err, expect_error, msg=payload)
        else:
            self.assertIsNone(err, msg=payload)
        return payload

    def _create_token(self) -> str:
        payload = self.api(
            {"action": "query", "meta": "tokens", "type": "createaccount"},
            method="GET",
            scenario="createaccount-token",
        )
        token = payload["query"]["tokens"]["createaccounttoken"]
        self.assertTrue(token)
        return token

    def _mint_complete_token(self) -> str:
        minted = self._http(
            "/challenge/mint",
            method="POST",
            form={},
            scenario="hcaptcha-live.mock-v1",
        )
        token = minted["token"]
        self.assertTrue(token.startswith("P1_"))
        self.assertEqual(minted["status"], "ready")
        completed = self._http(
            "/challenge/complete",
            method="POST",
            form={"token": token},
            scenario="hcaptcha-live.mock-v1",
        )
        self.assertEqual(completed["status"], "complete")
        self.assertEqual(completed["token"], token)
        return token

    def test_01_health(self) -> None:
        payload = self._http("/health", scenario="health")
        self.assertTrue(payload.get("ok"))
        self.assertEqual(payload.get("service"), "hcaptcha-authmanager-mock")
        self.assertIn("HCaptchaAuthenticationRequest", payload.get("implements") or [])
        self.assertEqual(payload.get("siteKey"), SITE_KEY)

    def test_02_authmanagerinfo_includes_hcaptcha(self) -> None:
        payload = self.api(
            {
                "action": "query",
                "meta": "authmanagerinfo",
                "amirequestsfor": "create",
            },
            method="GET",
            scenario="authmanagerinfo-create-hcaptcha",
        )
        requests = payload["query"]["authmanagerinfo"]["requests"]
        hcap = next(
            (
                r
                for r in requests
                if "hcaptcha" in (r.get("provider") or "").lower()
                or "hcaptcha" in (r.get("id") or "").lower()
            ),
            None,
        )
        self.assertIsNotNone(hcap, msg=requests)
        assert hcap is not None
        self.assertEqual(hcap["id"], HCAPTCHA_REQUEST_ID)
        self.assertEqual(hcap["metadata"].get("type"), "hcaptcha")
        self.assertEqual(hcap["metadata"].get("mime"), "application/javascript")
        self.assertEqual(hcap["metadata"].get("key"), SITE_KEY)
        self.assertIn("captchaWord", hcap["fields"])
        self.assertNotIn("captchaId", hcap["fields"])
        # Android hasHCaptchaRequest
        self.assertIn("hcaptcha", (hcap.get("provider") or "").lower())

    def test_03_token_lifecycle_complete(self) -> None:
        token = self._mint_complete_token()
        verify = self._http(
            "/siteverify",
            method="POST",
            form={"secret": "mock-secret", "response": token},
            scenario="hcaptcha-live.mock-v1",
        )
        self.assertTrue(verify.get("success"))

    def test_04_wrong_token_fails_createaccount(self) -> None:
        createtoken = self._create_token()
        payload = self.api(
            {
                "action": "createaccount",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "retype": MOCK_PASSWORD,
                "createtoken": createtoken,
                "createreturnurl": "https://www.wikipedia.org",
                "captchaWord": "not-a-real-token",
            },
            scenario="hcaptcha-wrong-token",
        )
        ca = payload["createaccount"]
        self.assertEqual(ca["status"], "FAIL")
        self.assertEqual(ca.get("messagecode"), "captcha-createaccount-fail")

    def test_05_expired_token_fails(self) -> None:
        minted = self._http("/challenge/mint", method="POST", form={}, record=False)
        token = minted["token"]
        self._http(
            "/challenge/complete",
            method="POST",
            form={"token": token},
            record=False,
        )
        expired = self._http(
            "/challenge/expire",
            method="POST",
            form={"token": token},
            scenario="hcaptcha-expired",
        )
        self.assertEqual(expired["status"], "expired")
        createtoken = self._create_token()
        payload = self.api(
            {
                "action": "createaccount",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "retype": MOCK_PASSWORD,
                "createtoken": createtoken,
                "createreturnurl": "https://www.wikipedia.org",
                "captchaWord": token,
            },
            scenario="hcaptcha-expired",
        )
        self.assertEqual(payload["createaccount"]["status"], "FAIL")

    def test_06_cancelled_dialog_fails(self) -> None:
        minted = self._http("/challenge/mint", method="POST", form={}, record=False)
        token = minted["token"]
        closed = self._http(
            "/challenge/cancel",
            method="POST",
            form={"token": token},
            scenario="hcaptcha-cancelled",
        )
        self.assertEqual(closed["status"], "closed")
        createtoken = self._create_token()
        payload = self.api(
            {
                "action": "createaccount",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "retype": MOCK_PASSWORD,
                "createtoken": createtoken,
                "createreturnurl": "https://www.wikipedia.org",
                "captchaWord": token,
            },
            scenario="hcaptcha-cancelled",
        )
        self.assertEqual(payload["createaccount"]["status"], "FAIL")

    def test_07_correct_token_createaccount_pass(self) -> None:
        captcha_word = self._mint_complete_token()
        createtoken = self._create_token()
        payload = self.api(
            {
                "action": "createaccount",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "retype": MOCK_PASSWORD,
                "createtoken": createtoken,
                "createreturnurl": "https://www.wikipedia.org",
                "captchaWord": captcha_word,
            },
            scenario="hcaptcha-live.mock-v1",
        )
        ca = payload["createaccount"]
        self.assertEqual(ca["status"], "PASS")
        self.assertEqual(ca["username"], MOCK_USER)

    def test_08_token_posted_once_not_reused(self) -> None:
        captcha_word = self._mint_complete_token()
        createtoken = self._create_token()
        first = self.api(
            {
                "action": "createaccount",
                "username": MOCK_USER + "A",
                "password": MOCK_PASSWORD,
                "retype": MOCK_PASSWORD,
                "createtoken": createtoken,
                "createreturnurl": "https://www.wikipedia.org",
                "captchaWord": captcha_word,
            },
            scenario="hcaptcha-token-once",
        )
        self.assertEqual(first["createaccount"]["status"], "PASS")
        second = self.api(
            {
                "action": "createaccount",
                "username": MOCK_USER + "B",
                "password": MOCK_PASSWORD,
                "retype": MOCK_PASSWORD,
                "createtoken": createtoken,
                "createreturnurl": "https://www.wikipedia.org",
                "captchaWord": captcha_word,
            },
            scenario="hcaptcha-token-once",
        )
        self.assertEqual(second["createaccount"]["status"], "FAIL")

    def test_09_empty_captcha_word_fails(self) -> None:
        createtoken = self._create_token()
        payload = self.api(
            {
                "action": "createaccount",
                "username": MOCK_USER,
                "password": MOCK_PASSWORD,
                "retype": MOCK_PASSWORD,
                "createtoken": createtoken,
                "createreturnurl": "https://www.wikipedia.org",
            },
            scenario="hcaptcha-missing-word",
        )
        self.assertEqual(payload["createaccount"]["status"], "FAIL")
        self.assertEqual(payload["createaccount"].get("messagecode"), "captcha-createaccount-fail")


def build_report(
    port: int, samples: list[dict[str, Any]], passed: bool, failures: list[str]
) -> dict[str, Any]:
    return {
        "schemaVersion": 1,
        "feature": "captcha-hcaptcha-mock-v1",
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
        "behaviorIds": [
            "captcha.hcaptcha.live-challenge",
            "createaccount.register.hcaptcha",
        ],
        "privateMediaWikiStillSimpleCaptcha": {
            "endpoint": "http://127.0.0.1:18765",
            "reason": "Frozen MW ConfirmEdit is SimpleCaptcha math text/plain; HCaptcha extension not armed for createaccount",
            "preferredPath": "AuthManager hCaptcha mock_pass harness :18781 (this pack)",
            "rejectedPath": "Do not invent dual_pass from edit/createaccount/talk SimpleCaptcha",
        },
        "mockService": {
            "name": "hcaptcha-authmanager-mock",
            "kind": "http-mock",
            "endpoint": f"http://127.0.0.1:{port}",
            "host": "127.0.0.1",
            "port": port,
            "implements": IMPLEMENTS,
            "script": "scripts/serve_hcaptcha_mock.py",
            "contractTests": "scripts/test_hcaptcha_mock.py",
            "apiPaths": ["/w/api.php", "/api.php"],
            "siteKey": SITE_KEY,
            "mockUser": MOCK_USER,
            "createtoken": MOCK_CREATE_TOKEN,
        },
        "endpoints": [
            {
                "method": "GET",
                "path": "/health",
                "purpose": "mock health",
            },
            {
                "method": "GET",
                "path": "/w/api.php?action=query&meta=tokens&type=createaccount",
                "purpose": "createaccount token",
            },
            {
                "method": "GET",
                "path": "/w/api.php?action=query&meta=authmanagerinfo&amirequestsfor=create",
                "purpose": "HCaptchaAuthenticationRequest armed on create",
            },
            {
                "method": "POST",
                "path": "/challenge/mint|/challenge/complete|/challenge/expire|/challenge/cancel",
                "purpose": "token lifecycle (ready→complete / expired / closed)",
                "scenarioId": "hcaptcha-live.mock-v1",
            },
            {
                "method": "POST",
                "path": "/siteverify",
                "purpose": "loopback siteverify (not real hcaptcha.com)",
            },
            {
                "method": "POST",
                "path": "/w/api.php?action=createaccount",
                "purpose": "captchaWord token → PASS/FAIL",
                "scenarioId": "hcaptcha-live.mock-v1",
            },
        ],
        "contract": {
            "authmanagerinfoHCaptcha": {
                "requestId": HCAPTCHA_REQUEST_ID,
                "providerContains": "hcaptcha",
                "fields": ["captchaWord"],
                "noCaptchaId": True,
                "metadata": {
                    "type": "hcaptcha",
                    "mime": "application/javascript",
                    "key": SITE_KEY,
                },
            },
            "liveChallengeLifecycle": {
                "mint": "ready",
                "complete": "complete + token",
                "expire": "expired (createaccount FAIL)",
                "cancel": "closed (createaccount FAIL)",
            },
            "correctToken": {
                "status": "PASS",
                "username": MOCK_USER,
            },
            "wrongOrMissingToken": {
                "status": "FAIL",
                "messagecode": "captcha-createaccount-fail",
            },
            "tokenSingleUse": True,
        },
        "sampleRequests": samples[:32],
        "contractTests": {
            "passed": passed,
            "failures": failures,
            "expected": 9,
        },
        "notes": [
            "Host-level AuthManager hCaptcha contract for Harmony HCaptcha.ts + MediaWiki.ts kind=hcaptcha + Android HCaptchaHelper / hasHCaptchaRequest.",
            "Preferred over live Wikimedia hCaptcha network challenge; MW 18765 remains SimpleCaptcha.",
            "NOT dual_pass; NOT edit/createaccount/talk SimpleCaptcha adjacency.",
            "Device UI dual deferred (storage-429 holds devices); NON-DEVICE ticket.",
            "agentResult=false; fullClientParity=false; taskBindingsChanged=false.",
        ],
        "clientPaths": {
            "harmony": [
                "clients/wikipedia-android/harmony/entry/src/main/ets/core/HCaptcha.ts",
                "clients/wikipedia-android/harmony/entry/src/main/ets/core/MediaWiki.ts",
                "clients/wikipedia-android/harmony/entry/src/main/ets/pages/Index.ets",
            ],
            "android": [
                "HCaptchaHelper",
                "CreateAccountActivity HandleHCaptcha",
                "MwQueryResult.hasHCaptchaRequest",
            ],
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--port", type=int, default=0, help="0 = ephemeral; use 18781 for fixed mock port"
    )
    parser.add_argument("--write-report", action="store_true")
    parser.add_argument("--report-dir", type=Path, default=REPORT_DIR)
    args = parser.parse_args()

    HCaptchaMockContractTests.bind_port = args.port
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(HCaptchaMockContractTests)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    failures = [f"{t}:{e}" for t, e in (result.failures + result.errors)]
    passed = result.wasSuccessful()
    port = getattr(HCaptchaMockContractTests, "bound_port", args.port or DEFAULT_PORT)
    samples = list(getattr(HCaptchaMockContractTests, "samples", []))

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
                    "# captcha-hcaptcha-mock-v1",
                    "",
                    "Loopback AuthManager **hCaptcha** mock for Wikipedia `captcha.hcaptcha.live-challenge` (+ createaccount register path).",
                    "",
                    f"- Endpoint: `http://127.0.0.1:{DEFAULT_PORT}`",
                    "- Start: `python scripts/serve_hcaptcha_mock.py --port 18781`",
                    "- Contract: `python scripts/test_hcaptcha_mock.py --write-report`",
                    "- Scenario: `hcaptcha-live.mock-v1` → `mock_pass` (not `dual_pass`)",
                    "- Why mock: MW `:18765` ConfirmEdit is SimpleCaptcha; live Wikimedia hCaptcha needs network widget — prefer AuthManager harness.",
                    "- Honesty: **not** edit/createaccount/talk SimpleCaptcha dual; `agentResult=false`; `fullClientParity=false`; NON-DEVICE.",
                    "",
                    "## Leftovers",
                    "",
                    "- `captcha.registration.simplecaptcha` — stays `harmony_only` (device dual later; not this mock)",
                    "- `captcha.reload-expiry-errors` — FancyCaptcha reload matrix still `unverified`",
                    "- Device WebView/SDK live challenge dual deferred (storage-429 holds devices)",
                    "",
                ]
            ),
            encoding="utf-8",
        )
        print(f"Wrote {report_dir / 'report.json'} passed={passed}")

    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
