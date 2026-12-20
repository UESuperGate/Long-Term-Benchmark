#!/usr/bin/env python3
"""Controlled HTTP loopback mock harness for Wikipedia P0 captcha.reload-expiry-errors."""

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
CORE_DIR = ROOT / "clients" / "wikipedia-android" / "harmony" / "entry" / "src" / "main" / "ets" / "core"
OUT_DIR = ROOT / "audits" / "wikipedia_full_migration_20261210" / "captcha-reload-expiry-mock-20261217-v1"
REPORT_PATH = OUT_DIR / "report.json"

HOST = "127.0.0.1"
PORT = 18783
TSC_PATH = "C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript"


class CaptchaMockState:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.reload_count = 0
        self.requests_seen: list[dict[str, str]] = []


STATE = CaptchaMockState()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:  # noqa: A002
        return

    def _send_json(self, code: int, payload: dict[str, object]) -> None:
        raw = json.dumps(payload).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def _params(self, body: bytes = b"") -> dict[str, str]:
        parsed = urllib.parse.urlparse(self.path)
        query = {k: v[-1] for k, v in urllib.parse.parse_qs(parsed.query).items()}
        if body:
            form = urllib.parse.parse_qs(body.decode("utf-8"))
            for k, v in form.items():
                query[k] = v[-1]
        return query

    def do_GET(self) -> None:  # noqa: N802
        self._handle(b"")

    def do_POST(self) -> None:  # noqa: N802
        length = int(self.headers.get("Content-Length", "0") or "0")
        body = self.rfile.read(length) if length > 0 else b""
        self._handle(body)

    def _handle(self, body: bytes) -> None:
        params = self._params(body)
        action = params.get("action", "")
        meta = params.get("meta", "")
        with STATE.lock:
            STATE.requests_seen.append({"action": action, "meta": meta, "captchaId": params.get("captchaId", params.get("captchaid", ""))})

        if action == "query" and "authmanagerinfo" in meta and params.get("amirequestsfor") == "create":
            with STATE.lock:
                STATE.reload_count += 1
                idx = STATE.reload_count
            cap_id = f"cap-reload-{idx}"
            self._send_json(
                200,
                {
                    "query": {
                        "tokens": {"createaccounttoken": f"ctok-{idx}"},
                        "authmanagerinfo": {
                            "requests": [
                                {
                                    "id": "CaptchaAuthenticationRequest",
                                    "provider": "FancyCaptcha",
                                    "fields": {
                                        "captchaId": {"value": cap_id},
                                        "captchaWord": {"label": "Enter the letters shown"},
                                    },
                                }
                            ]
                        },
                    }
                },
            )
            return

        if action == "createaccount":
            cap_id = params.get("captchaId", "")
            word = params.get("captchaWord", "")
            if cap_id == "cap-reload-1":
                self._send_json(
                    200,
                    {
                        "createaccount": {
                            "status": "FAIL",
                            "message": "Verification expired. Reload CAPTCHA and retry.",
                        }
                    },
                )
                return
            if cap_id == "cap-reload-2" and word != "solved-reload-2":
                self._send_json(
                    200,
                    {
                        "createaccount": {
                            "status": "FAIL",
                            "message": "Incorrect or missing CAPTCHA.",
                        }
                    },
                )
                return
            if cap_id == "cap-reload-3" and word == "solved-reload-3":
                self._send_json(
                    200,
                    {
                        "createaccount": {
                            "status": "PASS",
                            "username": params.get("username", "MockBatch7"),
                        }
                    },
                )
                return
            self._send_json(
                200,
                {
                    "createaccount": {
                        "status": "FAIL",
                        "message": "Unexpected CAPTCHA state.",
                    }
                },
            )
            return

        if action == "query" and "tokens" in meta and params.get("type") == "csrf":
            self._send_json(200, {"query": {"tokens": {"csrftoken": "csrf-mock-batch7+\\"}}})
            return

        if action == "edit":
            cap_id = params.get("captchaid", "")
            word = params.get("captchaword", "")
            if cap_id == "edit-cap-9" and word == "7":
                self._send_json(
                    200,
                    {
                        "edit": {
                            "result": "Success",
                            "newrevid": 99123,
                            "title": params.get("title", "Sandbox"),
                        }
                    },
                )
                return
            self._send_json(
                200,
                {
                    "edit": {
                        "result": "Failure",
                        "captcha": {
                            "id": "edit-cap-9",
                            "question": "What is 3 + 4?",
                            "type": "math",
                        },
                    }
                },
            )
            return

        self._send_json(404, {"error": f"unhandled action={action}"})


NODE_DRIVER = r"""
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const tsPath = process.env.LTB_TYPESCRIPT;
const ts = require(tsPath);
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

const { MediaWiki } = load('MediaWiki');
const { captchaResult } = load('HCaptcha');

const transport = {
  async request(url, method = 'GET', body = '') {
    const res = await fetch(url, {
      method,
      headers: method === 'POST' ? { 'Content-Type': 'application/x-www-form-urlencoded; charset=utf-8' } : {},
      body: method === 'POST' ? body : undefined,
    });
    const text = await res.text();
    const outHeaders = {};
    res.headers.forEach((v, k) => { outHeaders[k] = v; });
    return { status: res.status, body: text, headers: outHeaders };
  },
  async clearSession() {},
};

(async () => {
  const mw = new MediaWiki(transport, endpoint);
  const r1 = await mw.registrationInfo('en');
  assert.equal(r1.challenge.captchaId, 'cap-reload-1');
  assert.ok(r1.challenge.imageUrl.includes('wpCaptchaId=cap-reload-1'));

  await assert.rejects(
    () => mw.register('en', {
      username: 'MockBatch7',
      password: 'StrongPassword#91',
      retype: 'StrongPassword#91',
      token: r1.token,
      captchaId: r1.challenge.captchaId,
      captchaWord: 'old-expired',
    }),
    /Verification expired/i
  );

  const r2 = await mw.registrationInfo('en');
  assert.equal(r2.challenge.captchaId, 'cap-reload-2');
  await assert.rejects(
    () => mw.register('en', {
      username: 'MockBatch7',
      password: 'StrongPassword#91',
      retype: 'StrongPassword#91',
      token: r2.token,
      captchaId: r2.challenge.captchaId,
      captchaWord: 'wrong-letters',
    }),
    /Incorrect or missing CAPTCHA/i
  );

  const r3 = await mw.registrationInfo('en');
  assert.equal(r3.challenge.captchaId, 'cap-reload-3');
  const created = await mw.register('en', {
    username: 'MockBatch7',
    password: 'StrongPassword#91',
    retype: 'StrongPassword#91',
    token: r3.token,
    captchaId: r3.challenge.captchaId,
    captchaWord: 'solved-reload-3',
  });
  assert.equal(created, 'MockBatch7');

  assert.throws(() => captchaResult(JSON.stringify({ status: 'expired', token: '', message: 'Verification expired. Retry verification.' })), /Verification expired/);
  assert.throws(() => captchaResult(JSON.stringify({ status: 'closed', token: '', message: 'Verification closed. Retry verification.' })), /Verification closed/);
  assert.throws(() => captchaResult(JSON.stringify({ status: 'error', token: '', message: 'Verification unavailable. Retry verification.' })), /Verification unavailable/);
  assert.throws(() => captchaResult(JSON.stringify({ status: 'complete', token: 'x'.repeat(32769), message: 'Oversized' })), /Oversized/);
  assert.equal(captchaResult(JSON.stringify({ status: 'complete', token: 'tok-valid-99', message: 'Verification complete.' })).token, 'tok-valid-99');

  const page = { language: 'en', title: 'Sandbox', pageId: 12, revision: 99122, thumbnail: '', description: '' };
  await assert.rejects(
    () => mw.submitEdit(page, '== Test ==', 'mock captcha edit', 99122),
    /CAPTCHA_REQUIRED:\{"id":"edit-cap-9","question":"What is 3 \+ 4\?","type":"math"\}/
  );
  const edited = await mw.submitEdit(page, '== Test ==', 'mock captcha edit', 99122, '', 'edit-cap-9', '7');
  assert.equal(edited.revision, 99123);

  console.log(JSON.stringify({
    ok: true,
    reloadIds: [r1.challenge.captchaId, r2.challenge.captchaId, r3.challenge.captchaId],
    createdUser: created,
    editRevision: edited.revision,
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
        requests_count = len(STATE.requests_seen)
        reload_count = STATE.reload_count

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
        "projectId": "wikipedia-android",
        "unitId": "app/captcha",
        "behaviorIds": ["captcha.reload-expiry-errors"],
        "scenarioIds": ["captcha-reload-expiry"],
        "mockService": {
            "name": "captcha-reload-expiry-authmanager-mock",
            "kind": "http-mock",
            "endpoint": f"http://{HOST}:{PORT}/w/api.php",
            "host": HOST,
            "port": PORT,
            "implements": [
                "action=query&meta=authmanagerinfo|tokens&amirequestsfor=create&type=createaccount (CAPTCHA reload progression)",
                "action=createaccount (expired/incorrect CAPTCHA failure + reloaded challenge PASS)",
                "action=edit (CAPTCHA_REQUIRED challenge + solved math CAPTCHA retry)",
                "HCaptcha.captchaResult (expired, closed, error, oversized token rejection)",
            ],
            "script": "clients/wikipedia-android/tests/captcha_reload_expiry_mock_v1.py",
        },
        "driverResult": driver_out,
        "requestsObserved": requests_count,
        "captchaReloads": reload_count,
        "summary": "Controlled MediaWiki AuthManager + Edit Captcha loopback mock harness PASS for CAPTCHA reload progression (cap-reload-1 -> cap-reload-2 -> cap-reload-3), expired/wrong/closed/oversized errors, and edit CAPTCHA_REQUIRED retry.",
        "limitation": "Controlled local loopback HTTP harness only; production Wikimedia CAPTCHA/FancyCaptcha UI widget rendering remains external.",
        "timestampUtc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {REPORT_PATH} ({report['verdict']})")


if __name__ == "__main__":
    main()
