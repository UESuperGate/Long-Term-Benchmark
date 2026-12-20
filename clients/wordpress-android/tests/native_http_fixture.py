"""Public redirect sink for observing real OS status/callbacks and request replay."""
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler
import hashlib
import re
import threading
from urllib.parse import urlsplit
from cloud_account_fixture import ExclusiveLoopbackHTTPServer


@contextmanager
def native_http_fixture(evidence, port=18788, extended=False):
    guard = threading.RLock()
    evidence.update(serverStopped=True, listenerStarted=False, requests=[], extendedMode=extended)

    class Handler(BaseHTTPRequestHandler):
        protocol_version = 'HTTP/1.1'

        def log_message(self, *_):
            pass

        def do_GET(self):
            self.dispatch()

        def do_POST(self):
            self.dispatch()

        def dispatch(self):
            target = urlsplit(self.path)
            if extended and target.path == '/probe/text/rcp' and self.command == 'GET' and not target.query:
                body='public 汉 😀 body'.encode('utf-8')
                with guard:
                    evidence['requests'].append({'phase':'text','mode':'rcputf8','status':200,'method':'GET','bodyLength':0})
                self.send_response(200)
                self.send_header('Content-Type','text/plain; charset=UTF-8')
                self.send_header('Content-Length',str(len(body)))
                self.send_header('Cache-Control','no-store')
                self.end_headers()
                self.wfile.write(body[:8]);self.wfile.flush();self.wfile.write(body[8:])
                return
            match = re.fullmatch(r'/probe/(start|final)/(promise|callback|stream|product|rcp|rcpstream|rcplimit)/(302|303|307|308)', target.path)
            length = int(self.headers.get('Content-Length', '0'))
            if not match or target.query or length > 4096:
                self.send_error(400)
                return
            payload = self.rfile.read(length)
            if self.command == 'POST' and payload != b'public-probe-body':
                self.send_error(400)
                return
            phase, mode, status = match.groups()
            with guard:
                evidence['requests'].append({'phase': phase, 'mode': mode, 'status': int(status),
                    'method': self.command, 'bodyLength': len(payload),
                    'bodySha256': hashlib.sha256(payload).hexdigest(),
                    'cookie': self.headers.get('Cookie', ''), 'contentType': self.headers.get('Content-Type', '')})
            body = b'public-redirect-response' if phase == 'start' else b'public-final-response'
            self.send_response(int(status) if phase == 'start' else 200)
            self.send_header('Content-Type', 'text/plain; charset=UTF-8')
            self.send_header('Content-Length', str(len(body)))
            self.send_header('Cache-Control', 'no-store')
            if phase == 'start':
                self.send_header('Location', '/probe/final/' + mode + '/' + status)
                self.send_header('Set-Cookie', 'public-probe-cookie=one; Path=/probe/final; HttpOnly')
                if extended:self.send_header('Set-Cookie','public-second-cookie=two; Path=/probe/final')
            self.end_headers()
            self.wfile.write(body)

    server = ExclusiveLoopbackHTTPServer(('127.0.0.1', port), Handler)
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    try:
        worker.start()
        evidence.update(serverStopped=False, listenerStarted=True)
        yield {'origin': 'http://127.0.0.1:' + str(server.server_port)}
    finally:
        server.shutdown()
        worker.join()
        server.server_close()
        evidence['serverStopped'] = True
