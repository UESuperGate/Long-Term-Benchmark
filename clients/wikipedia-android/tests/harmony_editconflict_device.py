"""Harmony native edit-conflict UI against private MediaWiki (baserevid stale)."""
from __future__ import annotations

import argparse
import hashlib
import http.cookiejar
import json
import pathlib
import re
import secrets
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
    'feature': 'editconflict-native-dialog',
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
        if 'SCBDesktop' in json.dumps(tree) and not any(r.get('id') == 'nav-more' for r in tree):
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            time.sleep(3)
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
        # Hide IME only when it actually pushed the page; Back alone leaves Account.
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
    m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*', question)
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
        request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None)
        with opener.open(request, timeout=60) as response:
            return json.load(response)

    token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
    login = call({
        'action': 'clientlogin', 'username': 'MigrationAdmin', 'password': password,
        'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/',
    }, True)
    assert login['clientlogin']['status'] == 'PASS', login
    csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
    return call, csrf


def extract_captcha(payload: dict) -> dict:
    block = payload.get('edit') or {}
    if isinstance(block.get('captcha'), dict):
        return block['captcha']
    raise AssertionError('captcha missing: ' + safe(json.dumps(payload)[:500]))


def edit_with_captcha(call, csrf, **params):
    first = call({**params, 'token': csrf, 'assert': 'user'}, True)
    if first.get('edit', {}).get('result') == 'Success':
        return first
    captcha = extract_captcha(first)
    answer = solve_simple(str(captcha['question']))
    second = call({
        **params, 'token': csrf, 'assert': 'user',
        'captchaid': str(captcha['id']), 'captchaword': answer,
    }, True)
    assert second.get('edit', {}).get('result') == 'Success', second
    return second


def seed_fixture(title: str):
    call, csrf = mw_session()
    text = '== Lead ==\nHarmony editconflict native fixture.\n'
    edited = edit_with_captcha(call, csrf, action='edit', title=title, text=text,
                               summary='seed harmony editconflict', createonly='1')
    return {
        'title': title,
        'baserevid': edited['edit']['newrevid'],
        'seed': text,
        'call': call,
        'csrf': csrf,
    }


def winning_edit(fixture):
    winner = edit_with_captcha(
        fixture['call'], fixture['csrf'],
        action='edit', title=fixture['title'],
        text=fixture['seed'] + '<!--winner-harmony-->\n',
        summary='winning concurrent edit',
        baserevid=str(fixture['baserevid']),
    )
    fixture['winner_revid'] = winner['edit']['newrevid']
    (out / 'winning-edit.json').write_text(safe(json.dumps(winner, indent=2)), encoding='utf8')
    return fixture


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

        title = 'Harmony edit conflict ' + str(int(time.time()))
        fixture = seed_fixture(title)
        report['fixture'] = {'title': title, 'baserevid': fixture['baserevid']}
        report['steps'].append({'name': 'seed', 'title': title, 'baserevid': fixture['baserevid']})

        command('shell', 'aa', 'force-stop', bundle)
        time.sleep(2)
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
        time.sleep(5)
        wait('nav-more', 'home', timeout=90)

        # Login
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

        # Open fixture via search
        tap('nav-search', 'search-tab')
        tap('search-input', 'search-query', title)
        # Result id patterns vary; wait for title text.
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
                if row.get('text') == title and rid.startswith('article-'):
                    tap(rid, 'open-fixture')
                    opened = True
                    break
            if not opened:
                if any(r.get('id') == 'search-submit' for r in tree):
                    try:
                        tap('search-submit', 'search-submit-retry')
                    except Exception:
                        pass
                time.sleep(1)
        assert opened, 'Fixture not in search results'
        wait('article-web', 'reader', timeout=120)
        tap('reader-more', 'reader-more')
        tap('reader-edit-section', 'edit-section-menu')
        wait('edit-section-0', 'edit-sections', timeout=60)
        tap('edit-section-0', 'edit-lead')
        wait('edit-source', 'editor', timeout=60)
        tap('edit-source', 'append-loser', ' <!--loser-harmony-->')
        tap('edit-summary', 'summary', 'native conflict attempt')

        fixture = winning_edit(fixture)
        report['steps'].append({'name': 'winning-edit', 'newrevid': fixture['winner_revid'], 'baserevid': fixture['baserevid']})

        tap('edit-publish', 'publish-open')
        # Confirm dialog secondary Publish
        deadline = time.monotonic() + 20
        while time.monotonic() < deadline:
            tree = dump('publish-dialog')
            pubs = [r for r in tree if r.get('text') == 'Publish' and r.get('visible') == 'true']
            if pubs:
                r = pubs[-1]
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                report['steps'].append({'name': 'confirm-publish', 'realUi': True})
                break
            time.sleep(0.5)

        # Captcha may appear before conflict.
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            tree = dump('after-publish')
            if any(r.get('id') == 'edit-captcha-question' and r.get('visible') == 'true' for r in tree):
                question = next(r.get('text', '') for r in tree if r.get('id') == 'edit-captcha-question')
                q = re.fullmatch(r'(\d+)\s*([+\u2212\-])\s*(\d+)\s*=', question.strip())
                assert q, question
                answer = str(int(q.group(1)) + (1 if q.group(2) == '+' else -1) * int(q.group(3)))
                tap('edit-captcha-response', 'solve-captcha', answer)
                tap('edit-publish', 'publish-after-captcha')
                # confirm dialog again
                time.sleep(1)
                tree = dump('publish-dialog-2')
                pubs = [r for r in tree if r.get('text') == 'Publish' and r.get('visible') == 'true']
                if pubs:
                    r = pubs[-1]
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
                    command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                report['steps'].append({'name': 'captcha-solved', 'answer': answer, 'realUi': True})
                break
            if any(r.get('id') == 'edit-conflict-title' and r.get('visible') == 'true' for r in tree):
                break
            time.sleep(1)

        wait('edit-conflict-title', 'editconflict-dialog', timeout=90)
        report['steps'].append({'name': 'editconflict-dialog', 'id': 'edit-conflict-title', 'realUi': True})
        report['editconflictSurfaced'] = True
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

print(json.dumps({'passed': report['passed'], 'error': report.get('error'), 'evidence': str(out)}, indent=2))
raise SystemExit(0 if report['passed'] else 1)
