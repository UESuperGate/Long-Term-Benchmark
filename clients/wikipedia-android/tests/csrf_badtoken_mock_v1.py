"""Controlled HTTP mock harness for Wikipedia `csrf.token.retry-badtoken`.

Starts a local Python HTTP MediaWiki Action API mock on 127.0.0.1:18782 and invokes
the real TypeScript/ArkTS MediaWiki.ts implementation (transpiled to CommonJS via Node
with real fetch HttpTransport) to verify:
1. Stale first CSRF token -> HTTP 200 error code=badtoken -> automatic token refresh -> retry succeeds (newrevid=9001).
2. Double consecutive badtoken -> stops cleanly after single retry (no infinite retry loop).
3. editconflict on edit -> fails fast as EDIT_CONFLICT without retrying CSRF fetch.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
import threading
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]


class MockState:
    def __init__(self) -> None:
        self.mode = 'stale_once'
        self.token_calls = 0
        self.edit_calls = []

    def reset(self, mode: str) -> None:
        self.mode = mode
        self.token_calls = 0
        self.edit_calls = []


def make_handler(state: MockState):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, format: str, *args) -> None:
            return

        def _send_json(self, code: int, payload: dict) -> None:
            raw = json.dumps(payload).encode('utf-8')
            self.send_response(code)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self) -> None:
            parsed = urllib.parse.urlparse(self.path)
            qs = urllib.parse.parse_qs(parsed.query)
            if parsed.path == '/health':
                self._send_json(200, {'ok': True})
                return
            if parsed.path.endswith('/w/api.php') and qs.get('meta') == ['tokens']:
                state.token_calls += 1
                tok = f'tok-{state.mode}-{state.token_calls}+\\'
                self._send_json(200, {'query': {'tokens': {'csrftoken': tok}}})
                return
            self._send_json(404, {'error': {'code': 'unknown_get', 'info': self.path}})

        def do_POST(self) -> None:
            length = int(self.headers.get('Content-Length') or '0')
            body = self.rfile.read(length).decode('utf-8')
            params = urllib.parse.parse_qs(body)
            action = (params.get('action') or [''])[0]
            token = (params.get('token') or [''])[0]
            if action == 'edit':
                state.edit_calls.append(token)
                attempt = len(state.edit_calls)
                if state.mode == 'stale_once':
                    if attempt == 1:
                        self._send_json(200, {'error': {'code': 'badtoken', 'info': 'Invalid CSRF token.'}})
                        return
                    self._send_json(200, {'edit': {'result': 'Success', 'title': 'Earth', 'newrevid': 9001}})
                    return
                if state.mode == 'always_badtoken':
                    self._send_json(200, {'error': {'code': 'badtoken', 'info': 'Invalid CSRF token.'}})
                    return
                if state.mode == 'editconflict':
                    self._send_json(200, {'error': {'code': 'editconflict', 'info': 'Edit conflict detected.'}})
                    return
            self._send_json(400, {'error': {'code': 'unsupported_action', 'info': action}})

    return Handler


NODE_DRIVER = r"""
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const ts = require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');

const coreDir = process.argv[2];
const endpoint = process.argv[3];
const cache = new Map();
function load(name) {
  const key = name.replace('./', '');
  if (cache.has(key)) return cache.get(key);
  const exports = {};
  cache.set(key, exports);
  const code = fs.readFileSync(path.join(coreDir, key + '.ts'), 'utf8');
  const compiled = ts.transpileModule(code, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020, strict: true },
  }).outputText;
  new Function('exports', 'require', compiled)(exports, (dep) => load(dep));
  return exports;
}

const { MediaWiki } = load('MediaWiki');
const httpTransport = {
  async request(url, method, body) {
    const res = await fetch(url, {
      method,
      headers: method === 'POST' ? { 'Content-Type': 'application/x-www-form-urlencoded' } : {},
      body: method === 'POST' ? body : undefined,
    });
    return { status: res.status, body: await res.text() };
  },
  async clearSession() {},
};

(async () => {
  const mw = new MediaWiki(httpTransport, endpoint);
  const mode = process.argv[4];
  if (mode === 'stale_once') {
    const out = await mw.submitEdit({ language: 'en', title: 'Earth' }, 'Updated text', 'Mock retry', 100);
    assert.equal(out.revision, 9001);
    console.log(JSON.stringify({ case: mode, outcome: out }));
  } else if (mode === 'always_badtoken') {
    await assert.rejects(() => mw.submitEdit({ language: 'en', title: 'Earth' }, 'Updated text', 'Fail twice', 100), /badtoken:/);
    console.log(JSON.stringify({ case: mode, rejectedAfterSingleRetry: true }));
  } else if (mode === 'editconflict') {
    await assert.rejects(() => mw.submitEdit({ language: 'en', title: 'Earth' }, 'Updated text', 'Conflict', 100), /EDIT_CONFLICT/);
    console.log(JSON.stringify({ case: mode, conflictNoRetry: true }));
  }
})();
"""


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--port', type=int, default=18782)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    core_dir = ROOT / 'clients/wikipedia-android/harmony/entry/src/main/ets/core'
    driver_path = out / '_driver.cjs'
    driver_path.write_text(NODE_DRIVER, encoding='utf-8')
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())

    state = MockState()
    server = ThreadingHTTPServer(('127.0.0.1', args.port), make_handler(state))
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    endpoint = f'http://127.0.0.1:{args.port}'

    cases = {}
    try:
        for mode in ('stale_once', 'always_badtoken', 'editconflict'):
            state.reset(mode)
            res = subprocess.run(
                ['node', str(driver_path), str(core_dir), endpoint, mode],
                capture_output=True, text=True, encoding='utf-8', check=True, timeout=30,
            )
            cases[mode] = {
                'driverOutput': json.loads(res.stdout.strip()),
                'serverTokenCalls': state.token_calls,
                'serverEditTokens': list(state.edit_calls),
            }
        assert cases['stale_once']['serverTokenCalls'] == 2
        assert len(cases['stale_once']['serverEditTokens']) == 2
        assert cases['stale_once']['serverEditTokens'][0] != cases['stale_once']['serverEditTokens'][1]
        assert cases['always_badtoken']['serverTokenCalls'] == 2
        assert len(cases['always_badtoken']['serverEditTokens']) == 2
        assert cases['editconflict']['serverTokenCalls'] == 1
        assert len(cases['editconflict']['serverEditTokens']) == 1
    finally:
        server.shutdown()
        server.server_close()
        if driver_path.exists():
            driver_path.unlink()

    report = {
        'schemaVersion': 1,
        'feature': 'csrf-badtoken-mock-20261216-v1',
        'kind': 'http-mock-harness',
        'passed': True,
        'verdict': 'PASS',
        'agentResult': False,
        'taskBindingsChanged': False,
        'fullClientParity': False,
        'dualNativePass': False,
        'inventedPass': False,
        'mockPass': True,
        'deviceUsed': False,
        'behaviorIds': ['csrf.token.retry-badtoken'],
        'scenarioIds': ['badtoken-retry'],
        'mockService': {
            'name': 'mediawiki-csrf-badtoken-mock',
            'kind': 'http-mock',
            'endpoint': endpoint,
            'implements': ['mediawiki-action-api', 'meta-tokens-csrf', 'action-edit-badtoken-retry'],
            'script': 'clients/wikipedia-android/tests/csrf_badtoken_mock_v1.py',
        },
        'cases': cases,
        'testSourceSha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
    }
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'cases': cases}, indent=2))


if __name__ == '__main__':
    main()
