"""WIKI-01 Harmony dual: csrf.token.fetch-for-edit on private MW 18765.

CSRF-scoped: host meta=tokens shape + UI section-edit publish via MediaWiki.submitEdit
(csrfToken). Captcha challenge OR Changes published proves token accepted (≠ badtoken).
Reuses logout-isolation private-MW HAP (cfd1e2d5…). Does NOT invent from logout dual.
Out of scope: badtoken-retry, consumers-matrix, fetch-for-logout.
"""
from __future__ import annotations

import argparse
import hashlib
import http.cookiejar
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

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}

API = 'http://127.0.0.1:18765/w/api.php'


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', type=pathlib.Path, required=True)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.integration.logout')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    bundle = args.bundle
    binary = str(hdc_bin())
    username = (ROOT / '_sources/integration-services/private/mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    admin_password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text(encoding='utf8').strip()
    redactions = [password, admin_password]

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'csrf-fetch-for-edit-dual-v1',
        'behaviorId': 'csrf.token.fetch-for-edit',
        'scenarioId': 'edit-token',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'hostCsrfTokenAssert': False,
            'uiLogin': False,
            'uiEditPublishUsesCsrf': False,
            'csrfAcceptedCaptchaOrSuccess': False,
        },
        'csrfAssertions': {},
        'passed': False,
        'verdict': 'FAIL',
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'testAccount': username,
        'computerUse': False,
        'counterpartOf': 'android-csrf-fetch-for-edit-dual-v1',
        'badtokenRetryClaimed': False,
        'consumersMatrixClaimed': False,
        'fetchForLogoutNotReused': True,
        'clientEditPath': 'MediaWiki.submitEdit → csrfToken / token(lang,csrf) → action=edit',
        'hostContractRef': 'audits/wikipedia_full_migration_20261210/csrf-host-contract-v1/report.json',
    }

    def safe(text: str) -> str:
        for secret in redactions:
            text = text.replace(secret, '[redacted]')
        return text

    def command(*values, timeout=90):
        argv = [binary, '-t', args.serial, *values] if values[0] != 'shell' else [binary, '-t', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(safe(result.stdout + result.stderr))
        return result.stdout

    def rows(node):
        yield node.get('attributes', {})
        for child in node.get('children', []):
            yield from rows(child)

    def dump(name):
        remote = None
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

    def dismiss_system(tree=None):
        tree = tree if tree is not None else dump('system-overlay')
        for text in ('同意', 'Allow', '允许', 'OK', '确定'):
            hit = next((r for r in tree if r.get('text') == text and r.get('visible') == 'true'), None)
            if hit:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(0.8)
                return True
        return False

    def wait(control, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            if dismiss_system(tree):
                continue
            found = [r for r in tree if (r.get('id') == control or r.get('text') == control) and r.get('visible') == 'true']
            if found:
                bounds = list(map(int, re.findall(r'-?\d+', found[0].get('bounds', ''))))
                if len(bounds) == 4 and bounds[2] > bounds[0] and bounds[3] > bounds[1]:
                    return found
            target = next((r for r in tree if r.get('id') == control or r.get('text') == control), None)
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
            if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in tree):
                hit = next(r for r in tree if r.get('id') == 'onboarding-skip' and r.get('visible') == 'true')
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(0.5)
                continue
            time.sleep(0.8)
        raise AssertionError('Timed out: ' + control)

    def tap(control, name, text=None):
        found = wait(control, name + '-before')
        assert len(found) >= 1, (control, len(found))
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
        report['steps'].append({'name': name, 'id': control, 'bounds': r['bounds'], 'realUi': True, 'input': text is not None})
        time.sleep(0.5)

    def tap_text(text, name):
        tap(text, name)

    def start_app():
        command('shell', 'aa', 'force-stop', bundle)
        time.sleep(1)
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
        wait('home-search', 'home', timeout=90)

    def solve_simple(question: str) -> str:
        cleaned = question.strip().rstrip('=').strip()
        m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*', cleaned)
        if not m:
            raise AssertionError(f'unparseable captcha: {question!r}')
        left, op, right = int(m.group(1)), m.group(2), int(m.group(3))
        return str(left + right if op == '+' else left - right)

    def mw_session(user, pw):
        opener = urllib.request.build_opener(
            urllib.request.ProxyHandler({}),
            urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()),
        )

        def call(params, post=False):
            query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
            request = urllib.request.Request(
                API if post else API + '?' + query,
                data=query.encode() if post else None,
                headers={'User-Agent': 'ltb-csrf-fetch-edit-harmony/1.0'},
            )
            with opener.open(request, timeout=60) as response:
                return json.load(response)

        token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
        login = call({
            'action': 'clientlogin',
            'username': user,
            'password': pw,
            'logintoken': token,
            'loginreturnurl': 'http://127.0.0.1:18765/w/',
        }, True)
        assert login['clientlogin']['status'] == 'PASS', login
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']

        def authed(params, post=False):
            if post and 'token' not in params:
                params = {**params, 'token': csrf}
            return call(params, post)

        return call, csrf, authed

    def extract_captcha(payload: dict) -> dict:
        block = payload.get('edit') or {}
        if isinstance(block.get('captcha'), dict):
            return block['captcha']
        raise AssertionError('captcha missing: ' + safe(json.dumps(payload)[:500]))

    def edit_with_captcha(authed, **params):
        first = authed({**params, 'assert': 'user'}, True)
        if first.get('edit', {}).get('result') == 'Success':
            return first
        captcha = extract_captcha(first)
        answer = solve_simple(str(captcha['question']))
        second = authed({
            **params, 'assert': 'user',
            'captchaid': str(captcha['id']), 'captchaword': answer,
        }, True)
        assert second.get('edit', {}).get('result') == 'Success', second
        return second

    def host_csrf_assert():
        anon = urllib.request.urlopen(
            urllib.request.Request(
                API + '?' + urllib.parse.urlencode({
                    'action': 'query', 'meta': 'tokens', 'type': 'csrf',
                    'format': 'json', 'formatversion': '2',
                }),
                headers={'User-Agent': 'ltb-csrf-fetch-edit-harmony/1.0'},
            ),
            timeout=30,
        )
        anon_token = json.load(anon)['query']['tokens']['csrftoken']
        call, csrf, _ = mw_session(username, password)
        assert csrf and csrf != '+\\', csrf
        assert csrf.endswith('+\\'), csrf
        assert re.fullmatch(r'[0-9a-f]{40}\+\\', csrf), 'unexpected csrf shape'
        bad = call({
            'action': 'edit',
            'title': 'User:' + username + '/CsrfFetchForEdit',
            'text': 'should-fail-badtoken',
            'summary': 'csrf fetch-for-edit badtoken',
            'token': 'definitely-invalid-csrf-token',
            'assert': 'user',
        }, True)
        assert bad.get('error', {}).get('code') == 'badtoken', bad
        good = call({
            'action': 'edit',
            'title': 'User:' + username + '/CsrfFetchForEdit',
            'text': 'csrf fetch-for-edit host edit',
            'summary': 'csrf fetch-for-edit goodtoken',
            'token': csrf,
            'assert': 'user',
        }, True)
        captcha_gate = (
            good.get('edit', {}).get('result') == 'Failure'
            and isinstance(good.get('edit', {}).get('captcha'), dict)
        ) or (
            good.get('error', {}).get('code') not in (None, 'badtoken')
            and 'captcha' in json.dumps(good).lower()
        )
        if not captcha_gate and good.get('edit', {}).get('result') == 'Success':
            captcha_gate = True
        report['csrfAssertions'] = {
            'anonCsrftoken': anon_token,
            'authenticatedCsrftokenShape': {
                'length': len(csrf),
                'endsWithPlusBackslash': csrf.endswith('+\\'),
                'hexPrefix40': bool(re.fullmatch(r'[0-9a-f]{40}\+\\', csrf)),
                'sampleRedacted': '<40hex>+\\',
                'field': 'csrftoken',
            },
            'badtokenEditCode': bad.get('error', {}).get('code'),
            'goodTokenEditCaptchaGate': bool(captcha_gate),
            'goodTokenEditResult': good.get('edit', {}).get('result') or good.get('error', {}).get('code'),
            'note': 'Host csrftoken shape + good-token edit gate; UI path uses MediaWiki.submitEdit/csrfToken.',
        }
        (out / 'host-csrf-assert.json').write_text(json.dumps(report['csrfAssertions'], indent=2), encoding='utf8')
        report['behaviors']['hostCsrfTokenAssert'] = True
        report['steps'].append({'name': 'host-csrf-assert', 'realUi': False, 'csrftokenAsserted': True})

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

    def open_search_fixture(title: str):
        tap('nav-search', 'search-tab')
        tap('search-input', 'search-query', title)
        expected_id = 'article-en-' + title
        opened = False
        deadline = time.monotonic() + 60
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
        assert opened, 'Fixture not in search results: ' + title
        wait('article-web', 'reader', timeout=120)

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    shutil.copyfile(project / 'integration-source-binding.json', out / 'integration-source-binding.json')

    with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
        flock(lock, LOCK_EX)
        shutil.copyfile(project / 'entry/build/default/outputs/default/entry-default-unsigned.hap', out / 'subject.hap')
        shutil.copyfile(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
        digest = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
        assert any(x['sha256'] == digest for x in json.loads((out / 'build-receipt.json').read_text(encoding='utf8'))['artifacts'])
        prod = hashlib.sha256(
            (ROOT / 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap').read_bytes()
        ).hexdigest()
        report['artifact'] = {
            'sha256': digest,
            'bytes': (out / 'subject.hap').stat().st_size,
            'kind': 'first_version-private-mw-integration',
            'productionBaselineSha256': prod,
            'productionBaselineSha256Prefix': prod[:12],
            'productionRebuildReason': 'reuse logout-isolation private-MW integration HAP for csrf.fetch-for-edit',
        }

    stamp = str(int(time.time()))
    title = 'CsrfFetchEdit Harmony ' + stamp
    marker = '<!--csrf-fetch-edit-harmony-' + stamp + '-->'
    _, _, admin = mw_session('MigrationAdmin', admin_password)
    seed = edit_with_captcha(
        admin,
        action='edit',
        title=title,
        text='== Lead ==\nCSRF fetch-for-edit Harmony fixture.\n',
        summary='seed csrf fetch-for-edit harmony',
    )
    report['fixture'] = {'title': title, 'baserevid': seed['edit']['newrevid'], 'marker': marker}
    (out / 'fixture.json').write_text(json.dumps(report['fixture'], indent=2), encoding='utf8')

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            host_csrf_assert()

            mappings = command('fport', 'ls')
            if args.serial + '    tcp:18765 tcp:18765    [Reverse]' not in mappings:
                report['portMapping'] = command('rport', 'tcp:18765', 'tcp:18765')
            else:
                report['portMapping'] = mappings
            try:
                command('uninstall', bundle)
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            try:
                command('uninstall', 'org.wikipedia.harmony.baseline')
            except Exception:
                pass
            report['install'] = command('install', '-r', str(out / 'subject.hap'), timeout=180)
            start_app()

            tap('nav-more', 'more-login')
            tap('account', 'account-login')
            tree = dump('account-state')
            if any(r.get('text') == 'Log out' for r in tree):
                tap_text('Log out', 'logout-existing')
                wait('login-submit', 'after-pre-logout', timeout=60)
            tap('login-username', 'username', username)
            tap('login-password', 'password', password)
            tap('login-submit', 'login-submit')
            wait('Logged in as ' + username, 'authenticated', timeout=90)
            report['behaviors']['uiLogin'] = True
            report['csrfAssertions']['uiAuthenticatedChrome'] = 'Logged in as ' + username

            # Prefer English for private MW (avoid zh-hans article id / wrong wiki)
            tap('nav-more', 'more-settings')
            tap('settings', 'open-settings')
            for _ in range(20):
                tree = dump('trim-languages')
                extra = next((
                    r for r in tree
                    if (r.get('id') or '').startswith('language-remove-')
                    and r.get('id') != 'language-remove-en'
                    and r.get('visible') == 'true'
                ), None)
                if extra is None:
                    break
                tap(extra['id'], 'remove-extra-language')
            if any(r.get('id') == 'save-settings' and r.get('visible') == 'true' for r in dump('find-save')):
                tap('save-settings', 'save-settings')
                try:
                    wait('Settings saved', 'settings-saved', timeout=30)
                except Exception:
                    pass

            open_search_fixture(title)
            tree = dump('reader-chrome')
            if any(r.get('id') == 'reader-edit-section' and r.get('visible') == 'true' for r in tree):
                tap('reader-edit-section', 'edit-section-menu')
            else:
                tap('reader-more', 'reader-more')
                tap('reader-edit-section', 'edit-section-menu')
            wait('edit-section-0', 'edit-sections', timeout=60)
            tap('edit-section-0', 'edit-lead')
            wait('edit-source', 'editor', timeout=60)
            tap('edit-source', 'append-body', ' ' + marker)
            tap('edit-summary', 'summary', 'csrf fetch-for-edit dual')
            tap('edit-publish', 'publish-open')
            confirm_publish('confirm-publish')
            report['behaviors']['uiEditPublishUsesCsrf'] = True
            report['steps'].append({
                'name': 'ui-edit-publish-csrf',
                'realUi': True,
                'clientPath': 'MediaWiki.submitEdit/csrfToken',
            })

            captcha_hit = False
            published = False
            captcha_solved = False
            deadline = time.monotonic() + 120

            def captcha_chrome(tree):
                return any(
                    r.get('id') in ('edit-captcha-question', 'edit-captcha-prompt', 'edit-captcha-response')
                    and r.get('visible') == 'true'
                    for r in tree
                )

            def scroll_edit_form():
                tree = dump('scroll-edit-form')
                scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
                if scroll:
                    bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
                    if len(bounds) == 4:
                        x1, y1, x2, y2 = bounds
                        command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 80), str(x1 + 12), str(y1 + 120), '600')
                        time.sleep(0.6)
                        return True
                return False

            while time.monotonic() < deadline:
                tree = dump('after-publish')
                if any(r.get('text') == 'Changes published' and r.get('visible') == 'true' for r in tree):
                    published = True
                    break
                if captcha_chrome(tree):
                    captcha_hit = True
                    # Captcha chrome alone proves CSRF token accepted (≠ badtoken).
                    report['behaviors']['csrfAcceptedCaptchaOrSuccess'] = True
                    report['csrfAssertions']['uiEditCsrfConsumed'] = True
                    report['csrfAssertions']['observable'] = 'edit-captcha chrome (token accepted before captcha)'
                    report['captchaSurfaced'] = True
                    if captcha_solved:
                        time.sleep(1.5)
                        continue
                    # Scroll until question+response are on-screen
                    question_row = next((r for r in tree if r.get('id') == 'edit-captcha-question' and r.get('visible') == 'true'), None)
                    if question_row is None:
                        scroll_edit_form()
                        continue
                    question = question_row.get('text', '')
                    answer = solve_simple(question)
                    report['steps'].append({
                        'name': 'csrf-edit-captcha-ui',
                        'id': 'edit-captcha-question',
                        'question': question,
                        'answer': answer,
                        'realUi': True,
                    })
                    try:
                        tap('edit-captcha-response', 'solve-captcha', answer)
                        captcha_solved = True
                        tap('edit-publish', 'publish-after-captcha')
                        try:
                            confirm_publish('confirm-publish-2')
                        except Exception as confirm_err:
                            report['confirmPublish2Warning'] = safe(str(confirm_err))
                    except Exception as solve_err:
                        report['captchaSolveWarning'] = safe(str(solve_err))
                        captcha_solved = True
                    continue
                time.sleep(1)

            report['captchaSurfaced'] = captcha_hit
            if published or captcha_hit:
                report['behaviors']['csrfAcceptedCaptchaOrSuccess'] = True
                report['csrfAssertions']['uiEditCsrfConsumed'] = True
                if published:
                    report['csrfAssertions']['observable'] = 'Changes published'
                elif not report['csrfAssertions'].get('observable'):
                    report['csrfAssertions']['observable'] = 'edit-captcha-question (token accepted before captcha)'
            if published:
                report['steps'].append({'name': 'published', 'realUi': True})

            # Optional server readback when publish completed
            if published:
                try:
                    admin_call, _, _ = mw_session('MigrationAdmin', admin_password)
                    page = admin_call({
                        'action': 'query', 'titles': title,
                        'prop': 'revisions', 'rvprop': 'content', 'rvslots': 'main',
                    })
                    content = page['query']['pages'][0]['revisions'][0]['slots']['main']['content']
                    (out / 'server-wikitext.json').write_text(json.dumps({
                        'title': title,
                        'containsMarker': marker in content,
                        'wikitext': content,
                    }, indent=2), encoding='utf8')
                    report['serverWikitextContainsMarker'] = marker in content
                except Exception as readback_error:
                    report['serverReadbackWarning'] = safe(str(readback_error))

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'hostCsrfTokenAssert', 'uiLogin', 'uiEditPublishUsesCsrf', 'csrfAcceptedCaptchaOrSuccess'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            else:
                report['passed'] = False
                report['verdict'] = 'PARTIAL' if report['behaviors'].get('hostCsrfTokenAssert') else 'FAIL'
        except Exception as error:
            report['error'] = safe(str(error))
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
            except Exception:
                pass
        finally:
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            try:
                command('uninstall', bundle)
                report['cleanupUninstalled'] = True
            except Exception as cleanup_error:
                report['cleanupUninstallWarning'] = safe(str(cleanup_error))
            try:
                (out / 'subject.hap').unlink(missing_ok=True)
                report['subjectHapDeleted'] = True
            except Exception:
                pass

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report.get('artifact', {}).get('sha256', '')[:12],
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'agentResult': False,
    }, indent=2))
    if not report.get('passed'):
        raise SystemExit(1)


if __name__ == '__main__':
    main()
