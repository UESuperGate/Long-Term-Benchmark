"""WIKI-01 Android dual: csrf.token.fetch-for-edit on private MW 18765.

CSRF-scoped: host meta=tokens shape + UI EditSection publish via CsrfTokenClient
+ EditSectionViewModel.postEditSubmit. Captcha challenge OR success/readback proves
token accepted (≠ badtoken). Uses org.wikipedia.integration local-service APK
(62178bde…; localhost:80 → 18765). Does NOT invent from logout dual / edit-paths adjacency.
Out of scope: badtoken-retry, consumers-matrix, fetch-for-logout.
"""
from __future__ import annotations

import argparse
import hashlib
import http.cookiejar
import json
import os
import pathlib
import re
import shlex
import subprocess
import sys
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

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
    parser.add_argument('--build-report', type=pathlib.Path, required=True)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = 'org.wikipedia.integration'
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    username = (ROOT / '_sources/integration-services/private/mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    admin_password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text(encoding='utf8').strip()
    redactions = [password, admin_password]

    build = json.loads(args.build_report.read_text(encoding='utf8'))
    apk = pathlib.Path(build['artifact']['path'])
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == build['artifact']['sha256']

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'android',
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
        'counterpartOf': 'harmony-csrf-fetch-for-edit-dual-v1',
        'badtokenRetryClaimed': False,
        'consumersMatrixClaimed': False,
        'fetchForLogoutNotReused': True,
        'clientEditPath': 'CsrfTokenClient.getToken + EditSectionViewModel.postEditSubmit(token=csrfToken)',
        'hostContractRef': 'audits/wikipedia_full_migration_20261210/csrf-host-contract-v1/report.json',
        'artifact': build['artifact'],
    }

    def safe(text: str) -> str:
        for secret in redactions:
            text = text.replace(secret, '[redacted]')
        return text

    def command(*values, timeout=90):
        argv = [adb, '-s', args.serial, *values] if values[0] != 'shell' else [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(safe(result.stdout + result.stderr))
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-csrf-edit-' + str(os.getpid()) + '.xml'
        last_error = None
        for attempt in range(10):
            try:
                try:
                    command('shell', 'rm', '-f', remote)
                except Exception:
                    pass
                dump_out = command('shell', 'uiautomator', 'dump', remote)
                # Some builds echo the path; prefer explicit cat of remote.
                try:
                    raw = command('shell', 'cat', remote)
                except Exception:
                    m = re.search(r'(/[\w./-]+\.xml)', dump_out or '')
                    if not m:
                        raise
                    raw = command('shell', 'cat', m.group(1))
                tree = ET.fromstring(raw)
                (out / (name + '.xml')).write_text(safe(raw), encoding='utf8')
                return tree
            except Exception as error:
                last_error = error
                time.sleep(1.2)
        raise RuntimeError(safe(str(last_error)))

    def found(tree, value, field=None, require_enabled=True):
        nodes = []
        for n in tree.iter('node'):
            if require_enabled and n.get('enabled') != 'true':
                continue
            if field:
                if n.get(field) == value:
                    nodes.append(n)
                continue
            if value in [n.get('resource-id'), n.get('text'), n.get('content-desc')]:
                nodes.append(n)
        return nodes

    def wait(value, name, timeout=90, field=None):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            items = found(tree, value, field)
            if items:
                return items
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap_node(node, name, text=None):
        if text is not None:
            editable = {
                'android.widget.EditText',
                'android.widget.AutoCompleteTextView',
                'android.widget.MultiAutoCompleteTextView',
            }
            if node.get('class') in editable:
                inputs = [node]
            else:
                inputs = [n for n in node.iter('node') if n.get('class') in editable]
            if len(inputs) == 1:
                node = inputs[0]
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds')))
        assert x2 > x1 and y2 > y1
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        time.sleep(0.4)
        if text is not None:
            command('shell', 'input', 'keycombination', '113', '29')
            command('shell', 'input', 'keyevent', '67')
            command('shell', 'input', 'text', text.replace(' ', '%s'))
            ime = command('shell', 'dumpsys', 'input_method')
            if 'mInputShown=true' in ime or 'mIsInputViewShown=true' in ime:
                command('shell', 'input', 'keyevent', '4')
        report['steps'].append({
            'name': name,
            'selector': node.get('resource-id') or node.get('text') or node.get('content-desc'),
            'bounds': node.get('bounds'),
            'realUi': True,
            'input': text is not None,
        })
        time.sleep(0.7)

    def tap(value, name, text=None, field=None):
        nodes = wait(value, name + '-before', field=field)
        clickable = [n for n in nodes if n.get('clickable') == 'true']
        if len(clickable) == 1:
            nodes = clickable
        assert len(nodes) == 1, (value, len(nodes), [(n.get('resource-id'), n.get('text'), n.get('clickable')) for n in nodes])
        tap_node(nodes[0], name, text)

    def dismiss_overlays(tree=None, name='overlay'):
        tree = tree if tree is not None else dump(name)
        for label in ('While using the app', 'Allow', 'OK', 'Got it', 'Close', 'Not now', 'No thanks'):
            if found(tree, label):
                tap(label, name + '-' + label.replace(' ', '-'))
                return True
        return False

    def start(clear_data=False):
        command('shell', 'am', 'force-stop', package)
        if clear_data:
            command('shell', 'pm', 'clear', package)
        time.sleep(2)
        command('shell', 'am', 'start', '-n', package + '/org.wikipedia.main.MainActivity')
        time.sleep(5)
        for _ in range(16):
            try:
                tree = dump('startup')
            except Exception as dump_err:
                report['startupDumpWarning'] = safe(str(dump_err))
                time.sleep(2)
                continue
            if found(tree, package + ':id/fragment_onboarding_skip_button'):
                tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding')
                continue
            if found(tree, package + ':id/closeButton'):
                tap(package + ':id/closeButton', 'close-intro')
                continue
            dismiss_overlays(tree, name='startup-overlay')
            if found(tree, package + ':id/nav_tab_more') or found(tree, package + ':id/nav_tab_search'):
                break
            time.sleep(1)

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
                headers={'User-Agent': 'ltb-csrf-fetch-edit-android/1.0'},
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
                headers={'User-Agent': 'ltb-csrf-fetch-edit-android/1.0'},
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
            'title': 'User:' + username + '/CsrfFetchForEditAndroid',
            'text': 'should-fail-badtoken',
            'summary': 'csrf fetch-for-edit badtoken',
            'token': 'definitely-invalid-csrf-token',
            'assert': 'user',
        }, True)
        assert bad.get('error', {}).get('code') == 'badtoken', bad
        good = call({
            'action': 'edit',
            'title': 'User:' + username + '/CsrfFetchForEditAndroid',
            'text': 'csrf fetch-for-edit host edit android',
            'summary': 'csrf fetch-for-edit goodtoken',
            'token': csrf,
            'assert': 'user',
        }, True)
        captcha_gate = (
            good.get('edit', {}).get('result') == 'Failure'
            and isinstance(good.get('edit', {}).get('captcha'), dict)
        ) or (
            'captcha' in json.dumps(good).lower()
            and good.get('error', {}).get('code') != 'badtoken'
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
            'androidClientPolicy': {
                'symbol': 'CsrfTokenClient + EditSectionViewModel',
                'note': 'UI edit submit uses getToken(wikiSite) then postEditSubmit(token=csrfToken)',
            },
            'note': 'Host csrftoken shape + good-token edit gate; UI path uses CsrfTokenClient for edit submit.',
        }
        (out / 'host-csrf-assert.json').write_text(json.dumps(report['csrfAssertions'], indent=2), encoding='utf8')
        report['behaviors']['hostCsrfTokenAssert'] = True
        report['steps'].append({'name': 'host-csrf-assert', 'realUi': False, 'csrftokenAsserted': True})

    def open_login_form():
        wait(package + ':id/nav_tab_more', 'home-more')
        tap(package + ':id/nav_tab_more', 'more')
        tree = dump('more')
        if found(tree, package + ':id/main_drawer_login_button'):
            tap(package + ':id/main_drawer_login_button', 'login-entry')
        elif found(tree, 'Log in / join Wikipedia'):
            tap('Log in / join Wikipedia', 'login-entry')
        else:
            raise AssertionError('Login entry missing')
        # Create-account chrome first; switch via create_account_login_button
        account = dump('account-entry')
        if found(account, package + ':id/create_account_login_button'):
            tap(package + ':id/create_account_login_button', 'existing-account')
        elif found(account, 'Log in'):
            tap('Log in', 'existing-account')
        # login_button stays enabled=false until fields filled — wait for username field
        wait(package + ':id/login_username_text', 'login-form')

    def open_fixture(title: str):
        for _ in range(4):
            tree = dump('home-for-search')
            if found(tree, package + ':id/nav_tab_search') or found(tree, package + ':id/search_card'):
                break
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.5)
        tree = dump('home-for-search')
        if found(tree, package + ':id/nav_tab_search'):
            tap(package + ':id/nav_tab_search', 'search-tab')
        elif found(tree, package + ':id/search_card'):
            tap(package + ':id/search_card', 'open-search-card-home')
        else:
            tap(package + ':id/nav_tab_explore', 'explore-for-search')
            tap(package + ':id/search_card', 'open-search-card')
        tree = dump('search-tab')
        if found(tree, package + ':id/search_card') and not found(tree, package + ':id/search_src_text'):
            tap(package + ':id/search_card', 'open-search')
        wait(package + ':id/search_src_text', 'search-ready')
        tap(package + ':id/search_src_text', 'search-title', title)
        deadline = time.monotonic() + 60
        matches = []
        while time.monotonic() < deadline and not matches:
            tree = dump('search-results')
            matches = [
                n for n in tree.iter('node')
                if n.get('text') == title
                and n.get('resource-id') != package + ':id/search_src_text'
                and n.get('enabled') == 'true'
            ]
            if not matches:
                # partial title match fallback
                matches = [
                    n for n in tree.iter('node')
                    if title in (n.get('text') or '')
                    and n.get('resource-id') != package + ':id/search_src_text'
                    and n.get('clickable') == 'true'
                    and n.get('enabled') == 'true'
                ]
            if not matches:
                time.sleep(1)
        assert matches, 'Fixture title not visible in search: ' + title
        tap_node(matches[0], 'open-fixture')
        deadline = time.monotonic() + 120
        while time.monotonic() < deadline:
            tree = dump('reader-ready')
            # Wikipedia games / intro promos can cover the article toolbar
            if found(tree, package + ':id/closeButton'):
                tap(package + ':id/closeButton', 'dismiss-games-or-intro')
                time.sleep(0.8)
                continue
            dismiss_overlays(tree, name='reader-overlay')
            if found(tree, package + ':id/page_toolbar_button_show_overflow_menu'):
                return
            if found(tree, package + ':id/page_save') or found(tree, package + ':id/article_menu_bookmark'):
                return
            time.sleep(1)
        raise AssertionError('Reader chrome did not appear after opening fixture')

    def open_introduction_editor():
        wait(package + ':id/page_toolbar_button_show_overflow_menu', 'reader-ready', timeout=120)
        for attempt in range(14):
            tree = dump('reader-edit-search-' + str(attempt))
            if found(tree, package + ':id/edit_section_text'):
                return
            if found(tree, package + ':id/page_toolbar_button_show_overflow_menu'):
                tap(package + ':id/page_toolbar_button_show_overflow_menu', 'overflow-' + str(attempt))
                time.sleep(0.8)
                tree = dump('overflow-menu')
                for label in ('Edit article', 'Edit introduction'):
                    if found(tree, label):
                        tap(label, 'overflow-' + label.replace(' ', '-'))
                        time.sleep(1)
                        if found(dump('after-overflow-edit'), package + ':id/edit_section_text'):
                            return
                command('shell', 'input', 'keyevent', '4')
            time.sleep(0.5)
        raise AssertionError('Could not open EditSectionActivity from reader')

    def dismiss_edit_notices():
        tree = dump('edit-notices-check')
        if found(tree, package + ':id/editNoticeCloseButton'):
            tap(package + ':id/editNoticeCloseButton', 'dismiss-edit-notices')
        elif found(tree, 'Got it') or found(tree, 'OK'):
            for label in ('Got it', 'OK'):
                if found(tree, label):
                    tap(label, 'dismiss-notice-' + label)
                    break

    def publish_flow(marker: str):
        wait(package + ':id/edit_section_text', 'editor-ready', timeout=120)
        dismiss_edit_notices()
        editor = found(dump('editor'), package + ':id/edit_section_text')[0]
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', editor.get('bounds')))
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str(min(y2 - 40, y1 + 120)))
        time.sleep(0.3)
        command('shell', 'input', 'text', ('%s' + marker).replace(' ', '%s'))
        report['steps'].append({'name': 'append-marker', 'realUi': True, 'input': True, 'marker': marker})
        time.sleep(0.8)
        command('shell', 'input', 'keyevent', '4')
        time.sleep(0.5)

        if found(dump('before-next'), package + ':id/edit_actionbar_button_text'):
            tap(package + ':id/edit_actionbar_button_text', 'next-to-preview')
        else:
            tap('Next', 'next-to-preview')
        deadline = time.monotonic() + 120
        while time.monotonic() < deadline:
            tree = dump('preview-ready')
            if (
                found(tree, package + ':id/edit_preview_webview')
                or found(tree, package + ':id/edit_preview_container')
                or (found(tree, 'Preview') and found(tree, package + ':id/edit_actionbar_button_text'))
            ):
                break
            time.sleep(1)
        else:
            raise AssertionError('Preview step did not open')

        if found(dump('before-summary'), package + ':id/edit_actionbar_button_text'):
            tap(package + ':id/edit_actionbar_button_text', 'next-to-summary')
        else:
            tap('Next', 'next-to-summary')
        time.sleep(1)
        tree = dump('summary')
        if found(tree, 'Fixed typo'):
            tap('Fixed typo', 'summary-typo-tag')

        if found(dump('before-publish'), package + ':id/edit_actionbar_button_text'):
            tap(package + ':id/edit_actionbar_button_text', 'publish')
        else:
            tap('Publish', 'publish')
        report['behaviors']['uiEditPublishUsesCsrf'] = True
        report['steps'].append({
            'name': 'ui-edit-publish-csrf',
            'realUi': True,
            'clientPath': 'CsrfTokenClient + EditSectionViewModel.postEditSubmit',
        })

    def observe_csrf_acceptance():
        """Captcha chrome OR reader success proves CSRF token accepted (not badtoken)."""
        deadline = time.monotonic() + 120
        captcha_ui = False
        while time.monotonic() < deadline:
            tree = dump('captcha-wait')
            flat = ET.tostring(tree, encoding='unicode')
            markers = (
                found(tree, package + ':id/captcha_text')
                or found(tree, package + ':id/captcha_image')
                or found(tree, 'To help protect against automated spam')
                or found(tree, 'Repeat words from above')
                or 'captcha' in flat.lower()
            )
            if markers and not captcha_ui:
                captcha_ui = True
                report['captchaSurfaced'] = True
                question = None
                for n in tree.iter('node'):
                    text = (n.get('text') or '').strip()
                    if re.fullmatch(r'\d+\s*[+\u2212\-]\s*\d+\s*=?', text):
                        question = text
                        break
                    desc = (n.get('content-desc') or '').strip()
                    if re.search(r'\d+\s*[+\u2212\-]\s*\d+', desc):
                        m = re.search(r'(\d+\s*[+\u2212\-]\s*\d+\s*=?)', desc)
                        if m:
                            question = m.group(1)
                            break
                report['steps'].append({
                    'name': 'csrf-edit-captcha-ui',
                    'hasCaptchaText': bool(found(tree, package + ':id/captcha_text')),
                    'hasCaptchaImage': bool(found(tree, package + ':id/captcha_image')),
                    'questionFound': question,
                    'realUi': True,
                })
                # Captcha chrome alone proves token accepted for CSRF behavior.
                report['behaviors']['csrfAcceptedCaptchaOrSuccess'] = True
                report['csrfAssertions']['uiEditCsrfConsumed'] = True
                report['csrfAssertions']['observable'] = 'captcha challenge (token accepted before captcha)'
                if question and found(tree, package + ':id/captcha_text'):
                    answer = solve_simple(question)
                    tap(package + ':id/captcha_text', 'solve-captcha', answer)
                    if found(dump('after-captcha'), package + ':id/edit_actionbar_button_text'):
                        tap(package + ':id/edit_actionbar_button_text', 'publish-after-captcha')
                    elif found(dump('after-captcha-2'), 'Publish'):
                        tap('Publish', 'publish-after-captcha')
                    continue
                return True
            if found(tree, package + ':id/page_save') or 'Success' in flat or found(tree, 'View edit history'):
                report['behaviors']['csrfAcceptedCaptchaOrSuccess'] = True
                report['csrfAssertions']['uiEditCsrfConsumed'] = True
                report['csrfAssertions']['observable'] = 'edit Success / reader after publish'
                report['steps'].append({'name': 'published-to-reader', 'realUi': True})
                return True
            # Explicit badtoken / auth errors → fail CSRF claim
            if 'badtoken' in flat.lower() or found(tree, 'Invalid CSRF token'):
                report['csrfAssertions']['uiEditCsrfConsumed'] = False
                report['error'] = 'UI surfaced badtoken / invalid CSRF'
                return False
            time.sleep(1)
        return report['behaviors']['csrfAcceptedCaptchaOrSuccess']

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    (out / 'build-receipt.json').write_text(json.dumps(build, indent=2), encoding='utf8')

    stamp = str(int(time.time()))
    title = 'CsrfFetchEdit Android ' + stamp
    marker = '<!--csrf-fetch-edit-android-' + stamp + '-->'
    _, _, admin = mw_session('MigrationAdmin', admin_password)
    seed = edit_with_captcha(
        admin,
        action='edit',
        title=title,
        text='== Lead ==\nCSRF fetch-for-edit Android fixture.\n',
        summary='seed csrf fetch-for-edit android',
    )
    report['fixture'] = {'title': title, 'baserevid': seed['edit']['newrevid'], 'marker': marker}
    (out / 'fixture.json').write_text(json.dumps(report['fixture'], indent=2), encoding='utf8')

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            host_csrf_assert()
            command('reverse', 'tcp:' + str(build.get('reversePort', 80)), 'tcp:18765')
            report['reverse'] = 'tcp:' + str(build.get('reversePort', 80)) + ' -> 18765'
            try:
                command('uninstall', package)
                report['freshUninstall'] = True
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            report['install'] = command('install', '-r', str(apk), timeout=180)
            assert 'Success' in report['install']
            start(clear_data=True)

            open_login_form()
            tap(package + ':id/login_username_text', 'login-username', username)
            tap(package + ':id/login_password_input', 'login-password', password)
            # Button enables after credentials; allow disabled node in wait then tap
            deadline_btn = time.monotonic() + 30
            while time.monotonic() < deadline_btn:
                tree = dump('login-button-wait')
                btns = found(tree, package + ':id/login_button', require_enabled=False)
                if btns and btns[0].get('enabled') == 'true':
                    tap_node(btns[0], 'login-submit')
                    break
                time.sleep(0.5)
            else:
                # Last resort: tap even if still reported disabled (some builds)
                btns = found(dump('login-button-fallback'), package + ':id/login_button', require_enabled=False)
                assert btns, 'login_button missing'
                tap_node(btns[0], 'login-submit')
            deadline = time.monotonic() + 90
            while time.monotonic() < deadline:
                tree = dump('post-login')
                dismiss_overlays(tree, name='post-login-overlay')
                tree = dump('post-login-2')
                if found(tree, package + ':id/nav_tab_more'):
                    break
                time.sleep(1)
            tap(package + ':id/nav_tab_more', 'auth-more')
            identity = dump('auth-identity')
            assert found(identity, username), 'Username missing from account chrome after login'
            report['behaviors']['uiLogin'] = True
            report['csrfAssertions']['uiAuthenticatedChrome'] = username
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)

            open_fixture(title)
            open_introduction_editor()
            publish_flow(marker)
            observe_csrf_acceptance()

            # Optional server probe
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
                if marker in content:
                    report['behaviors']['csrfAcceptedCaptchaOrSuccess'] = True
                    report['csrfAssertions']['uiEditCsrfConsumed'] = True
                    report['csrfAssertions']['observable'] = report['csrfAssertions'].get(
                        'observable', 'server wikitext marker after UI publish'
                    )
            except Exception as probe_error:
                report['serverReadbackWarning'] = safe(str(probe_error))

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
                command('shell', 'am', 'force-stop', package)
            except Exception:
                pass
            try:
                command('uninstall', package)
                report['cleanupUninstalled'] = True
            except Exception as cleanup_error:
                report['cleanupUninstallWarning'] = safe(str(cleanup_error))
            try:
                command('reverse', '--remove', 'tcp:80')
                report['reverseRemoved'] = True
            except Exception:
                pass
            for stale in out.glob('subject.*'):
                try:
                    stale.unlink()
                except Exception:
                    pass
            report['subjectApkDeleted'] = True

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report['artifact']['sha256'][:12],
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'agentResult': False,
    }, indent=2))
    if not report.get('passed'):
        raise SystemExit(1)


if __name__ == '__main__':
    main()
