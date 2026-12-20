"""Exclusive loopback boundary serving captured vendor bytes after HOME evidence."""
import argparse
import hashlib
import json
from pathlib import Path
import threading
import time

from exclusive_http_server import ExclusiveHttpServer
from http.server import BaseHTTPRequestHandler

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--port', type=int, default=0)
p.add_argument('--one-rate-limit', action='store_true')
p.add_argument('--rate-limit-seconds', type=int, default=90)
a = p.parse_args()
assert 1 <= a.rate_limit_seconds <= 120
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
capture = ROOT / 'audits/wikipedia_full_migration_20261210/mathjax-font-closure-v1'
rows = json.loads((capture / 'report.json').read_text())['resources']
blobs = []
for row in rows:
    path = (capture / row['file']).resolve()
    assert path.is_relative_to(capture.resolve())
    data = path.read_bytes()
    assert hashlib.sha256(data).hexdigest() == row['sha256']
    blobs.append(data)
assert len(blobs) == 40
lock = threading.Lock()
rate_limit_sent = False

def record(row):
    with lock:
        with (out / 'requests.jsonl').open('a', encoding='utf8') as stream:
            stream.write(json.dumps({'at': time.time(), 'monotonic': time.monotonic(), **row}) + '\n')

class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        global rate_limit_sent
        try:
            assert self.path.startswith('/resource/')
            index = int(self.path.removeprefix('/resource/'))
            assert 0 <= index < len(blobs)
        except (ValueError, AssertionError):
            self.send_error(404)
            return
        record({'index': index, 'phase': 'requested'})
        deadline = time.monotonic() + 180
        while not (out / 'home-confirmed.json').exists() and time.monotonic() < deadline:
            time.sleep(.1)
        if not (out / 'home-confirmed.json').exists():
            self.send_error(503)
            record({'index': index, 'phase': 'home-not-confirmed', 'status': 503})
            return
        with lock:
            rate_limited = a.one_rate_limit and index == 0 and not rate_limit_sent
            if rate_limited: rate_limit_sent = True
        if rate_limited:
            payload = b'Controlled one-time rate limit'
            record({'index': index, 'phase': 'one-rate-limit-after-home', 'status': 429, 'retryAfterSeconds': a.rate_limit_seconds})
            self.send_response(429)
            self.send_header('Retry-After', str(a.rate_limit_seconds))
            self.send_header('Content-Length', str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            return
        payload = blobs[index]
        self.send_response(200)
        self.send_header('Content-Type', rows[index]['mime'])
        self.send_header('Content-Length', str(len(payload)))
        self.end_headers()
        try:
            self.wfile.write(payload)
            self.wfile.flush()
            record({'index': index, 'phase': 'sent-after-home', 'status': 200,
                    'bytes': len(payload), 'sha256': hashlib.sha256(payload).hexdigest()})
        except (ConnectionError, BrokenPipeError):
            record({'index': index, 'phase': 'connection-closed'})

# Port zero is checked against the shared catalog before accepting requests.
import re
catalog = (ROOT / 'docs/parallel-runtime-ports-20261216.md').read_text(encoding='utf8')
reserved = {int(value) for value in re.findall(r'\b\d{4,5}\b', catalog)}
if a.port:
    reservations = [line for line in catalog.splitlines() if re.match(r'\|\s*' + str(a.port) + r'\s*\|', line)]
    assert len(reservations) == 1 and 'Wikipedia request.agent 独立SDK组件候选' in reservations[0]
    reserved.discard(a.port)
while True:
    server = ExclusiveHttpServer(('127.0.0.1', a.port), Handler)
    if server.server_address[1] not in reserved:
        break
    server.server_close()
    assert not a.port, 'The fixed port belongs to another catalog reservation'
(out / 'service.json').write_text(json.dumps({'port': server.server_address[1],
    'networkMockOnly': True, 'componentOnly': True, 'realCapturedResourceBytes': True,
    'resourceCount': 40, 'exclusiveBind': True, 'clockOrQueueInjected': False,
    'networkRelease': 'Only after real HOME command returns; no download callback injected',
    'oneRateLimit': a.one_rate_limit,
    'rateLimitSeconds': a.rate_limit_seconds if a.one_rate_limit else None,
    'sourceSha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}, indent=2), encoding='utf8')
server.serve_forever()
