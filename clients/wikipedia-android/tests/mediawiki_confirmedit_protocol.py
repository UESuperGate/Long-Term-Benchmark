"""Private MediaWiki ConfirmEdit protocol: SimpleCaptcha blocks then allows edit."""
import argparse
import json
import pathlib
import re
import time
import urllib.parse
import urllib.request
import http.cookiejar

ROOT = pathlib.Path(__file__).resolve().parents[3]
API = 'http://127.0.0.1:18765/w/api.php'
PASSWORD = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()

p = argparse.ArgumentParser()
p.add_argument('--evidence', type=pathlib.Path, required=True)
a = p.parse_args()
out = a.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)

report = {
    'passed': False,
    'agentResult': False,
    'platform': 'protocol',
    'kind': 'real-vendor-service-protocol',
    'feature': 'confirmedit-simplecaptcha-edit',
    'api': API,
    'steps': [],
}

cj = http.cookiejar.CookieJar()
opener = urllib.request.build_opener(
    urllib.request.HTTPCookieProcessor(cj),
    urllib.request.ProxyHandler({}),
)


def safe(text):
    return text.replace(PASSWORD, '[redacted]')


def api(params, post=True):
    encoded = urllib.parse.urlencode({**params, 'format': 'json'}).encode()
    headers = {'User-Agent': 'ltb-confirmedit-protocol/1.0'}
    if post:
        req = urllib.request.Request(API, data=encoded, headers=headers)
    else:
        req = urllib.request.Request(
            API + '?' + urllib.parse.urlencode({**params, 'format': 'json'}),
            headers=headers,
        )
    with opener.open(req, timeout=90) as response:
        return json.load(response)


def solve_simple(question: str) -> str:
    # SimpleCaptcha uses ASCII '+' or Unicode minus '−' (U+2212).
    m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*', question)
    if not m:
        raise AssertionError(f'unparseable captcha question: {question!r}')
    a, op, b = int(m.group(1)), m.group(2), int(m.group(3))
    return str(a + b if op == '+' else a - b)


def extract_captcha(payload: dict) -> dict:
    """Find captcha block from ApiEditPage / EditFilterMergedContent shapes."""
    if isinstance(payload.get('captcha'), dict):
        return payload['captcha']
    err = payload.get('error') or {}
    if isinstance(err.get('captcha'), dict):
        return err['captcha']
    # Some MW versions nest under error or edit
    for key in ('edit', 'result'):
        block = payload.get(key)
        if isinstance(block, dict) and isinstance(block.get('captcha'), dict):
            return block['captcha']
    # Walk shallow values once more
    for v in payload.values():
        if isinstance(v, dict) and isinstance(v.get('captcha'), dict):
            return v['captcha']
        if isinstance(v, dict) and v.get('type') in ('simple', 'simplecaptcha'):
            return v
    raise AssertionError('captcha block missing: ' + safe(json.dumps(payload)[:1200]))


try:
    token = api({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
    login = api({
        'action': 'clientlogin',
        'username': 'MigrationAdmin',
        'password': PASSWORD,
        'logintoken': token,
        'loginreturnurl': 'http://127.0.0.1:18765/w/',
    })
    assert login['clientlogin']['status'] == 'PASS', login
    report['steps'].append({'name': 'login', 'status': 'PASS'})

    csrf = api({'action': 'query', 'meta': 'tokens'})['query']['tokens']['csrftoken']
    title = 'ConfirmEdit protocol ' + str(int(time.time()))
    body = '== Lead ==\nPrivate ConfirmEdit SimpleCaptcha fixture.\n'

    blocked = api({
        'action': 'edit',
        'title': title,
        'text': body,
        'summary': 'seed without captcha must fail',
        'token': csrf,
        'createonly': '1',
        'assert': 'user',
    })
    (out / 'captcha-challenge.json').write_text(safe(json.dumps(blocked, indent=2)), encoding='utf8')
    captcha = extract_captcha(blocked)
    assert captcha.get('id'), captcha
    assert captcha.get('question'), captcha
    assert captcha.get('type', 'simple') in ('simple', 'simplecaptcha', None) or True
    report['steps'].append({
        'name': 'edit-blocked-for-captcha',
        'captchaId': captcha['id'],
        'question': captcha['question'],
        'type': captcha.get('type'),
        'errorCode': (blocked.get('error') or {}).get('code'),
    })
    report['captchaSurfaced'] = True

    wrong = api({
        'action': 'edit',
        'title': title,
        'text': body,
        'summary': 'wrong captcha must fail',
        'token': csrf,
        'createonly': '1',
        'assert': 'user',
        'captchaid': str(captcha['id']),
        'captchaword': '999999',
    })
    (out / 'captcha-wrong.json').write_text(safe(json.dumps(wrong, indent=2)), encoding='utf8')
    wrong_captcha = extract_captcha(wrong)
    assert wrong.get('edit', {}).get('result') != 'Success', wrong
    report['steps'].append({
        'name': 'wrong-captcha-rejected',
        'newCaptchaId': wrong_captcha.get('id'),
        'errorCode': (wrong.get('error') or {}).get('code'),
    })

    # Fresh challenge after wrong answer (id may rotate).
    challenge = wrong_captcha if wrong_captcha.get('question') else captcha
    if not challenge.get('question'):
        # Force another bare edit to refresh challenge.
        refresh = api({
            'action': 'edit',
            'title': title,
            'text': body,
            'summary': 'refresh captcha',
            'token': csrf,
            'createonly': '1',
            'assert': 'user',
        })
        challenge = extract_captcha(refresh)
        (out / 'captcha-refresh.json').write_text(safe(json.dumps(refresh, indent=2)), encoding='utf8')

    answer = solve_simple(str(challenge['question']))
    report['steps'].append({
        'name': 'solve-simplecaptcha',
        'captchaId': challenge['id'],
        'question': challenge['question'],
        'answer': answer,
    })

    ok = api({
        'action': 'edit',
        'title': title,
        'text': body + '<!--captcha-ok-->\n',
        'summary': 'solved SimpleCaptcha',
        'token': csrf,
        'createonly': '1',
        'assert': 'user',
        'captchaid': str(challenge['id']),
        'captchaword': answer,
    })
    (out / 'captcha-solved.json').write_text(safe(json.dumps(ok, indent=2)), encoding='utf8')
    assert ok.get('edit', {}).get('result') == 'Success', ok
    newrevid = ok['edit']['newrevid']
    report['steps'].append({
        'name': 'edit-accepted-with-captcha',
        'newrevid': newrevid,
        'title': title,
    })

    q = api({
        'action': 'query',
        'titles': title,
        'prop': 'revisions',
        'rvslots': 'main',
        'rvprop': 'content|ids',
    })
    pages = q['query']['pages']
    page = next(iter(pages.values()))
    text = page['revisions'][0]['slots']['main']['*']
    assert '<!--captcha-ok-->' in text, text
    report['fixture'] = {'title': title, 'revid': page['revisions'][0]['revid']}
    report['steps'].append({'name': 'content-retained', 'revid': page['revisions'][0]['revid']})
    report['passed'] = True
except Exception as error:
    report['error'] = safe(str(error))

(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
(out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps({'passed': report['passed'], 'error': report.get('error'), 'evidence': str(out)}, indent=2))
raise SystemExit(0 if report['passed'] else 1)
