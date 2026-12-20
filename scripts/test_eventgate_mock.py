#!/usr/bin/env python3
"""Host-level contract tests for scripts/serve_eventgate_mock.py.

Covers streamconfigs + EventGate /v1/events (hasty/batch) + session/interaction/
instrument submit + consent suppress. Refuses thin bare POST.

Claims mock_pass harness only — not dual_pass / not fullClientParity.
Prior blocked adjacency: harmony-eventplatform-heartbeat-blocked-v1.
agentResult=false; taskBindingsChanged=false.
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

from serve_eventgate_mock import (  # noqa: E402
    DEFAULT_PORT,
    IMPLEMENTS,
    SCHEMA_APP_INTERACTION,
    SCHEMA_APP_SESSION,
    SCHEMA_PRODUCT_METRICS_BASE,
    STREAM_CONFIGS,
    EventGateStore,
    start_server,
)

REPORT_DIR = ROOT / "audits/wikipedia_full_migration_20261210/analytics-eventgate-mock-v1"
SCENARIO_IDS = [
    "analytics-session.mock-v1",
    "analytics-interaction.mock-v1",
    "analytics-batch.mock-v1",
    "analytics-consent.mock-v1",
    "tk-send.mock-v1",
]


def _session_event(**overrides: Any) -> dict[str, Any]:
    ev = {
        "$schema": SCHEMA_APP_SESSION,
        "meta": {"stream": "app_session"},
        "dt": "2026-12-14T15:00:00Z",
        "is_anon": True,
        "is_temp": False,
        "app_session_id": "abcd1234abcd1234abcd",
        "app_install_id": "ffffffff-ffff-ffff-ffff-ffffffffffff",
        "length_ms": 60000,
        "session_data": {"pages": 3},
        "languages": ["en"],
    }
    ev.update(overrides)
    return ev


def _interaction_event(**overrides: Any) -> dict[str, Any]:
    ev = {
        "$schema": SCHEMA_APP_INTERACTION,
        "meta": {"stream": "app_places_interaction"},
        "dt": "2026-12-14T15:01:00Z",
        "is_anon": True,
        "is_temp": False,
        "app_session_id": "abcd1234abcd1234abcd",
        "app_install_id": "ffffffff-ffff-ffff-ffff-ffffffffffff",
        "action": "impression",
        "active_interface": "places_map",
        "action_data": "",
        "primary_language": "en",
        "wiki_id": "en",
        "platform": "android",
    }
    ev.update(overrides)
    return ev


def _instrument_event(**overrides: Any) -> dict[str, Any]:
    ev = {
        "$schema": SCHEMA_PRODUCT_METRICS_BASE,
        "meta": {
            "stream": "apps-widgetchallenge",
            "domain": "en.wikipedia.org",
        },
        "dt": "2026-12-14T15:02:00Z",
        "action": "heartbeat",
        "action_source": "widget_challenge",
        "element_id": "widget_challenge_1",
        "agent": {
            "app_install_id": "ffffffff-ffff-ffff-ffff-ffffffffffff",
            "client_platform": "android",
            "client_platform_family": "app",
        },
        "performer": {
            "is_logged_in": False,
            "session_id": "abcd1234abcd1234abcd",
        },
    }
    ev.update(overrides)
    return ev


class EventGateMockContractTests(unittest.TestCase):
    base: str
    samples: list[dict[str, Any]]
    _server = None
    _store: EventGateStore | None = None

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

    def call(
        self,
        method: str,
        path: str,
        body: Any = None,
        *,
        expect_status: int | None = None,
        record: bool = True,
        scenario: str | None = None,
    ) -> tuple[int, Any, dict[str, str]]:
        url = self.base + path
        data = None
        headers: dict[str, str] = {}
        if body is not None:
            data = json.dumps(body, ensure_ascii=False).encode("utf-8")
            headers["Content-Type"] = "application/json"
        req = urllib.request.Request(url, data=data, method=method, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=5) as resp:
                status = resp.status
                raw = resp.read().decode("utf-8")
                hdrs = {k.lower(): v for k, v in resp.headers.items()}
        except urllib.error.HTTPError as exc:
            status = exc.code
            raw = exc.read().decode("utf-8")
            hdrs = {k.lower(): v for k, v in (exc.headers.items() if exc.headers else [])}
        payload: Any
        if raw.strip():
            try:
                payload = json.loads(raw)
            except json.JSONDecodeError:
                payload = raw
        else:
            payload = None
        if record:
            self.samples.append(
                {
                    "method": method,
                    "url": url,
                    "requestBody": body,
                    "status": status,
                    "responseBody": payload,
                    "scenarioId": scenario,
                }
            )
        if expect_status is not None:
            self.assertEqual(status, expect_status, msg=f"{method} {path} -> {payload}")
        return status, payload, hdrs

    def test_01_health_and_streamconfigs(self) -> None:
        _, health, _ = self.call("GET", "/health", expect_status=200)
        self.assertTrue(health["ok"])
        self.assertEqual(set(health["implements"]), set(IMPLEMENTS))
        qs = urllib.parse.urlencode(
            {
                "action": "streamconfigs",
                "format": "json",
                "constraints": "destination_event_service=eventgate-analytics-external",
            }
        )
        _, cfg, _ = self.call("GET", f"/w/api.php?{qs}", expect_status=200)
        streams = cfg["streams"]
        self.assertIn("app_session", streams)
        self.assertIn("app_places_interaction", streams)
        self.assertIn("apps-widgetchallenge", streams)
        self.assertEqual(
            streams["app_session"]["destination_event_service"],
            "eventgate-analytics-external",
        )
        self.assertEqual(len(streams), len(STREAM_CONFIGS))

    def test_02_refuse_thin_bare_post(self) -> None:
        # Empty body
        status, payload, _ = self.call("POST", "/v1/events?hasty=true", None, expect_status=400)
        self.assertEqual(payload["error"], "thin_bare_post_refused")
        # Empty array
        status, payload, _ = self.call("POST", "/v1/events", [], expect_status=400)
        self.assertEqual(payload["error"], "thin_bare_post_refused")
        # Object instead of array
        self.call("POST", "/v1/events", {"foo": 1}, expect_status=400)
        # Missing schema/stream
        self.call(
            "POST",
            "/v1/events?hasty=true",
            [{"dt": "2026-12-14T00:00:00Z"}],
            expect_status=400,
        )
        # Unknown stream without streamconfigs entry
        self.call(
            "POST",
            "/v1/events",
            [
                {
                    "$schema": SCHEMA_APP_SESSION,
                    "meta": {"stream": "not.a.real.stream"},
                    "dt": "2026-12-14T00:00:00Z",
                    "is_anon": True,
                    "app_session_id": "x",
                    "app_install_id": "y",
                    "length_ms": 1,
                }
            ],
            expect_status=400,
        )
        snap = self._store.snapshot()  # type: ignore[union-attr]
        self.assertEqual(snap["accepted_count"], 0)

    def test_03_session_submit(self) -> None:
        ev = _session_event()
        status, payload, _ = self.call(
            "POST",
            "/v1/events?hasty=true",
            [ev],
            expect_status=202,
            scenario="analytics-session.mock-v1",
        )
        self.assertIsNone(payload)
        snap = self._store.snapshot()  # type: ignore[union-attr]
        self.assertEqual(snap["accepted_count"], 1)
        self.assertEqual(snap["accepted"][0]["stream"], "app_session")
        self.assertEqual(snap["accepted"][0]["event"]["length_ms"], 60000)

    def test_04_interaction_submit(self) -> None:
        ev = _interaction_event()
        status, payload, _ = self.call(
            "POST",
            "/v1/events",
            [ev],
            expect_status=201,
            scenario="analytics-interaction.mock-v1",
        )
        self.assertIsNone(payload)
        snap = self._store.snapshot()  # type: ignore[union-attr]
        self.assertEqual(snap["accepted_count"], 1)
        self.assertEqual(snap["accepted"][0]["stream"], "app_places_interaction")
        self.assertEqual(snap["accepted"][0]["event"]["action"], "impression")

    def test_05_batch_mixed_streams(self) -> None:
        batch = [
            _session_event(length_ms=12000),
            _interaction_event(action="map_ready"),
            _instrument_event(),
        ]
        status, payload, _ = self.call(
            "POST",
            "/v1/events?hasty=true",
            batch,
            expect_status=202,
            scenario="analytics-batch.mock-v1",
        )
        self.assertIsNone(payload)
        snap = self._store.snapshot()  # type: ignore[union-attr]
        self.assertEqual(snap["accepted_count"], 3)
        streams = {a["stream"] for a in snap["accepted"]}
        self.assertEqual(
            streams,
            {"app_session", "app_places_interaction", "apps-widgetchallenge"},
        )

    def test_06_instrument_submit_tk(self) -> None:
        # Product-metrics instrument + widgetchallenge heartbeat (blocked-pack adjacency).
        ev = _instrument_event()
        self.call(
            "POST",
            "/v1/events?hasty=true",
            [ev],
            expect_status=202,
            scenario="tk-send.mock-v1",
        )
        # Wrong heartbeat shape refused
        bad = _instrument_event(action="click")
        self.call("POST", "/v1/events?hasty=true", [bad], expect_status=400)
        # Link-preview instrument stream (first_version product_metrics)
        link = _instrument_event()
        link["meta"] = {
            "stream": "android.product_metrics.article_link_preview_interaction",
            "domain": "en.wikipedia.org",
        }
        link["action"] = "linkclick"
        link.pop("action_source", None)
        self.call("POST", "/v1/events?hasty=true", [link], expect_status=202)
        snap = self._store.snapshot()  # type: ignore[union-attr]
        self.assertEqual(snap["accepted_count"], 2)
        self.assertEqual(snap["rejected_count"], 1)

    def test_07_consent_opt_out_suppress(self) -> None:
        self.call(
            "PUT",
            "/mock/consent",
            {"consent_opt_in": False},
            expect_status=200,
            scenario="analytics-consent.mock-v1",
        )
        self.call(
            "POST",
            "/v1/events?hasty=true",
            [_session_event(), _interaction_event()],
            expect_status=202,
            scenario="analytics-consent.mock-v1",
        )
        snap = self._store.snapshot()  # type: ignore[union-attr]
        self.assertFalse(snap["consent_opt_in"])
        self.assertEqual(snap["accepted_count"], 0)
        self.assertEqual(snap["suppressed_count"], 2)
        # Re-enable → intake works again
        self.call("PUT", "/mock/consent", {"consent_opt_in": True}, expect_status=200)
        self.call(
            "POST",
            "/v1/events?hasty=true",
            [_session_event()],
            expect_status=202,
            scenario="analytics-consent.mock-v1",
        )
        snap = self._store.snapshot()  # type: ignore[union-attr]
        self.assertEqual(snap["accepted_count"], 1)
        self.assertEqual(snap["suppressed_count"], 2)


def build_report(port: int, samples: list[dict[str, Any]], passed: bool, failures: list[str]) -> dict[str, Any]:
    return {
        "schemaVersion": 1,
        "feature": "analytics-eventgate-mock-v1",
        "kind": "http-mock-harness",
        "passed": passed,
        "verdict": "PASS" if passed else "FAIL",
        "ticketVerdict": "PASS" if passed else "FAIL",
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "dualNativePass": False,
        "inventedPass": False,
        "mockPass": True if passed else False,
        "deviceUsed": False,
        "hdcOrEmulator": False,
        "scenarioIds": SCENARIO_IDS,
        "behaviorIds": [
            "analytics.session.start-end",
            "analytics.interaction.emit",
            "analytics.eventplatform.batch",
            "analytics.consent-matrix",
            "tk.client.enqueue-and-send",
        ],
        "priorBlockedAdjacency": "audits/wikipedia_full_migration_20261210/harmony-eventplatform-heartbeat-blocked-v1/report.json",
        "prep": "audits/wikipedia_full_migration_20261210/donate-analytics-prep-20261214/README.md",
        "mockService": {
            "name": "analytics-eventgate-mock",
            "kind": "http-mock",
            "endpoint": f"http://127.0.0.1:{port}",
            "host": "127.0.0.1",
            "port": port,
            "implements": IMPLEMENTS,
            "script": "scripts/serve_eventgate_mock.py",
            "contractTests": "scripts/test_eventgate_mock.py",
            "streams": sorted(STREAM_CONFIGS.keys()),
            "apiPaths": ["/w/api.php", "/api.php", "/v1/events", "/v1/events?hasty=true"],
            "testBindPort": port,
        },
        "endpoints": [
            {"method": "GET", "path": "/health", "purpose": "mock health"},
            {
                "method": "GET",
                "path": "/w/api.php?action=streamconfigs&constraints=destination_event_service%3Deventgate-analytics-external",
                "purpose": "MediaWiki streamconfigs subset",
            },
            {
                "method": "POST",
                "path": "/v1/events?hasty=true",
                "purpose": "EventGate hasty intake (202 empty body)",
                "scenarioIds": [
                    "analytics-session.mock-v1",
                    "analytics-batch.mock-v1",
                    "tk-send.mock-v1",
                ],
            },
            {
                "method": "POST",
                "path": "/v1/events",
                "purpose": "EventGate non-hasty intake (201)",
                "scenarioIds": ["analytics-interaction.mock-v1"],
            },
            {
                "method": "PUT",
                "path": "/mock/consent",
                "purpose": "consent opt-in/out gate for suppress matrix",
                "scenarioIds": ["analytics-consent.mock-v1"],
            },
            {
                "method": "GET",
                "path": "/mock/intake",
                "purpose": "inspect accepted/rejected/suppressed events",
            },
            {
                "method": "POST",
                "path": "/mock/reset",
                "purpose": "reset store between contracts",
            },
        ],
        "contract": {
            "refuseThinBarePost": {
                "emptyBody": 400,
                "emptyArray": 400,
                "missingSchemaOrStream": 400,
                "unknownStream": 400,
                "note": "Matches blocked-pack refusal of inventing intake without streamconfigs + schema",
            },
            "session": {
                "stream": "app_session",
                "schema": SCHEMA_APP_SESSION,
                "requiredFields": [
                    "dt",
                    "is_anon",
                    "app_session_id",
                    "app_install_id",
                    "length_ms|session_data",
                ],
                "hastyStatus": 202,
            },
            "interaction": {
                "stream": "app_places_interaction",
                "schema": SCHEMA_APP_INTERACTION,
                "requiredFields": [
                    "action",
                    "active_interface",
                    "primary_language",
                    "wiki_id",
                    "platform",
                ],
                "nonHastyStatus": 201,
            },
            "batch": {
                "mixedStreams": [
                    "app_session",
                    "app_places_interaction",
                    "apps-widgetchallenge",
                ],
                "hastyStatus": 202,
            },
            "instrument": {
                "streams": [
                    "apps-widgetchallenge",
                    "android.product_metrics.article_link_preview_interaction",
                ],
                "schemaFamily": "/analytics/product_metrics/app/base/",
                "heartbeat": {
                    "action": "heartbeat",
                    "action_source": "widget_challenge",
                },
            },
            "consent": {
                "optOut": "events suppressed (accepted_count=0, suppressed_count>0)",
                "optIn": "intake resumes",
            },
        },
        "sampleRequests": samples[:32],
        "contractTests": {
            "passed": passed,
            "failures": failures,
            "expected": 7,
        },
        "notes": [
            "Host-level EventGate/streamconfigs + instrument submit/batch mock for app/analytics session/interaction/batch/consent + tk.client.enqueue-and-send.",
            "Refuses thin bare POST without streamconfigs-backed $schema+meta.stream (see harmony-eventplatform-heartbeat-blocked-v1).",
            "NOT dual_pass; NOT invent intake-analytics.wikimedia.org production; NOT device UI.",
            "tk.sampling / tk.curation / tk.full-stream-matrix remain unverified (TERMINAL-leaning after this mock).",
            "agentResult=false; fullClientParity=false; taskBindingsChanged=false; no VER-01/BENCH-01.",
        ],
        "leftovers": [
            "tk.sampling.decide unverified (Android SamplingController; no Harmony port)",
            "tk.curation.filter unverified",
            "tk.full-stream-matrix unverified residual",
            "No shared-client EventPlatform/TestKitchen Harmony transport dual",
            "Device UI emit vs mock intake not claimed (NON-DEVICE)",
            "Release-gate recount not re-run this ticket",
        ],
        "nonClaims": [
            "dual_pass",
            "fullClientParity",
            "agentResult",
            "VER-01",
            "BENCH-01",
            "real EventGate / Meta streamconfigs production",
        ],
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--port", type=int, default=0, help="0 = ephemeral; use 18780 for fixed mock port"
    )
    parser.add_argument("--write-report", action="store_true")
    parser.add_argument("--report-dir", type=Path, default=REPORT_DIR)
    args = parser.parse_args()

    EventGateMockContractTests.bind_port = args.port
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(EventGateMockContractTests)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    failures = [f"{t}:{e}" for t, e in (result.failures + result.errors)]
    passed = result.wasSuccessful()
    port = getattr(EventGateMockContractTests, "bound_port", args.port or DEFAULT_PORT)
    samples = list(getattr(EventGateMockContractTests, "samples", []))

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
                    "# analytics-eventgate-mock-v1",
                    "",
                    "Loopback **EventGate + streamconfigs + instrument submit/batch** mock for Wikipedia `app/analytics` (session / interaction / batch / consent) and `tk.client.enqueue-and-send`.",
                    "",
                    f"- Endpoint: `http://127.0.0.1:{DEFAULT_PORT}`",
                    "- Start: `python scripts/serve_eventgate_mock.py --port 18780`",
                    "- Contract: `python scripts/test_eventgate_mock.py --write-report`",
                    "- Scenarios → `mock_pass`: `analytics-session.mock-v1`, `analytics-interaction.mock-v1`, `analytics-batch.mock-v1`, `analytics-consent.mock-v1`, `tk-send.mock-v1`",
                    "- Honesty: **not** `dual_pass`; refuses thin bare POST; links prior `harmony-eventplatform-heartbeat-blocked-v1`",
                    "- Flags: `agentResult=false` · `taskBindingsChanged=false` · `fullClientParity=false` · NON-DEVICE · no VER-01/BENCH-01",
                    "",
                    "## Leftovers",
                    "",
                    "- `tk.sampling.decide` / `tk.curation.filter` / `tk.full-stream-matrix` stay unverified",
                    "- No Harmony shared-client Event Platform transport dual on first_version",
                    "",
                ]
            ),
            encoding="utf-8",
        )
        print(f"Wrote {report_dir / 'report.json'} passed={passed}")

    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
