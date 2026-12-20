"""Independently verify transparent real-service routing, then stop its own listener."""
import argparse
import hashlib
import http.cookiejar
import json
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import time
import urllib.parse
import urllib.request

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
a = p.parse_args()
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
script = Path(__file__).with_name('task04_service_gateway.py')
shutil.copy2(__file__, out / 'test-source.py')
shutil.copy2(script, out / 'gateway-source.py')
child = None
port = None
report = {'passed': False, 'applicationInstalled': False, 'roomOrUiInjected': False,
          'localServiceOrConfigChanged': False, 'siteMatrixMode': 'live'}
try:
    with (out / 'stdout.log').open('wb') as stdout, (out / 'stderr.log').open('wb') as stderr:
        child = subprocess.Popen([sys.executable, str(script), '--evidence', str(out / 'service')],
            cwd=ROOT, stdout=stdout, stderr=stderr, creationflags=subprocess.CREATE_NO_WINDOW)
    for _ in range(100):
        assert child.poll() is None, 'Gateway failed before publishing its exclusive port'
        if (out / 'service/service.json').exists(): break
        time.sleep(.05)
    profile = json.loads((out / 'service/service.json').read_text(encoding='utf8'))
    port = profile['port']
    origin = 'http://127.0.0.1:' + str(port)
    cookies = http.cookiejar.CookieJar()
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPCookieProcessor(cookies))

    def raw(path, origin_override=None):
        request = urllib.request.Request((origin_override or origin) + path,
            headers={'Host': 'localhost', 'User-Agent': 'LTB-Task04-Gateway-Verification/1.0', 'Accept-Encoding': 'identity'})
        with opener.open(request, timeout=40) as response: return response.read()

    def api(params, post=False):
        body = urllib.parse.urlencode({'format': 'json', 'formatversion': 2, **params})
        request = urllib.request.Request(origin + '/w/api.php' + ('' if post else '?' + body),
            data=body.encode() if post else None, headers={'Host': 'localhost', 'User-Agent': 'LTB-Task04-Gateway-Verification/1.0'})
        with opener.open(request, timeout=40) as response: return json.load(response)

    health = json.loads(raw('/_ltb_gateway_health'))
    assert health['sourceSha256'] == hashlib.sha256(script.read_bytes()).hexdigest()
    assert health['exclusiveBind'] and not health['responseRewritten']
    report['gatewayIdentityVerified'] = True
    site = api({'action': 'query', 'meta': 'siteinfo'})
    assert site['query']['general']['generator'].startswith('MediaWiki')
    report['realLocalSiteInfo'] = True
    search = api({'action': 'query', 'list': 'search', 'srsearch': 'Ada Lovelace'})
    assert any(page['title'] == 'Ada Lovelace' for page in search['query']['search'])
    report['realLocalSearch'] = True
    for name, path in [('summary', '/api/rest_v1/page/summary/Ada_Lovelace'),
                       ('reader', '/api/rest_v1/page/mobile-html/Ada_Lovelace')]:
        direct = raw(path, 'http://127.0.0.1:18765')
        forwarded = raw(path)
        assert hashlib.sha256(direct).digest() == hashlib.sha256(forwarded).digest(), name + ' body changed'
        report[name + 'DirectAndGatewaySha256'] = hashlib.sha256(direct).hexdigest()
    matrix = api({'action': 'sitematrix', 'smtype': 'language', 'smlangprop': 'code|name|localname'})
    assert 'continue' not in matrix
    codes = {row['code'] for row in matrix['sitematrix'].values() if isinstance(row, dict)}
    assert len(codes) >= 300 and {'en', 'fr'}.issubset(codes)
    report['realPublicSiteMatrixLanguageCount'] = len(codes)
    private = ROOT / '_sources/integration-services/private'
    username = (private / 'mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (private / 'mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    token = api({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
    login = api({'action': 'clientlogin', 'username': username, 'password': password,
        'logintoken': token, 'loginreturnurl': 'http://localhost/w/'}, True)
    assert login.get('clientlogin', {}).get('status') == 'PASS', 'Gateway POST login failed'
    user = api({'action': 'query', 'meta': 'userinfo'})['query']['userinfo']
    assert user.get('id', 0) > 0 and not user.get('anon', False), 'Real login cookie did not survive forwarding'
    report['realPostAndCookieAuthenticated'] = True
    csrf = api({'action': 'query', 'meta': 'tokens'})['query']['tokens']['csrftoken']
    api({'action': 'logout', 'token': csrf}, True)
    user = api({'action': 'query', 'meta': 'userinfo'})['query']['userinfo']
    assert user.get('id', 0) == 0
    report['realLogoutConfirmed'] = True
    report['passed'] = True
except Exception as error:
    report['errorType'] = type(error).__name__
    report['error'] = str(error)
finally:
    if child is not None:
        try:
            if child.poll() is None:
                child.terminate()
                try: child.wait(timeout=15)
                except subprocess.TimeoutExpired:
                    child.kill()
                    child.wait(timeout=10)
        except Exception as error: report['serviceCleanupErrorType'] = type(error).__name__
        report['ownedServiceProcessAbsent'] = child.poll() is not None
        if not report['ownedServiceProcessAbsent']: report['passed'] = False
    if port:
        with socket.socket() as probe:
            probe.settimeout(1)
            report['listenerAbsenceVerified'] = probe.connect_ex(('127.0.0.1', port)) != 0
        report['port'] = port
        if not report['listenerAbsenceVerified']: report['passed'] = False
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
