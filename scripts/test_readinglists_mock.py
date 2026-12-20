#!/usr/bin/env python3
"""Host-level contract tests for scripts/serve_readinglists_mock.py.

Starts an ephemeral loopback mock (or --port 18772), exercises create/add/remove/
list/conflict paths matching ReadingListApi sync usage, and writes the evidence
pack report when --write-report is set.

agentResult=false; fullClientParity=false; not dual_pass.
"""
from __future__ import annotations

import argparse
import json
import sys
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any
from urllib.parse import quote, urlencode

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))

from serve_readinglists_mock import (  # noqa: E402
    DEFAULT_PORT,
    REST_PREFIXES,
    ReadingListsStore,
    start_server,
)

REPORT_DIR = ROOT / "audits/wikipedia_full_migration_20261210/readinglists-mock-v1"
TOKEN = "mock-csrf-token"


class ReadingListsMockContractTests(unittest.TestCase):
    base: str
    prefix: str
    samples: list[dict[str, Any]]
    _server = None
    _store: ReadingListsStore | None = None

    @classmethod
    def setUpClass(cls) -> None:
        port = getattr(cls, "bind_port", 0)
        cls._server, _thread, cls._store = start_server("127.0.0.1", port)
        bound = cls._server.server_address[1]
        cls.base = f"http://127.0.0.1:{bound}"
        cls.prefix = REST_PREFIXES[0]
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

    def call(
        self,
        method: str,
        rel: str,
        body: dict[str, Any] | None = None,
        *,
        csrf: bool = True,
        expect_status: int | None = None,
        record: bool = True,
        alt_prefix: str | None = None,
    ) -> tuple[int, dict[str, Any], dict[str, str]]:
        prefix = alt_prefix or self.prefix
        path = prefix.rstrip("/") + "/" if rel == "" else prefix.rstrip("/") + "/" + rel.lstrip("/")
        query = urlencode({"csrf_token": TOKEN}) if csrf and method in ("POST", "PUT", "DELETE") else ""
        url = self.base + path + (("?" + query) if query else "")
        data = None if body is None else json.dumps(body).encode("utf-8")
        req = urllib.request.Request(url, data=data, method=method)
        if data is not None:
            req.add_header("Content-Type", "application/json")
        headers: dict[str, str] = {}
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
                    "url": url.replace(self.base, "http://127.0.0.1:18772"),
                    "requestBody": body,
                    "status": status,
                    "responseBody": payload,
                    "dateHeader": headers.get("date"),
                }
            )
        if expect_status is not None:
            self.assertEqual(status, expect_status, msg=f"{method} {path} -> {payload}")
        return status, payload, headers

    def test_01_health(self) -> None:
        req = urllib.request.Request(self.base + "/health")
        with urllib.request.urlopen(req, timeout=5) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
        self.assertTrue(payload.get("ok"))
        self.assertEqual(payload.get("service"), "readinglists-mock")
        self.assertIn("readinglists/v1", payload.get("implements") or [])

    def test_02_setup_create_add_list_remove(self) -> None:
        self.call("POST", "setup", {}, expect_status=200)
        # already-set-up conflict
        status, payload, _ = self.call("POST", "setup", {}, expect_status=409)
        self.assertIn("already-set-up", str(payload.get("type") or "") + str(payload.get("key") or ""))

        status, lists, headers = self.call("GET", "", expect_status=200)
        self.assertTrue(headers.get("date"))
        self.assertTrue(any(item.get("default") for item in lists.get("lists") or []))

        status, created, _ = self.call(
            "POST", "", {"name": "Travel", "description": "trips"}, expect_status=200
        )
        list_id = int(created["id"])
        self.assertGreaterEqual(list_id, 1)

        status, entry, _ = self.call(
            "POST",
            f"{list_id}/entries/",
            {"project": "https://en.wikipedia.org", "title": "Pi"},
            expect_status=200,
        )
        entry_id = int(entry["id"])

        status, listed, _ = self.call("GET", f"{list_id}/entries/", expect_status=200)
        titles = [e["title"] for e in listed.get("entries") or []]
        self.assertIn("Pi", titles)

        self.call("DELETE", f"{list_id}/entries/{entry_id}", expect_status=200)
        status, listed2, _ = self.call("GET", f"{list_id}/entries/", expect_status=200)
        self.assertEqual(listed2.get("entries") or [], [])

        self.call("DELETE", str(list_id), expect_status=200)

    def test_03_duplicate_page_409(self) -> None:
        self.call("POST", "setup", {}, expect_status=200)
        _, created, _ = self.call("POST", "", {"name": "Science", "description": ""}, expect_status=200)
        list_id = int(created["id"])
        body = {"project": "https://en.wikipedia.org", "title": "Earth"}
        self.call("POST", f"{list_id}/entries/", body, expect_status=200)
        status, payload, _ = self.call("POST", f"{list_id}/entries/", body, expect_status=409)
        blob = str(payload.get("type") or "") + str(payload.get("key") or "")
        self.assertIn("duplicate-page", blob)

    def test_04_duplicate_list_409(self) -> None:
        self.call("POST", "setup", {}, expect_status=200)
        self.call("POST", "", {"name": "Work", "description": ""}, expect_status=200)
        status, payload, _ = self.call(
            "POST", "", {"name": "Work", "description": "again"}, expect_status=409
        )
        blob = str(payload.get("type") or "") + str(payload.get("key") or "")
        self.assertIn("duplicate-list", blob)

    def test_05_batch_add_and_changes_since(self) -> None:
        self.call("POST", "setup", {}, expect_status=200)
        _, created, _ = self.call("POST", "", {"name": "Batch", "description": ""}, expect_status=200)
        list_id = int(created["id"])
        batch = {
            "batch": [
                {"project": "https://en.wikipedia.org", "title": "Moon"},
                {"project": "https://en.wikipedia.org", "title": "Mars"},
            ]
        }
        _, ack, _ = self.call("POST", f"{list_id}/entries/batch", batch, expect_status=200)
        self.assertEqual(len(ack.get("batch") or []), 2)

        # Cursor just before process start → within retention; expect change events.
        assert self._store is not None
        from datetime import timedelta

        since_dt = self._store.created_at - timedelta(seconds=1)
        since = since_dt.strftime("%Y-%m-%dT%H:%M:%SZ")
        _, changes, _ = self.call("GET", f"changes/since/{quote(since, safe='')}", expect_status=200)
        self.assertIsInstance(changes.get("lists"), list)
        self.assertIsInstance(changes.get("entries"), list)
        self.assertTrue(changes.get("entries"))

        # too-old path (older than 30d retention horizon)
        status, payload, _ = self.call(
            "GET", "changes/since/1960-01-01T00:00:00Z", expect_status=404
        )
        blob = str(payload.get("type") or "") + str(payload.get("key") or "")
        self.assertIn("too-old", blob)

    def test_06_mediawiki_prefix_alias(self) -> None:
        alt = REST_PREFIXES[1]
        self.call("POST", "setup", {}, expect_status=200, alt_prefix=alt)
        _, created, _ = self.call(
            "POST", "", {"name": "Alias", "description": ""}, expect_status=200, alt_prefix=alt
        )
        list_id = int(created["id"])
        self.call(
            "POST",
            f"{list_id}/entries/",
            {"project": "https://en.wikipedia.org", "title": "Sun"},
            expect_status=200,
            alt_prefix=alt,
        )
        _, listed, _ = self.call("GET", f"{list_id}/entries/", expect_status=200, alt_prefix=alt)
        self.assertEqual([e["title"] for e in listed.get("entries") or []], ["Sun"])

    def test_07_csrf_required(self) -> None:
        # Direct request without token
        url = f"{self.base}{self.prefix}/setup"
        req = urllib.request.Request(url, data=b"{}", method="POST")
        req.add_header("Content-Type", "application/json")
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            urllib.request.urlopen(req, timeout=5)
        self.assertEqual(ctx.exception.code, 400)


def build_report(port: int, samples: list[dict[str, Any]], passed: bool, failures: list[str]) -> dict[str, Any]:
    endpoints = [
        {"method": "POST", "path": "/api/rest_v1/data/lists/setup", "purpose": "enable reading lists"},
        {"method": "POST", "path": "/api/rest_v1/data/lists/teardown", "purpose": "disable reading lists"},
        {"method": "GET", "path": "/api/rest_v1/data/lists/", "purpose": "list lists"},
        {"method": "POST", "path": "/api/rest_v1/data/lists/", "purpose": "create list"},
        {"method": "PUT", "path": "/api/rest_v1/data/lists/{id}", "purpose": "update list"},
        {"method": "DELETE", "path": "/api/rest_v1/data/lists/{id}", "purpose": "delete list"},
        {"method": "GET", "path": "/api/rest_v1/data/lists/{id}/entries/", "purpose": "list entries"},
        {"method": "POST", "path": "/api/rest_v1/data/lists/{id}/entries/", "purpose": "add entry"},
        {"method": "POST", "path": "/api/rest_v1/data/lists/{id}/entries/batch", "purpose": "batch add"},
        {"method": "DELETE", "path": "/api/rest_v1/data/lists/{id}/entries/{entryId}", "purpose": "remove entry"},
        {"method": "GET", "path": "/api/rest_v1/data/lists/changes/since/{date}", "purpose": "incremental sync"},
        {"method": "POST", "path": "/api/rest_v1/data/lists/… → 409 duplicate-list|duplicate-page", "purpose": "conflict"},
    ]
    return {
        "schemaVersion": 1,
        "feature": "readinglists-mock-v1",
        "kind": "http-mock-harness",
        "passed": passed,
        "agentResult": False,
        "fullClientParity": False,
        "dualNativePass": False,
        "inventedPass": False,
        "mockService": {
            "name": "readinglists-mock",
            "kind": "http-mock",
            "endpoint": f"http://127.0.0.1:{port}",
            "implements": ["readinglists/v1"],
            "script": "scripts/serve_readinglists_mock.py",
            "contractTests": "scripts/test_readinglists_mock.py",
            "prefixes": list(REST_PREFIXES),
        },
        "endpoints": endpoints,
        "sampleRequests": samples[:24],
        "contractTests": {
            "passed": passed,
            "failures": failures,
        },
        "notes": [
            "Host-level contract proof for ReadingLists sync API surface used by ReadingListApi.",
            "UI dual against device clients deferred; mock_pass only claims harness behavior.",
            "Not a real MediaWiki ReadingLists extension; do not relabel as dual_pass.",
        ],
        "historicalBlocked": "audits/wikipedia_full_migration_20261210/mediawiki-readinglist-sync-blocked-v1/report.json",
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=0, help="0 = ephemeral; use 18772 for fixed mock port")
    parser.add_argument("--write-report", action="store_true")
    parser.add_argument("--report-dir", type=Path, default=REPORT_DIR)
    args = parser.parse_args()

    ReadingListsMockContractTests.bind_port = args.port
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(ReadingListsMockContractTests)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    failures = [f"{t}:{e}" for t, e in (result.failures + result.errors)]
    passed = result.wasSuccessful()
    port = getattr(ReadingListsMockContractTests, "bound_port", args.port or DEFAULT_PORT)
    samples = list(getattr(ReadingListsMockContractTests, "samples", []))

    if args.write_report:
        report_dir = args.report_dir
        report_dir.mkdir(parents=True, exist_ok=True)
        report = build_report(port if args.port else DEFAULT_PORT, samples, passed, failures)
        # Evidence pack identity uses the policy port even if tests used ephemeral bind.
        report["mockService"]["endpoint"] = f"http://127.0.0.1:{DEFAULT_PORT}"
        report["mockService"]["testBindPort"] = port
        (report_dir / "report.json").write_text(
            json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        readme = report_dir / "README.md"
        readme.write_text(
            "\n".join(
                [
                    "# readinglists-mock-v1",
                    "",
                    "Loopback ReadingLists API mock for Wikipedia sync scenarios.",
                    "",
                    f"- Endpoint: `http://127.0.0.1:{DEFAULT_PORT}`",
                    "- Start: `python scripts/serve_readinglists_mock.py --port 18772`",
                    "- Contract: `python scripts/test_readinglists_mock.py --write-report`",
                    "- Status: `mock_pass` harness (not `dual_pass`; `agentResult=false`)",
                    "",
                ]
            ),
            encoding="utf-8",
        )
        print(f"Wrote {report_dir / 'report.json'} passed={passed}")

    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
