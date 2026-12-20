"""Private MediaWiki editconflict protocol: baserevid stale edit is rejected."""
import argparse, hashlib, json, pathlib, time, urllib.parse, urllib.request, http.cookiejar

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
    'feature': 'editconflict-baserevid',
    'api': API,
    'steps': [],
}

cj = http.cookiejar.CookieJar()
opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj), urllib.request.ProxyHandler({}))


def safe(text):
    return text.replace(PASSWORD, '[redacted]')


def api(params, post=True):
    encoded = urllib.parse.urlencode({**params, 'format': 'json'}).encode()
    req = urllib.request.Request(
        API,
        data=encoded if post else None,
        headers={'User-Agent': 'ltb-editconflict-protocol/1.0'},
    )
    if not post:
        req = urllib.request.Request(API + '?' + urllib.parse.urlencode({**params, 'format': 'json'}), headers={'User-Agent': 'ltb-editconflict-protocol/1.0'})
    with opener.open(req, timeout=90) as response:
        return json.load(response)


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
    title = 'Edit conflict protocol ' + str(int(time.time()))
    seed = '== Lead ==\nPrivate editconflict fixture body.\n'
    created = api({
        'action': 'edit',
        'title': title,
        'text': seed,
        'summary': 'seed editconflict fixture',
        'token': csrf,
        'createonly': '1',
        'assert': 'user',
    })
    assert created.get('edit', {}).get('result') == 'Success', created
    baserevid = created['edit']['newrevid']
    report['fixture'] = {'title': title, 'baserevid': baserevid}
    report['steps'].append({'name': 'seed', 'title': title, 'baserevid': baserevid})

    winner = api({
        'action': 'edit',
        'title': title,
        'text': seed + '<!--winner-->\n',
        'summary': 'winning concurrent edit',
        'token': csrf,
        'baserevid': str(baserevid),
        'assert': 'user',
    })
    assert winner.get('edit', {}).get('result') == 'Success', winner
    winner_revid = winner['edit']['newrevid']
    report['steps'].append({'name': 'winning-edit', 'newrevid': winner_revid, 'baserevid': baserevid})

    conflict = api({
        'action': 'edit',
        'title': title,
        'text': seed + '<!--loser-->\n',
        'summary': 'stale baserevid must conflict',
        'token': csrf,
        'baserevid': str(baserevid),
        'assert': 'user',
    })
    (out / 'conflict-response.json').write_text(safe(json.dumps(conflict, indent=2)), encoding='utf8')
    error = conflict.get('error') or {}
    assert error.get('code') == 'editconflict', conflict
    report['steps'].append({
        'name': 'stale-baserevid-rejected',
        'errorCode': error.get('code'),
        'info': safe(error.get('info', '')),
        'baserevidUsed': baserevid,
        'currentAfterWinner': winner_revid,
    })
    report['editconflictSurfaced'] = True

    # Confirm page retained winning text, not loser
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
    assert '<!--winner-->' in text and '<!--loser-->' not in text, text
    report['steps'].append({'name': 'winner-retained', 'revid': page['revisions'][0]['revid']})
    report['passed'] = True
except Exception as error:
    report['error'] = safe(str(error))

(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
(out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps({'passed': report['passed'], 'error': report.get('error'), 'evidence': str(out)}, indent=2))
raise SystemExit(0 if report['passed'] else 1)
