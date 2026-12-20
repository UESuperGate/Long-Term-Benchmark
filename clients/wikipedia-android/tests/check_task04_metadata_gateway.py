"""Verify only the declared HTTP fault boundary; no application or client state."""
import argparse
import hashlib
import http.client
import json
import shutil
from pathlib import Path
import time
import urllib.error
import urllib.parse
import urllib.request
from task04_gateway_host import GatewaySession
from task04_mediawiki_fixture import seed_article

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
a = p.parse_args()
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
shutil.copy2(__file__, out / 'test-source.py')
shutil.copy2(Path(__file__).with_name('task04_gateway_host.py'), out / 'gateway-host-source.py')
report = {'passed': False, 'hostBoundaryOnly': True, 'applicationInstalled': False, 'rounds': []}
fixture = seed_article('Task04Smoke' + str(int(time.time())))
(out / 'article-fixture.json').write_text(json.dumps(fixture, indent=2), encoding='utf8')
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
params = urllib.parse.urlencode({'action': 'query', 'titles': fixture['title'], 'prop': 'info|description|pageimages', 'format': 'json', 'formatversion': 2})
path = '/w/api.php?' + params
with opener.open('http://127.0.0.1:18765' + path, timeout=20) as response: direct = response.read()
try:
    for mode in ['http503', 'delay', 'disconnect']:
        case = out / mode
        case.mkdir()
        gateway = GatewaySession(case / 'service', fixture['title'], mode, delay_seconds=1)
        result = {'mode': mode, 'passed': False}
        report['rounds'].append(result)
        try:
            gateway.start()
            started = time.monotonic()
            if mode == 'http503':
                try:
                    opener.open('http://127.0.0.1:' + str(gateway.port) + path, timeout=10)
                    raise AssertionError('Expected real HTTP 503 at the selected boundary')
                except urllib.error.HTTPError as error:
                    assert error.code == 503
                    error.close()
                result['actualHttp503'] = True
            elif mode == 'delay':
                with opener.open('http://127.0.0.1:' + str(gateway.port) + path, timeout=10) as response: body = response.read()
                result['elapsedSeconds'] = time.monotonic() - started
                assert result['elapsedSeconds'] >= 1 and body == direct
                result['unchangedRealBackendBodySha256'] = hashlib.sha256(body).hexdigest()
            else:
                try:
                    with opener.open('http://127.0.0.1:' + str(gateway.port) + path, timeout=10) as response:
                        response.read()
                    raise AssertionError('Expected a transport disconnect, not an HTTP response')
                except urllib.error.HTTPError:
                    raise AssertionError('HTTP error is not the required transport failure')
                except (http.client.RemoteDisconnected, urllib.error.URLError, ConnectionError) as error:
                    result['actualDisconnectErrorType'] = type(error).__name__
            result['passed'] = True
        finally:
            result['cleanup'] = gateway.stop()
            result['passed'] = result['passed'] and result['cleanup']['passed']
    report['passed'] = all(case['passed'] for case in report['rounds'])
except Exception as error:
    report.update(errorType=type(error).__name__, error=str(error))
finally:
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
