"""Private MediaWiki DiscussionTools authenticated publish protocol."""
from __future__ import annotations
import hashlib, http.cookiejar, json, pathlib, re, sys, time, urllib.error, urllib.parse, urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[3]
API = 'http://127.0.0.1:18765/w/api.php'
password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()

def solve_simple(question: str) -> str:
    m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*', question)
    if not m:
        raise AssertionError(f'unparseable captcha question: {question!r}')
    a, op, b = int(m.group(1)), m.group(2), int(m.group(3))
    return str(a + b if op == '+' else a - b)

def extract_captcha(payload: dict) -> dict:
    stack = [payload]
    while stack:
        value = stack.pop()
        if not isinstance(value, dict):
            continue
        captcha = value.get('captcha')
        if isinstance(captcha, dict) and captcha.get('id') and captcha.get('question'):
            return captcha
        stack.extend(v for v in value.values() if isinstance(v, dict))
    raise AssertionError('captcha block missing: ' + json.dumps(payload)[:1200])

def main() -> None:
    out = pathlib.Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else None
    if out is None:
        raise SystemExit('usage: mediawiki_talk_publish_protocol.py <evidence-dir>')
    out.mkdir(parents=True, exist_ok=False)
    report = {'passed': False, 'agentResult': False, 'feature': 'discussiontools-authenticated-publish', 'steps': []}
    cj = http.cookiejar.CookieJar()
    opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj), urllib.request.ProxyHandler({}))

    def api(params: dict, post: bool = False) -> dict:
        data = {**params, 'format': 'json', 'formatversion': '2'}
        headers = {'User-Agent': 'ltb-talk-publish-protocol/1.0'}
        if post:
            req = urllib.request.Request(API, data=urllib.parse.urlencode(data).encode(), headers=headers)
        else:
            req = urllib.request.Request(API + '?' + urllib.parse.urlencode(data), headers=headers)
        try:
            raw = opener.open(req, timeout=60).read()
        except urllib.error.HTTPError as error:
            payload = error.read().decode('utf8', 'replace')
            (out / 'http-error.json').write_text(json.dumps({'status': error.code, 'body': payload[:4000]}, indent=2), encoding='utf8')
            raise
        return json.loads(raw)

    def edit_with_captcha(params: dict) -> dict:
        csrf = api({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        first = api({**params, 'token': csrf, 'assert': 'user'}, True)
        if (first.get('edit') or {}).get('result') == 'Success' or (first.get('discussiontoolsedit') or {}).get('result') == 'success':
            return first
        captcha = extract_captcha(first)
        answer = solve_simple(captcha['question'])
        csrf = api({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        second = api({**params, 'token': csrf, 'assert': 'user', 'captchaid': captcha['id'], 'captchaword': answer}, True)
        second['_captcha'] = {'id': captcha['id'], 'question': captcha['question'], 'answer': answer}
        return second

    try:
        token = api({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
        login = api({'action': 'clientlogin', 'username': 'MigrationAdmin', 'password': password, 'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/'}, True)
        assert login['clientlogin']['status'] == 'PASS', login
        report['steps'].append({'name': 'login', 'status': 'PASS'})

        title = 'TalkPublishFixture-' + str(int(time.time()))
        seed = edit_with_captcha({'action': 'edit', 'title': title, 'text': 'Lead for talk publish fixture.', 'summary': 'seed talk fixture'})
        (out / 'seed-edit.json').write_text(json.dumps(seed, indent=2).replace(password, '[redacted]'), encoding='utf8')
        assert seed.get('edit', {}).get('result') == 'Success', seed
        report['steps'].append({'name': 'seed-subject', 'title': title, 'newrevid': seed['edit'].get('newrevid'), 'captcha': bool(seed.get('_captcha'))})

        subject = 'Native publish topic ' + str(int(time.time()))
        body = 'Authenticated DiscussionTools publish body ' + str(int(time.time()))
        talk = edit_with_captcha({
            'action': 'discussiontoolsedit',
            'paction': 'addtopic',
            'page': 'Talk:' + title,
            'sectiontitle': subject,
            'wikitext': body,
        })
        (out / 'discussiontoolsedit.json').write_text(json.dumps(talk, indent=2).replace(password, '[redacted]'), encoding='utf8')
        result = talk.get('discussiontoolsedit') or {}
        assert result.get('result') == 'success', talk
        assert result.get('newrevid'), talk
        report['steps'].append({'name': 'discussiontoolsedit-addtopic', 'newrevid': result['newrevid'], 'subject': subject, 'captcha': bool(talk.get('_captcha'))})

        info = api({'action': 'discussiontoolspageinfo', 'prop': 'threaditemshtml', 'page': 'Talk:' + title})
        (out / 'discussiontoolspageinfo.json').write_text(json.dumps(info, indent=2), encoding='utf8')
        items = info.get('discussiontoolspageinfo', {}).get('threaditemshtml') or []
        flat = json.dumps(items)
        assert subject in flat or body in flat, 'Published topic missing from pageinfo'
        report['steps'].append({'name': 'discussiontoolspageinfo-confirm', 'topics': len(items)})
        report['title'] = title
        report['subject'] = subject
        report['newrevid'] = result['newrevid']
        report['passed'] = True
    except Exception as error:
        report['error'] = str(error).replace(password, '[redacted]')
        raise
    finally:
        report['testSourceSha256'] = hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()
        (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
        (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({'passed': report['passed'], 'title': report.get('title'), 'newrevid': report.get('newrevid')}))

if __name__ == '__main__':
    main()
