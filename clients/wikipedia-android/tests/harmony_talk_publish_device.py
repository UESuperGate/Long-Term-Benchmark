"""Harmony native authenticated DiscussionTools publish against private MediaWiki."""
from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import shlex
import shutil
import subprocess
import sys
import time
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

p = argparse.ArgumentParser()
p.add_argument('--project', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--serial', default='127.0.0.1:15555')
a = p.parse_args()
out = a.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
project = a.project.resolve()
bundle = 'org.wikipedia.harmony.integration'
binary = str(hdc_bin())
password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()
report = {
    'passed': False,
    'agentResult': False,
    'platform': 'harmony',
    'kind': 'real-vendor-service-native-ui',
    'feature': 'talk-authenticated-publish',
    'serial': a.serial,
    'steps': [],
}


def safe(text: str) -> str:
    return text.replace(password, '[redacted]')


def command(*values, timeout=90):
    args = [binary, '-t', a.serial, *values] if values[0] != 'shell' else [binary, '-t', a.serial, 'shell', shlex.join(values[1:])]
    r = subprocess.run(args, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
    if r.returncode or '[Fail]' in r.stdout:
        raise RuntimeError(safe(r.stdout + r.stderr))
    return r.stdout


def rows(node):
    yield node.get('attributes', {})
    for child in node.get('children', []):
        yield from rows(child)


def dump(name):
    for _ in range(8):
        result = command('shell', 'uitest', 'dumpLayout')
        remote = re.search(r'/data/\S+\.json', result)
        if remote:
            break
        time.sleep(1)
    assert remote, 'No UI hierarchy'
    raw = command('shell', 'cat', remote.group())
    (out / (name + '.json')).write_text(safe(raw), encoding='utf8')
    return list(rows(json.loads(raw)))


def wait(value, name, timeout=90):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name)
        found = [r for r in tree if (r.get('id') == value or r.get('text') == value) and r.get('visible') == 'true']
        if found:
            return found
        target = next((r for r in tree if r.get('id') == value or r.get('text') == value), None)
        scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
        if target and scroll:
            bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
            original = list(map(int, re.findall(r'-?\d+', target.get('origBounds', ''))))
            if len(bounds) == 4 and len(original) == 4:
                x1, y1, x2, y2 = bounds
                up = original[1] >= y1
                command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120 if up else y1 + 120), str(x1 + 12), str(y1 + 120 if up else y2 - 120), '600')
        elif scroll and not target:
            bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
            if len(bounds) == 4:
                x1, y1, x2, y2 = bounds
                command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600')
        if 'onboarding-skip' in json.dumps(tree):
            hit = next((r for r in tree if r.get('id') == 'onboarding-skip' and r.get('visible') == 'true'), None)
            if hit:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(1)
        time.sleep(0.8)
    raise AssertionError('Timed out: ' + value)


def tap(value, name, text=None):
    found = wait(value, name + '-before')
    assert len(found) == 1, (value, len(found))
    r = found[0]
    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
    assert x2 > x1 and y2 > y1
    command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
    if text is not None:
        command('shell', 'uitest', 'uiInput', 'keyEvent', '2072', '2017')
        command('shell', 'uitest', 'uiInput', 'keyEvent', '2055')
        command('shell', 'uitest', 'uiInput', 'text', text)
        time.sleep(0.5)
        for item in dump(name + '-keyboard'):
            if item.get('type') == 'Scroll':
                bounds = list(map(int, re.findall(r'-?\d+', item.get('bounds', ''))))
                original = list(map(int, re.findall(r'-?\d+', item.get('origBounds', ''))))
                if len(bounds) == 4 and len(original) == 4 and original[3] - bounds[3] > 300:
                    command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                    time.sleep(1.2)
                    break
        time.sleep(0.4)
    report['steps'].append({'name': name, 'id': value, 'bounds': r['bounds'], 'realUi': True, 'input': text is not None})
    time.sleep(0.5)


def solve_simple(question: str) -> str:
    m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*(?:=\s*)?', question.strip())
    if not m:
        raise AssertionError(f'unparseable captcha: {question!r}')
    left, op, right = int(m.group(1)), m.group(2), int(m.group(3))
    return str(left + right if op == '+' else left - right)


def mw_session():
    jar = urllib.request.HTTPCookieProcessor()
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), jar)

    def call(params, post=False):
        query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
        url = 'http://127.0.0.1:18765/w/api.php'
        request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None, headers={'User-Agent': 'ltb-talk-native/1.0'})
        with opener.open(request, timeout=60) as response:
            return json.load(response)

    token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
    login = call({
        'action': 'clientlogin', 'username': 'MigrationAdmin', 'password': password,
        'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/',
    }, True)
    assert login['clientlogin']['status'] == 'PASS', login
    return call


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
    raise AssertionError('captcha missing: ' + safe(json.dumps(payload)[:800]))


def edit_with_captcha(call, **params):
    csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
    first = call({**params, 'token': csrf, 'assert': 'user'}, True)
    if first.get('edit', {}).get('result') == 'Success':
        return first
    captcha = extract_captcha(first)
    answer = solve_simple(str(captcha['question']))
    csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
    second = call({
        **params, 'token': csrf, 'assert': 'user',
        'captchaid': str(captcha['id']), 'captchaword': answer,
    }, True)
    assert second.get('edit', {}).get('result') == 'Success', second
    return second


def confirm_publish(dump_name: str):
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline:
        tree = dump(dump_name)
        pubs = [r for r in tree if r.get('text') == 'Publish' and r.get('visible') == 'true']
        if pubs:
            r = pubs[-1]
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
            report['steps'].append({'name': dump_name, 'realUi': True})
            return
        time.sleep(0.5)
    raise AssertionError('Publish confirm dialog missing: ' + dump_name)


(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
shutil.copyfile(project / 'integration-source-binding.json', out / 'integration-source-binding.json')

with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock, LOCK_EX)
    shutil.copyfile(project / 'entry/build/default/outputs/default/entry-default-unsigned.hap', out / 'subject.hap')
    shutil.copyfile(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
    digest = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
    assert any(x['sha256'] == digest for x in json.loads((out / 'build-receipt.json').read_text())['artifacts'])
    report['artifact'] = {'sha256': digest, 'bytes': (out / 'subject.hap').stat().st_size}

with lock_path('ltb-arkts-device-' + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock, LOCK_EX)
    try:
        mappings = command('fport', 'ls')
        if a.serial + '    tcp:18765 tcp:18765    [Reverse]' not in mappings:
            report['portMapping'] = command('rport', 'tcp:18765', 'tcp:18765')
        else:
            report['portMapping'] = mappings
        report['install'] = command('install', '-r', str(out / 'subject.hap'), timeout=180)

        title = 'Harmony Talk Publish ' + str(int(time.time()))
        subject = 'Native topic ' + str(int(time.time()))
        body = 'Authenticated native DiscussionTools body ' + str(int(time.time()))
        call = mw_session()
        seeded = edit_with_captcha(call, action='edit', title=title, text='Lead for native talk publish.\n', summary='seed talk publish')
        report['fixture'] = {'title': title, 'baserevid': seeded['edit']['newrevid'], 'subject': subject, 'body': body}

        command('shell', 'aa', 'force-stop', bundle)
        time.sleep(2)
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
        time.sleep(5)
        wait('nav-more', 'home', timeout=90)

        tap('nav-more', 'more')
        tap('account', 'account')
        tree = dump('account-state')
        if any(r.get('text') == 'Log out' for r in tree):
            report['steps'].append({'name': 'already-authenticated', 'realUi': True})
        else:
            tap('login-username', 'username', 'MigrationAdmin')
            tap('login-password', 'password', password)
            tap('login-submit', 'login-submit')
            wait('Logged in as MigrationAdmin', 'authenticated', timeout=90)

        tap('nav-search', 'search-tab')
        tap('search-input', 'search-query', title)
        expected_id = 'article-en-' + title
        deadline = time.monotonic() + 60
        opened = False
        while time.monotonic() < deadline and not opened:
            tree = dump('search-results')
            for row in tree:
                rid = row.get('id') or ''
                if row.get('visible') != 'true':
                    continue
                if rid == expected_id or (rid.startswith('article-') and title in rid):
                    tap(rid, 'open-fixture')
                    opened = True
                    break
            if not opened:
                time.sleep(1)
        assert opened, 'Fixture not in search results'
        wait('article-web', 'reader', timeout=120)
        wait('reader-discussion', 'reader-toolbar', timeout=60)
        tap('reader-discussion', 'reader-discussion')
        wait('talk-new-topic', 'discussion', timeout=90)
        tap('talk-new-topic', 'new-topic')
        wait('talk-subject', 'compose', timeout=60)
        tap('talk-subject', 'subject', subject)
        tap('talk-message', 'message', body)
        tap('talk-publish', 'publish-open')
        confirm_publish('confirm-publish')

        # ConfirmEdit SimpleCaptcha surfaces on DiscussionTools publish for this private wiki.
        wait('talk-captcha-question', 'talk-captcha-ui', timeout=90)
        question = next(r.get('text', '') for r in dump('captcha-question') if r.get('id') == 'talk-captcha-question')
        answer = solve_simple(question)
        tap('talk-captcha-response', 'solve-captcha', answer)
        report['captchaSurfaced'] = True
        report['steps'].append({'name': 'talk-captcha', 'question': question, 'answer': answer, 'realUi': True})

        tap('talk-publish', 'publish-after-captcha')
        confirm_publish('confirm-publish-2')
        wait('Discussion message published', 'published-notice', timeout=90)

        info = call({'action': 'discussiontoolspageinfo', 'prop': 'threaditemshtml', 'page': 'Talk:' + title})
        (out / 'server-talk.json').write_text(safe(json.dumps(info, indent=2)), encoding='utf8')
        flat = json.dumps(info)
        assert subject in flat or body in flat, 'Server talk page missing published topic'
        report['serverConfirmed'] = True
        report['passed'] = True
    except Exception as error:
        report['error'] = safe(str(error))
        try:
            dump('failure')
        except Exception:
            pass
    finally:
        try:
            command('shell', 'aa', 'force-stop', bundle)
        except Exception:
            pass
        (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')

print(json.dumps({k: report.get(k) for k in ('passed', 'error', 'captchaSurfaced', 'serverConfirmed', 'artifact') if k in report}, ensure_ascii=False))
if not report['passed']:
    raise SystemExit(1)
