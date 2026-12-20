"""Round-owned transparent gateway: real local Wiki plus genuine public SiteMatrix."""
import argparse
import hashlib
import http.client
from http.server import BaseHTTPRequestHandler
import json
from pathlib import Path
import re
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from exclusive_http_server import ExclusiveHttpServer

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--port', type=int, default=0)
p.add_argument('--sitematrix-mode', choices=['live', 'captured-mock'], default='live')
p.add_argument('--capture', type=Path)
p.add_argument('--metadata-title', default='')
p.add_argument('--metadata-fault', choices=['none', 'http503', 'delay', 'disconnect'], default='none')
p.add_argument('--metadata-delay-seconds', type=float, default=10)
p.add_argument('--readinglists-contract', choices=['none','account-v1'], default='none')
p.add_argument('--controlled-setup-401-once',action='store_true')
p.add_argument('--readinglists-network-gate',action='store_true')
p.add_argument('--cafe-variant-metadata',action='store_true')
p.add_argument('--api-network-gate',action='store_true')
p.add_argument('--readinglist-policy-gate',action='store_true')
a = p.parse_args()
assert not a.controlled_setup_401_once or a.readinglists_contract=='account-v1'
assert not a.readinglists_network_gate or a.readinglists_contract=='account-v1'
assert not a.api_network_gate or a.readinglists_contract=='account-v1'
assert not a.readinglist_policy_gate or a.readinglists_contract=='account-v1'
assert a.metadata_fault == 'none' or re.fullmatch(r'Task04Smoke\d+', a.metadata_title) or a.metadata_title == 'Original_Title'
assert 1 <= a.metadata_delay_seconds <= 30
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
source_sha = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
lock = threading.Lock()
hop_headers = {'connection', 'keep-alive', 'proxy-authenticate', 'proxy-authorization',
    'te', 'trailer', 'transfer-encoding', 'upgrade', 'content-length'}
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
captured = None
readinglists = None
readinglists_sources = None
metadata_fixture_source = None
if a.cafe_variant_metadata:
    from task04_display_title_fixture import apply_cafe_variant
    metadata_fixture_source=hashlib.sha256(Path(__file__).with_name('task04_display_title_fixture.py').read_bytes()).hexdigest()
if a.readinglists_contract == 'account-v1':
    from task04_readinglist_accounts import ReadingListAccounts
    readinglists = ReadingListAccounts(out / 'readinglists-state.json',controlled_setup_401_once=a.controlled_setup_401_once)
    readinglists_sources = {name:hashlib.sha256(path.read_bytes()).hexdigest() for name,path in [
        ('accountBoundary',Path(__file__).with_name('task04_readinglist_accounts.py')),
        ('existingContract',ROOT/'scripts/serve_readinglists_mock.py')]}

def matrix_info(body):
    payload = json.loads(body)
    assert 'sitematrix' in payload and 'continue' not in payload
    codes = {row['code'] for row in payload['sitematrix'].values() if isinstance(row, dict)}
    assert len(codes) >= 300 and {'en', 'fr'}.issubset(codes), 'A complete language matrix is required'
    return {'sha256': hashlib.sha256(body).hexdigest(), 'bytes': len(body), 'languageCount': len(codes)}

if a.sitematrix_mode == 'captured-mock':
    assert a.capture is not None
    capture = a.capture.resolve()
    assert capture.is_relative_to(ROOT / 'audits')
    capture_report = json.loads(capture.with_name('report.json').read_text())
    assert capture_report['realPublicBackend'] and capture_report['httpStatus'] == 200
    captured = capture.read_bytes()
    assert hashlib.sha256(captured).hexdigest() == capture_report['sha256']
    matrix_info(captured)

def record(row):
    # No query values, request bodies, cookies or response auth tokens are logged.
    with lock:
        with (out / 'requests.jsonl').open('a', encoding='utf8') as stream:
            stream.write(json.dumps({'at': time.time(), **row}) + '\n')

class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, status, body, headers):
        self.send_response(status)
        for name, value in headers:
            if name.lower() not in hop_headers:
                self.send_header(name, value)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        try:
            self.wfile.write(body)
        except (ConnectionError, BrokenPipeError):
            pass

    def do_GET(self):
        self.forward()

    def do_POST(self):
        self.forward()

    def do_PUT(self):
        self.forward()

    def do_DELETE(self):
        self.forward()

    def forward(self):
        parsed = urllib.parse.urlsplit(self.path)
        if a.readinglist_policy_gate and self.command=='GET' and parsed.path=='/api/rest_v1/feed/configuration':
            enabled=(out/'policy-kill-enabled.json').exists()
            payload=json.dumps({'androidv1':{'disableReadingListSync':True,'hybridSearchEnabled':False}},separators=(',',':')).encode() if enabled else b'{"error":{"code":"controlled-config-unavailable"}}'
            status=200 if enabled else 503
            record({'route':'controlled-readinglist-policy','status':status,'killFlag':enabled,'bodySha256':hashlib.sha256(payload).hexdigest()})
            self.reply(status,payload,[('Content-Type','application/json'),('Cache-Control','no-store')]);return
        if a.api_network_gate and parsed.path=='/w/api.php' and (out/'api-unavailable.json').exists():
            record({'route':'controlled-api-unavailable','method':self.command,'path':parsed.path,'status':503})
            self.reply(503,b'{"error":{"code":"controlled-api-unavailable","info":"Controlled API network unavailable"}}',[('Content-Type','application/json')])
            return
        readinglist_path = parsed.path == '/api/rest_v1/data/lists' or parsed.path.startswith('/api/rest_v1/data/lists/') or parsed.path.startswith('/w/rest.php/readinglists/')
        if readinglists is not None and readinglist_path and a.readinglists_network_gate and (out/'readinglists-unavailable.json').exists():
            record({'route':'controlled-readinglists-unavailable','method':self.command,'path':parsed.path,'status':503})
            self.reply(503,b'{"errorKey":"controlled-unavailable","title":"Reading list network unavailable"}',[('Content-Type','application/json')])
            return
        if readinglists is not None and readinglist_path:
            try:
                raw = self.rfile.read(int(self.headers.get('Content-Length','0')))
                body = json.loads(raw) if raw.strip() else {}
                if not isinstance(body,dict):raise ValueError('Object body required')
            except (ValueError,UnicodeDecodeError):
                self.reply(400,b'{"key":"bad-request"}',[('Content-Type','application/json')])
                return
            try:
                status,payload = readinglists.handle(self.command,parsed.path,
                    urllib.parse.parse_qs(parsed.query),body,self.headers.get('Cookie',''))
                encoded = json.dumps(payload,ensure_ascii=False).encode()
                record({'route':'account-scoped-readinglists-mock','method':self.command,'path':parsed.path,
                        'status':status,'bytes':len(encoded)})
                self.reply(status,encoded,[('Content-Type','application/json; charset=utf-8'),
                    ('Cache-Control','no-store'),('X-ReadingLists-Mock','account-v1')])
            except Exception as error:
                record({'route':'account-scoped-readinglists-mock','status':502,'errorType':type(error).__name__})
                self.reply(502,b'{"key":"authentication-boundary-unavailable"}',[('Content-Type','application/json')])
            return
        if self.command == 'GET' and parsed.path == '/_ltb_gateway_health':
            body = json.dumps({'service': 'wikipedia-task04-round-gateway', 'exclusiveBind': True,
                'sourceSha256': source_sha, 'localBackend': '127.0.0.1:18765',
                'siteMatrixMode': a.sitematrix_mode, 'responseRewritten': a.cafe_variant_metadata,
                'readingListsContract': a.readinglists_contract, 'readingListsSources': readinglists_sources,
                'controlledSetup401Once':a.controlled_setup_401_once,
                'readingListsNetworkGateEnabled':a.readinglists_network_gate,
                'cafeVariantMetadata':a.cafe_variant_metadata,'metadataFixtureSourceSha256':metadata_fixture_source,
                'apiNetworkGateEnabled':a.api_network_gate,
                'readingListPolicyGateEnabled':a.readinglist_policy_gate,
                'metadataFault': a.metadata_fault}).encode()
            self.reply(200, body, [('Content-Type', 'application/json')])
            return
        params = urllib.parse.parse_qs(parsed.query)
        action = params.get('action', [''])[0]
        metadata = self.command == 'GET' and parsed.path == '/w/api.php' and action == 'query' and \
            [title.replace('_', ' ') for title in params.get('titles', [])] == [a.metadata_title.replace('_', ' ')] and \
            'info' in params.get('prop', [''])[0].split('|') and a.metadata_fault != 'none'
        if metadata and a.metadata_fault == 'disconnect':
            record({'route': 'controlled-metadata', 'fault': 'disconnect', 'httpResponseSent': False})
            self.close_connection = True
            return
        if metadata and a.metadata_fault == 'http503':
            record({'route': 'controlled-metadata', 'fault': 'http503', 'status': 503})
            self.reply(503, b'{"error":{"code":"controlled-metadata-unavailable"}}', [('Content-Type', 'application/json')])
            return
        if metadata and a.metadata_fault == 'delay':
            record({'route': 'controlled-metadata-delay', 'phase': 'start', 'delaySeconds': a.metadata_delay_seconds})
            time.sleep(a.metadata_delay_seconds)
        if self.command == 'GET' and parsed.path == '/w/api.php' and action == 'sitematrix':
            try:
                if captured is not None:
                    body = captured
                else:
                    # The public request is anonymous. Never forward local account
                    # cookies, Authorization, or arbitrary query credentials.
                    allowed = {'action', 'smtype', 'smlangprop', 'smstate', 'smsiteprop',
                        'smlimit', 'smcontinue', 'maxage', 'smaxage', 'format', 'formatversion',
                        'errorformat', 'utf8'}
                    query = urllib.parse.urlencode({key: values for key, values in params.items() if key in allowed}, doseq=True)
                    request = urllib.request.Request('https://en.wikipedia.org/w/api.php?' + query,
                        headers={'User-Agent': 'LongTermBenchmarkMigration/1.0 (read-only client integration verification)',
                                 'Accept-Encoding': 'identity'})
                    with opener.open(request, timeout=25) as response:
                        assert response.status == 200
                        body = response.read()
                info = matrix_info(body)
                snapshot = out / ('sitematrix-' + info['sha256'] + '.json')
                snapshot.write_bytes(body)
                record({'route': 'captured-site-matrix-mock' if captured is not None else 'real-public-site-matrix',
                        'status': 200, **info})
                self.reply(200, body, [('Content-Type', 'application/json; charset=utf-8')])
            except urllib.error.HTTPError as error:
                body = error.read()
                headers = list(error.headers.items())
                record({'route': 'real-public-site-matrix', 'status': error.code})
                self.reply(error.code, body, headers)
            except Exception as error:
                record({'route': 'site-matrix', 'status': 502, 'errorType': type(error).__name__})
                self.reply(502, b'Public SiteMatrix boundary unavailable', [('Content-Type', 'text/plain')])
            return
        connection = None
        try:
            assert self.path.startswith('/') and not parsed.scheme and not parsed.netloc
            body = self.rfile.read(int(self.headers.get('Content-Length', '0')))
            headers = {name: value for name, value in self.headers.items() if name.lower() not in hop_headers}
            if parsed.path=='/w/api.php' and (a.api_network_gate or a.cafe_variant_metadata and action=='query'):
                headers={name:value for name,value in headers.items() if name.lower()!='accept-encoding'}
                headers['Accept-Encoding']='identity'
            if self.command == 'POST': headers['Content-Length'] = str(len(body))
            connection = http.client.HTTPConnection('127.0.0.1', 18765, timeout=45)
            connection.request(self.command, self.path, body=body or None, headers=headers)
            response = connection.getresponse()
            payload = response.read()
            if a.api_network_gate and parsed.path=='/w/api.php' and action=='query' and response.status==200:
                try:
                    user=json.loads(payload).get('query',{}).get('userinfo')
                    if isinstance(user,dict):
                        record({'route':'actual-account-userinfo','status':response.status,
                                'anonymous':user.get('id',0)==0 or 'anon' in user,
                                'requestCookiePresent':bool(self.headers.get('Cookie'))})
                except (ValueError,AttributeError):
                    record({'route':'actual-account-userinfo-observation','responseJsonObserved':False})
            if a.cafe_variant_metadata and response.status==200 and parsed.path=='/w/api.php' and action=='query':
                original_sha=hashlib.sha256(payload).hexdigest()
                payload,changed=apply_cafe_variant(payload)
                if changed:
                    record({'route':'controlled-cafe-variant-metadata','changedPages':changed,
                            'originalBodySha256':original_sha,'fixtureBodySha256':hashlib.sha256(payload).hexdigest(),
                            'apiIdentityUnchanged':True,'metadataFixtureSourceSha256':metadata_fixture_source})
            record({'route': 'real-local-mediawiki', 'method': self.command, 'path': parsed.path,
                    'action': action, 'status': response.status, 'bytes': len(payload),
                    **({'apiMeta':params.get('meta',[''])[0]} if a.readinglist_policy_gate and parsed.path=='/w/api.php' and self.command=='GET' else {})})
            if metadata:
                record({'route': 'controlled-metadata-delay', 'phase': 'reply', 'status': response.status,
                        'bodySha256': hashlib.sha256(payload).hexdigest(), 'bodyRewritten': False})
            self.reply(response.status, payload, response.getheaders())
        except Exception as error:
            record({'route': 'real-local-mediawiki', 'status': 502, 'errorType': type(error).__name__})
            self.reply(502, b'Local MediaWiki boundary unavailable', [('Content-Type', 'text/plain')])
        finally:
            if connection is not None: connection.close()

catalog = (ROOT / 'docs/parallel-runtime-ports-20261216.md').read_text(encoding='utf8')
reserved = {int(value) for value in re.findall(r'\b\d{4,5}\b', catalog)}
if a.port:
    rows = [line for line in catalog.splitlines() if re.match(r'\|\s*' + str(a.port) + r'\s*\|', line)]
    assert len(rows) == 1 and 'Wikipedia task04 语言矩阵辅助入口' in rows[0]
    reserved.discard(a.port)
server = None
for _ in range(50):
    candidate = ExclusiveHttpServer(('127.0.0.1', a.port), Handler)
    if candidate.server_address[1] not in reserved:
        server = candidate
        break
    candidate.server_close()
    assert not a.port, 'Preserving an unrelated catalog reservation'
assert server is not None
(out / 'service.json').write_text(json.dumps({'port': server.server_address[1], 'exclusiveBind': True,
    'sourceSha256': source_sha, 'siteMatrixMode': a.sitematrix_mode,
    'networkMockOnly': captured is not None or a.metadata_fault != 'none' or readinglists is not None or a.cafe_variant_metadata, 'localServiceOrConfigChanged': False,
    'readingListsContract': a.readinglists_contract, 'readingListsSources': readinglists_sources,
                'controlledSetup401Once':a.controlled_setup_401_once,
                'readingListsNetworkGateEnabled':a.readinglists_network_gate,
    'cafeVariantMetadata':a.cafe_variant_metadata,'metadataFixtureSourceSha256':metadata_fixture_source,
    'apiNetworkGateEnabled':a.api_network_gate,
    'readingListPolicyGateEnabled':a.readinglist_policy_gate,
    'metadataFault': a.metadata_fault,
    'metadataDelaySeconds': a.metadata_delay_seconds if a.metadata_fault == 'delay' else None,
    'cookieOrRoomOrUiRewritten': False}, indent=2), encoding='utf8')
server.serve_forever()
