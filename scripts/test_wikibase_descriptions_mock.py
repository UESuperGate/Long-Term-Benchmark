#!/usr/bin/env python3
"""Host-level contract tests for scripts/serve_wikibase_descriptions_mock.py.

Covers CSRF + wbsetdescription / wbsetlabel write with independent wbgetentities
readback — the paths previously blocked by mediawiki-wikibase-descriptions-blocked-v1.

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

from serve_wikibase_descriptions_mock import (  # noqa: E402
    DEFAULT_PORT,
    IMPLEMENTS,
    MOCK_CSRF,
    WikibaseStore,
    start_server,
)

REPORT_DIR = ROOT / "audits/wikipedia_full_migration_20261210/wikibase-descriptions-mock-v1"
SCENARIO_IDS = [
    "wikibase-descriptions-edit-readback.mock-v1",
    "wikidata-wbsetdescription.mock-v1",
    "commons-wbsetlabel.mock-v1",
]


class WikibaseDescriptionsMockContractTests(unittest.TestCase):
    base: str
    samples: list[dict[str, Any]]
    _server = None
    _store: WikibaseStore | None = None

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
                    "url": (self.base + "/w/api.php").replace(self.base, f"http://127.0.0.1:{DEFAULT_PORT}")
                    + ("" if method != "GET" else "?" + query),
                    "requestBody": params if method != "GET" else None,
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

    def test_01_health_and_siteinfo(self) -> None:
        req = urllib.request.Request(self.base + "/health")
        with urllib.request.urlopen(req, timeout=5) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
        self.assertTrue(payload.get("ok"))
        self.assertEqual(payload.get("service"), "wikibase-descriptions-mock")
        for name in ("wbsetdescription", "wbsetlabel", "wbgetentities"):
            self.assertIn(name, payload.get("implements") or [])

        info = self.api(
            {"action": "query", "meta": "siteinfo", "siprop": "extensions|general"},
            method="GET",
            scenario="wikidata-wbsetdescription.mock-v1",
        )
        names = [item.get("name", "") for item in info.get("query", {}).get("extensions", [])]
        self.assertTrue(any("wikibase" in n.lower() for n in names))
        self.assertTrue(any("commons" in n.lower() or "mediainfo" in n.lower() for n in names))

    def test_02_csrf_token(self) -> None:
        payload = self.api(
            {"action": "query", "meta": "tokens", "type": "csrf"},
            method="GET",
            scenario="wikidata-wbsetdescription.mock-v1",
        )
        self.assertEqual(payload["query"]["tokens"]["csrftoken"], MOCK_CSRF)

    def test_03_wbsetdescription_write_readback(self) -> None:
        # Mirror MediaWiki.submitDescription non-English path: CSRF → wbsetdescription → readback.
        token = self.api(
            {"action": "query", "meta": "tokens", "type": "csrf"},
            method="GET",
            scenario="wikidata-wbsetdescription.mock-v1",
        )["query"]["tokens"]["csrftoken"]
        written = self.api(
            {
                "action": "wbsetdescription",
                "language": "de",
                "uselang": "de",
                "site": "dewiki",
                "title": "Erde",
                "value": "Dritter Planet vom der Sonne",
                "summary": "Kommentar",
                "token": token,
                "assert": "user",
            },
            scenario="wikidata-wbsetdescription.mock-v1",
        )
        self.assertEqual(written.get("success"), 1)
        entity = written.get("entity") or {}
        self.assertEqual(entity.get("id"), "Q2")
        self.assertIsInstance(entity.get("lastrevid"), int)
        self.assertGreater(entity["lastrevid"], 50)
        self.assertEqual(
            (entity.get("descriptions") or {}).get("de", {}).get("value"),
            "Dritter Planet vom der Sonne",
        )

        readback = self.api(
            {
                "action": "wbgetentities",
                "sites": "dewiki",
                "titles": "Erde",
                "props": "descriptions|labels|info",
            },
            method="GET",
            scenario="wikidata-wbsetdescription.mock-v1",
        )
        q2 = (readback.get("entities") or {}).get("Q2") or {}
        self.assertEqual(
            (q2.get("descriptions") or {}).get("de", {}).get("value"),
            "Dritter Planet vom der Sonne",
        )
        self.assertEqual(q2.get("lastrevid"), entity["lastrevid"])

    def test_04_wbsetlabel_commons_write_readback(self) -> None:
        token = self.api(
            {"action": "query", "meta": "tokens", "type": "csrf"},
            method="GET",
            scenario="commons-wbsetlabel.mock-v1",
        )["query"]["tokens"]["csrftoken"]
        written = self.api(
            {
                "action": "wbsetlabel",
                "language": "en",
                "uselang": "en",
                "site": "commonswiki",
                "title": "File:Mona Lisa.jpg",
                "value": "Portrait of a woman",
                "summary": "Caption note",
                "token": token,
                "assert": "user",
            },
            scenario="commons-wbsetlabel.mock-v1",
        )
        self.assertEqual(written.get("success"), 1)
        entity = written.get("entity") or {}
        self.assertEqual(entity.get("id"), "M1")
        self.assertIsInstance(entity.get("lastrevid"), int)
        self.assertEqual(
            (entity.get("labels") or {}).get("en", {}).get("value"),
            "Portrait of a woman",
        )

        readback = self.api(
            {
                "action": "wbgetentities",
                "sites": "commonswiki",
                "titles": "File:Mona Lisa.jpg",
                "props": "labels|info",
            },
            method="GET",
            scenario="commons-wbsetlabel.mock-v1",
        )
        m1 = (readback.get("entities") or {}).get("M1") or {}
        self.assertEqual(
            (m1.get("labels") or {}).get("en", {}).get("value"),
            "Portrait of a woman",
        )
        self.assertEqual(m1.get("lastrevid"), entity["lastrevid"])

    def test_05_badtoken_and_non_file_label(self) -> None:
        self.api(
            {
                "action": "wbsetdescription",
                "language": "de",
                "site": "dewiki",
                "title": "Erde",
                "value": "x",
                "token": "wrong-token",
            },
            expect_error="badtoken",
            scenario="wikidata-wbsetdescription.mock-v1",
        )
        self.api(
            {
                "action": "wbsetlabel",
                "language": "en",
                "site": "commonswiki",
                "title": "Earth",
                "value": "nope",
                "token": MOCK_CSRF,
            },
            expect_error="invalid-entity-id",
            scenario="commons-wbsetlabel.mock-v1",
        )

    def test_06_new_site_title_creates_entity(self) -> None:
        written = self.api(
            {
                "action": "wbsetdescription",
                "language": "it",
                "site": "itwiki",
                "title": "Terra",
                "value": "Terzo pianeta",
                "token": MOCK_CSRF,
            },
            scenario="wikidata-wbsetdescription.mock-v1",
        )
        eid = (written.get("entity") or {}).get("id")
        self.assertTrue(str(eid).startswith("Q"))
        readback = self.api(
            {
                "action": "wbgetentities",
                "sites": "itwiki",
                "titles": "Terra",
                "props": "descriptions",
            },
            method="GET",
            scenario="wikidata-wbsetdescription.mock-v1",
        )
        entity = (readback.get("entities") or {}).get(eid) or {}
        self.assertEqual(
            (entity.get("descriptions") or {}).get("it", {}).get("value"),
            "Terzo pianeta",
        )


def build_report(port: int, samples: list[dict[str, Any]], passed: bool, failures: list[str]) -> dict[str, Any]:
    return {
        "schemaVersion": 1,
        "feature": "wikibase-descriptions-mock-v1",
        "kind": "http-mock-harness",
        "passed": passed,
        "agentResult": False,
        "fullClientParity": False,
        "dualNativePass": False,
        "inventedPass": False,
        "scenarioIds": SCENARIO_IDS,
        "mockService": {
            "name": "wikibase-descriptions-mock",
            "kind": "http-mock",
            "endpoint": f"http://127.0.0.1:{port}",
            "implements": IMPLEMENTS,
            "script": "scripts/serve_wikibase_descriptions_mock.py",
            "contractTests": "scripts/test_wikibase_descriptions_mock.py",
            "apiPaths": ["/w/api.php", "/api.php"],
        },
        "endpoints": [
            {
                "method": "GET",
                "path": "/w/api.php?action=query&meta=tokens&type=csrf",
                "purpose": "Wikidata/Commons CSRF",
            },
            {
                "method": "GET",
                "path": "/w/api.php?action=query&meta=siteinfo&siprop=extensions|general",
                "purpose": "advertise Wikibase/Commons extensions",
            },
            {
                "method": "POST",
                "path": "/w/api.php?action=wbsetdescription",
                "purpose": "non-English Wikidata description write",
                "scenarioId": "wikidata-wbsetdescription.mock-v1",
            },
            {
                "method": "POST",
                "path": "/w/api.php?action=wbsetlabel",
                "purpose": "Commons File caption (label) write",
                "scenarioId": "commons-wbsetlabel.mock-v1",
            },
            {
                "method": "GET",
                "path": "/w/api.php?action=wbgetentities",
                "purpose": "independent description/label readback",
            },
        ],
        "sampleRequests": samples[:32],
        "contractTests": {
            "passed": passed,
            "failures": failures,
        },
        "notes": [
            "Host-level contract proof for MediaWiki.submitDescription (non-local) and submitCaption.",
            "UI dual against device clients deferred; mock_pass only claims harness write/readback.",
            "Not a real Wikibase/Commons install; do not relabel as dual_pass.",
            "Historical block retained at mediawiki-wikibase-descriptions-blocked-v1.",
        ],
        "historicalBlocked": "audits/wikipedia_full_migration_20261210/mediawiki-wikibase-descriptions-blocked-v1/report.json",
        "clientPaths": {
            "wikidataWbsetdescription": "MediaWiki.submitDescription non-local path",
            "commonsWbsetlabel": "MediaWiki.submitCaption",
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--port", type=int, default=0, help="0 = ephemeral; use 18774 for fixed mock port"
    )
    parser.add_argument("--write-report", action="store_true")
    parser.add_argument("--report-dir", type=Path, default=REPORT_DIR)
    args = parser.parse_args()

    WikibaseDescriptionsMockContractTests.bind_port = args.port
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(WikibaseDescriptionsMockContractTests)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    failures = [f"{t}:{e}" for t, e in (result.failures + result.errors)]
    passed = result.wasSuccessful()
    port = getattr(WikibaseDescriptionsMockContractTests, "bound_port", args.port or DEFAULT_PORT)
    samples = list(getattr(WikibaseDescriptionsMockContractTests, "samples", []))

    if args.write_report:
        report_dir = args.report_dir
        report_dir.mkdir(parents=True, exist_ok=True)
        report = build_report(port if args.port else DEFAULT_PORT, samples, passed, failures)
        report["mockService"]["endpoint"] = f"http://127.0.0.1:{DEFAULT_PORT}"
        report["mockService"]["testBindPort"] = port
        (report_dir / "report.json").write_text(
            json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        (report_dir / "README.md").write_text(
            "\n".join(
                [
                    "# wikibase-descriptions-mock-v1",
                    "",
                    "Loopback Wikibase/Commons structured-description mock for Wikipedia description edit/readback.",
                    "",
                    f"- Endpoint: `http://127.0.0.1:{DEFAULT_PORT}`",
                    "- Start: `python scripts/serve_wikibase_descriptions_mock.py --port 18774`",
                    "- Contract: `python scripts/test_wikibase_descriptions_mock.py --write-report`",
                    "- Scenarios: `wikidata-wbsetdescription.mock-v1`, `commons-wbsetlabel.mock-v1`",
                    "- Status: `mock_pass` harness (not `dual_pass`; `agentResult=false`; `inventedPass=false`)",
                    "",
                ]
            ),
            encoding="utf-8",
        )
        print(f"Wrote {report_dir / 'report.json'} passed={passed}")

    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
