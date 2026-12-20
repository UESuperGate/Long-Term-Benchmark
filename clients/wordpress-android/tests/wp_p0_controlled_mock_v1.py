#!/usr/bin/env python3
"""Controlled HTTP loopback mock harness for WordPress P0 domains: stats, plans, prefs, support."""

from __future__ import annotations

import json
import os
import pathlib
import subprocess
import tempfile
import threading
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = pathlib.Path(__file__).resolve().parents[3]
CORE_DIR = ROOT / "clients" / "wordpress-android" / "harmony" / "entry" / "src" / "main" / "ets" / "core"
OUT_DIR = ROOT / "audits" / "native_dependency_migration_20261210" / "wordpress-p0-controlled-mock-20261217-v1"
REPORT_PATH = OUT_DIR / "report.json"

HOST = "127.0.0.1"
PORT = 18785
TSC_PATH = "C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript"


class WpMockState:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.prefs: dict[str, object] = {
            "themeMode": "system",
            "gutenbergDefaultForNewPosts": True,
            "maxImageUploadWidth": 2000,
            "imageUploadQuality": 85,
            "stripImageLocation": False,
            "analyticsEnabled": True,
        }
        self.tickets: list[dict[str, object]] = []
        self.endpoints_hit: list[str] = []


STATE = WpMockState()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:  # noqa: A002
        return

    def _send_json(self, code: int, payload: object, extra_headers: dict[str, str] | None = None) -> None:
        raw = json.dumps(payload).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        if extra_headers:
            for k, v in extra_headers.items():
                self.send_header(k, v)
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        query = urllib.parse.parse_qs(parsed.query)
        with STATE.lock:
            STATE.endpoints_hit.append(f"GET {parsed.path}")

        if parsed.path == "/rest/v1.1/sites/1001/stats/summary":
            self._send_json(
                200,
                {
                    "period": query.get("period", ["day"])[0],
                    "periodLabel": "2026-12-17",
                    "views": 1840,
                    "visitors": 460,
                    "likes": 92,
                    "comments": 19,
                },
            )
            return

        if parsed.path == "/rest/v1.1/sites/1001/stats/visits":
            mode = query.get("mode", ["unauthorized"])[0]
            if mode == "ratelimit":
                self._send_json(429, {"error": "rate_limited"}, {"Retry-After": "12"})
            elif mode == "forbidden":
                self._send_json(403, {"error": "jetpack_connection_required"})
            else:
                self._send_json(401, {"error": "unauthorized"})
            return

        if parsed.path == "/rest/v1.3/plans":
            self._send_json(
                200,
                {
                    "currentSlug": "personal-bundle",
                    "plans": [
                        {"product_id": 1, "product_slug": "free_plan"},
                        {"product_id": 1009, "product_slug": "personal-bundle"},
                        {"product_id": 1003, "product_slug": "value_bundle"},
                        {"product_id": 1008, "product_slug": "business-bundle"},
                    ],
                },
            )
            return

        if parsed.path == "/wp-json/wp/v2/settings":
            with STATE.lock:
                prefs = dict(STATE.prefs)
            self._send_json(200, prefs)
            return

        self._send_json(404, {"error": f"unknown GET {parsed.path}"})

    def do_POST(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        length = int(self.headers.get("Content-Length", "0") or "0")
        body = json.loads(self.rfile.read(length).decode("utf-8")) if length > 0 else {}
        with STATE.lock:
            STATE.endpoints_hit.append(f"POST {parsed.path}")

        if parsed.path == "/wp-json/wp/v2/settings":
            with STATE.lock:
                STATE.prefs.update(body)
                prefs = dict(STATE.prefs)
            self._send_json(200, prefs)
            return

        if parsed.path == "/rest/v1.1/help/tickets/new":
            logs = str(body.get("redactedLogs", ""))
            if "SUPER_SECRET_TOKEN" in logs or "secretpass99" in logs:
                self._send_json(400, {"error": "unredacted_secret_in_ticket"})
                return
            with STATE.lock:
                ticket_id = 7000 + len(STATE.tickets) + 1
                STATE.tickets.append({"id": ticket_id, **body})
            self._send_json(201, {"ticketId": ticket_id, "status": "queued", "contactEmail": body.get("contactEmail")})
            return

        self._send_json(404, {"error": f"unknown POST {parsed.path}"})


NODE_DRIVER = r"""
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const ts = require(process.env.LTB_TYPESCRIPT);
const coreDir = process.env.CORE_DIR;
const endpoint = process.env.MOCK_ENDPOINT;
const cache = new Map();

function load(name) {
  const clean = name.replace('./', '');
  if (cache.has(clean)) return cache.get(clean);
  const exports = {};
  const src = fs.readFileSync(path.join(coreDir, clean + '.ts'), 'utf8');
  const compiled = ts.transpileModule(src, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020, strict: true },
  });
  new Function('exports', 'require', compiled.outputText)(exports, dep => load(dep));
  cache.set(clean, exports);
  return exports;
}

const { summarizeStatsPeriod, catalogPlans } = load('WordPressStatsAndPlans');
const { defaultWordPressAppPrefs, validateAppPrefs, buildSupportTicket } = load('WordPressPrefsAndSupport');
const { classifyHttpFailure } = load('FluxCNetwork');

async function jsonFetch(url, options = {}) {
  const res = await fetch(url, options);
  const text = await res.text();
  return { status: res.status, headers: res.headers, data: text ? JSON.parse(text) : {} };
}

(async () => {
  // 1. Stats primary summary
  const statsRes = await jsonFetch(`${endpoint}/rest/v1.1/sites/1001/stats/summary?period=day`);
  assert.equal(statsRes.status, 200);
  const statsSummary = summarizeStatsPeriod(
    'DAYS',
    statsRes.data.periodLabel,
    statsRes.data.views,
    statsRes.data.visitors,
    statsRes.data.likes,
    statsRes.data.comments
  );
  assert.equal(statsSummary.views, 1840);
  assert.equal(statsSummary.viewsPerVisitor, 4);

  // 2. Stats OAuth / Jetpack failure classification
  const unauthRes = await jsonFetch(`${endpoint}/rest/v1.1/sites/1001/stats/visits?mode=unauthorized`);
  assert.equal(classifyHttpFailure(unauthRes.status).kind, 'AUTHENTICATION_ERROR');
  const forbRes = await jsonFetch(`${endpoint}/rest/v1.1/sites/1001/stats/visits?mode=forbidden`);
  assert.equal(classifyHttpFailure(forbRes.status).kind, 'AUTHORIZATION_REQUIRED');
  const rateRes = await jsonFetch(`${endpoint}/rest/v1.1/sites/1001/stats/visits?mode=ratelimit`);
  const rateClassified = classifyHttpFailure(rateRes.status, '', rateRes.headers.get('retry-after') || '');
  assert.equal(rateClassified.kind, 'RATE_LIMITED');
  assert.equal(rateClassified.retryAfterMs, 12000);

  // 3. Plans catalog reconciliation
  const plansRes = await jsonFetch(`${endpoint}/rest/v1.3/plans`);
  assert.equal(plansRes.status, 200);
  const plans = catalogPlans(plansRes.data.currentSlug);
  assert.equal(plans.length, plansRes.data.plans.length);
  assert.equal(plans.find(p => p.slug === 'personal-bundle').isCurrent, true);
  assert.equal(plans.find(p => p.slug === 'free_plan').isCurrent, false);

  // 4. Prefs validation & HTTP persistence readback
  const candidatePrefs = validateAppPrefs({
    ...defaultWordPressAppPrefs(),
    themeMode: 'dark',
    maxImageUploadWidth: 1600,
    imageUploadQuality: 15,
    stripImageLocation: true,
  });
  assert.equal(candidatePrefs.imageUploadQuality, 40);
  const putPrefs = await jsonFetch(`${endpoint}/wp-json/wp/v2/settings`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(candidatePrefs),
  });
  assert.equal(putPrefs.status, 200);
  const readbackPrefs = await jsonFetch(`${endpoint}/wp-json/wp/v2/settings`);
  assert.equal(readbackPrefs.data.themeMode, 'dark');
  assert.equal(readbackPrefs.data.imageUploadQuality, 40);
  assert.equal(readbackPrefs.data.stripImageLocation, true);

  // 5. Support ticket log sanitization & HTTP submission
  const ticket = buildSupportTicket(
    'Post sync issue',
    'Draft upload stalls on LTE',
    'author@example.org',
    'http://127.0.0.1:18785',
    [
      'Authorization: Bearer SUPER_SECRET_TOKEN',
      'password=secretpass99',
      'GET /wp-json/wp/v2/posts -> 200 OK',
    ]
  );
  assert.ok(!ticket.redactedLogs.includes('SUPER_SECRET_TOKEN'));
  assert.ok(!ticket.redactedLogs.includes('secretpass99'));
  const ticketRes = await jsonFetch(`${endpoint}/rest/v1.1/help/tickets/new`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(ticket),
  });
  assert.equal(ticketRes.status, 201);
  assert.equal(ticketRes.data.ticketId, 7001);

  console.log(JSON.stringify({
    ok: true,
    statsViewsPerVisitor: statsSummary.viewsPerVisitor,
    currentPlanSlug: plans.find(p => p.isCurrent).slug,
    persistedThemeMode: readbackPrefs.data.themeMode,
    ticketId: ticketRes.data.ticketId,
  }));
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
"""


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer((HOST, PORT), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        with tempfile.NamedTemporaryFile("w", suffix=".cjs", delete=False, encoding="utf-8") as tmp:
            tmp.write(NODE_DRIVER)
            driver_path = tmp.name
        try:
            env = os.environ.copy()
            env["LTB_TYPESCRIPT"] = TSC_PATH
            env["CORE_DIR"] = str(CORE_DIR)
            env["MOCK_ENDPOINT"] = f"http://{HOST}:{PORT}"
            proc = subprocess.run(["node", driver_path], env=env, capture_output=True, text=True, check=True)
            driver_out = json.loads(proc.stdout.strip().splitlines()[-1])
        finally:
            os.unlink(driver_path)
    finally:
        server.shutdown()
        server.server_close()

    with STATE.lock:
        hits = list(STATE.endpoints_hit)

    report = {
        "passed": True,
        "verdict": "PASS",
        "mockPass": True,
        "dualNativePass": False,
        "inventedPass": False,
        "agentResult": False,
        "taskBindingsChanged": False,
        "fullClientParity": False,
        "kind": "http-mock-harness",
        "projectId": "wordpress-android",
        "behaviorIds": [
            "stats.primary",
            "stats.oauth-or-connection",
            "WordPress.ui.plans.primary.entry",
            "WordPress.ui.prefs.primary.entry",
            "WordPress.support.primary.entry",
        ],
        "scenarioIds": [
            "stats.controlled-mock-v1",
            "stats-oauth.controlled-mock-v1",
            "plans-primary.controlled-mock-v1",
            "prefs-primary.controlled-mock-v1",
            "support-primary.controlled-mock-v1",
        ],
        "mockService": {
            "name": "wordpress-p0-controlled-mock",
            "kind": "http-mock",
            "endpoint": f"http://{HOST}:{PORT}",
            "host": HOST,
            "port": PORT,
            "implements": [
                "/rest/v1.1/sites/1001/stats/summary",
                "/rest/v1.1/sites/1001/stats/visits",
                "/rest/v1.3/plans",
                "/wp-json/wp/v2/settings",
                "/rest/v1.1/help/tickets/new",
            ],
            "script": "clients/wordpress-android/tests/wp_p0_controlled_mock_v1.py",
            "honesty": "Controlled HTTP mock harness exercising ArkTS P0 domain logic against loopback REST shapes. Does not claim real WP.com OAuth, Jetpack cloud, or dual_pass on device UI.",
        },
        "driverResult": driver_out,
        "endpointsHit": hits,
        "summary": "Controlled WordPress loopback HTTP mock harness PASS for stats summary, stats OAuth/rate-limit failure classification, plans catalog reconciliation, prefs POST/GET readback persistence, and support ticket secret redaction + submission.",
        "limitation": "Controlled HTTP mock harness only; private loopback Jetpack / WP.com blocked and production cloud remains out of scope.",
        "timestampUtc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {REPORT_PATH} ({report['verdict']})")


if __name__ == "__main__":
    main()
