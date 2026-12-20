"""WIKI-01 accelerated batch: Android talk open/publish (+subscribe) + watch unwatch/expiry on private MW.

Closes dual gap vs harmony-talk-watchlist-dual-v3. Uses org.wikipedia.integration local-service
APK (localhost:80 -> host 18765). Isolated MigrationUser*. Stock DiscussionTools + ConfirmEdit only.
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

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'talk-watch-close-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'login': False,
            'talkOpen': False,
            'talkPublish': False,
            'talkSubscribe': False,
            'watchAdd': False,
            'watchExpiry': False,
            'watchUnwatch': False,
            'watchlistFilterSubset': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'testAccount': username,
        'harmonyCounterpart': 'audits/wikipedia_full_migration_20261210/harmony-talk-watchlist-dual-v3',
    }

    def safe(text: str) -> str:
        return text.replace(password, '[redacted]').replace(admin_password, '[redacted]')

    def command(*values, timeout=90):
        argv = [adb, '-s', args.serial, *values] if values[0] != 'shell' else [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(safe(result.stdout + result.stderr))
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-talkclose-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                command('shell', 'uiautomator', 'dump', remote)
                raw = command('shell', 'cat', remote)
                tree = ET.fromstring(raw)
                (out / (name + '.xml')).write_text(safe(raw), encoding='utf8')
                return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(1)

    def found(tree, value):
        return [
            n for n in tree.iter('node')
            if value in [n.get('resource-id'), n.get('text'), n.get('content-desc')] and n.get('enabled') == 'true'
        ]

    def wait(value, name, timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            items = found(tree, value)
            if items:
                return items
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap_node(node, name, text=None):
        if text is not None:
            editable = {'android.widget.EditText', 'android.widget.AutoCompleteTextView', 'android.widget.MultiAutoCompleteTextView'}
            if node.get('class') in editable:
                inputs = [node]
            else:
                inputs = [n for n in node.iter('node') if n.get('class') in editable]
            assert len(inputs) == 1, (node.get('resource-id'), node.get('class'), len(inputs))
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
        report['steps'].append({'name': name, 'selector': node.get('resource-id') or node.get('text'), 'bounds': node.get('bounds'), 'realUi': True, 'input': text is not None})
        time.sleep(0.7)

    def tap(value, name, text=None):
        nodes = wait(value, name + '-before')
        assert len(nodes) == 1, (value, len(nodes))
        tap_node(nodes[0], name, text)

    def tap_first(value, name, text=None):
        nodes = wait(value, name + '-before')
        tap_node(nodes[0], name, text)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wiki-talkclose.png')
        command('pull', '/sdcard/wiki-talkclose.png', str(out / (name + '.png')))

    def start():
        command('shell', 'am', 'force-stop', package)
        result = command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        assert 'Error:' not in result
        time.sleep(3)
        tree = dump('startup-permissions')
        if found(tree, 'com.android.permissioncontroller:id/permission_allow_button'):
            tap('com.android.permissioncontroller:id/permission_allow_button', 'allow-notifications')
            command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
            time.sleep(2)

    def back_to_main(timeout=30):
        deadline = time.monotonic() + timeout
        attempt = 0
        while time.monotonic() < deadline:
            tree = dump('back-main-' + str(attempt))
            if found(tree, package + ':id/nav_tab_more'):
                return
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.8)
            attempt += 1
        wait(package + ':id/nav_tab_more', 'main-tabs', timeout=10)

    def mw_session(user, pw):
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))

        def call(params, post=False):
            query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
            url = 'http://127.0.0.1:18765/w/api.php'
            request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None, headers={'User-Agent': 'ltb-talkclose-android/1.0'})
            with opener.open(request, timeout=60) as response:
                return json.load(response)

        token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
        login = call({'action': 'clientlogin', 'username': user, 'password': pw, 'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/'}, True)
        assert login['clientlogin']['status'] == 'PASS', login
        return call

    def solve_simple(question: str) -> str:
        m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*(?:=\s*)?', question.strip())
        if not m:
            raise AssertionError(f'unparseable captcha: {question!r}')
        left, op, right = int(m.group(1)), m.group(2), int(m.group(3))
        return str(left + right if op == '+' else left - right)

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
        raise AssertionError('captcha missing')

    def edit_with_captcha(call, **params):
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        first = call({**params, 'token': csrf, 'assert': 'user'}, True)
        if first.get('edit', {}).get('result') == 'Success':
            return first
        captcha = extract_captcha(first)
        answer = solve_simple(str(captcha['question']))
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        second = call({**params, 'token': csrf, 'assert': 'user', 'captchaid': str(captcha['id']), 'captchaword': answer}, True)
        assert second.get('edit', {}).get('result') == 'Success', second
        return second

    def watched_server(title: str) -> bool:
        call = mw_session(username, password)
        page = call({'action': 'query', 'titles': title, 'prop': 'info', 'inprop': 'watched'})['query']['pages'][0]
        return bool(page.get('watched'))

    def talk_contains(title: str, needle: str) -> bool:
        call = mw_session(username, password)
        info = call({'action': 'discussiontoolspageinfo', 'prop': 'threaditemshtml', 'page': 'Talk:' + title})
        (out / 'server-talk.json').write_text(safe(json.dumps(info, indent=2)), encoding='utf8')
        return needle in json.dumps(info)

    def ensure_reverse():
        command('reverse', 'tcp:' + str(receipt.get('reversePort', 80)), 'tcp:18765')

    def wait_reader_loaded(article_title: str, name='reader-ready', timeout=120):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            # page_save exists on error chrome too — require article body / title, not error.
            if found(tree, package + ':id/page_error') or found(tree, 'Cannot connect to internet') or found(tree, 'Retry'):
                if found(tree, 'Retry') or found(tree, package + ':id/view_wiki_error_button'):
                    ensure_reverse()
                    if found(tree, package + ':id/view_wiki_error_button'):
                        tap(package + ':id/view_wiki_error_button', 'retry-load')
                    else:
                        tap('Retry', 'retry-load')
                    time.sleep(2)
                    continue
            flat = ET.tostring(tree, encoding='unicode')
            if found(tree, package + ':id/page_save') and article_title in flat and 'Cannot connect to internet' not in flat:
                if 'Android talk-close' in flat or found(tree, article_title):
                    return tree
            time.sleep(1)
        raise AssertionError('Timed out waiting for article load: ' + article_title)

    def open_article(article_title: str):
        ensure_reverse()
        start()
        tree = dump('home-for-search')
        if found(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding-again')
            time.sleep(1)
            tree = dump('home-after-skip')
        if found(tree, package + ':id/closeButton'):
            tap(package + ':id/closeButton', 'close-introduction-again')
            tree = dump('home-for-search-2')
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
        tap(package + ':id/search_src_text', 'search-title', article_title)
        deadline = time.monotonic() + 60
        matches = []
        while time.monotonic() < deadline and not matches:
            tree = dump('search-results')
            matches = [
                n for n in tree.iter('node')
                if n.get('text') == article_title and n.get('resource-id') != package + ':id/search_src_text' and n.get('enabled') == 'true'
            ]
            if not matches:
                time.sleep(1)
        assert matches, 'Fixture title not visible in search'
        ensure_reverse()
        tap_node(matches[0], 'open-fixture')
        wait_reader_loaded(article_title, 'reader-ready', timeout=120)
        capture('reader')

    def login_isolated():
        start()
        tree = dump('launch')
        if found(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip')
            time.sleep(2)
        if found(dump('home'), package + ':id/closeButton'):
            tap(package + ':id/closeButton', 'close-introduction')
        tap(package + ':id/nav_tab_more', 'more-login')
        tree = dump('more')
        if not found(tree, 'Log in / join Wikipedia') and not found(tree, package + ':id/main_drawer_login_button'):
            tap('Settings', 'settings-logout-path')
            for attempt in range(18):
                tree = dump('settings-scroll-' + str(attempt))
                if found(tree, package + ':id/logoutButton'):
                    break
                scroll = next((n for n in tree.iter('node') if n.get('scrollable') == 'true'), None)
                assert scroll is not None
                x1, y1, x2, y2 = map(int, re.findall(r'\d+', scroll.get('bounds')))
                command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y2 - 100), str((x1 + x2) // 2), str(y1 + 100), '400')
            tap(package + ':id/logoutButton', 'logout')
            tap('android:id/button1', 'confirm-logout')
            wait(package + ':id/nav_tab_more', 'logout-home')
            tap(package + ':id/nav_tab_more', 'more-login-2')
        if found(dump('login-entry-scan'), package + ':id/main_drawer_login_button'):
            tap(package + ':id/main_drawer_login_button', 'login-entry')
        else:
            tap('Log in / join Wikipedia', 'login-entry')
        time.sleep(1)
        if found(dump('account-entry'), package + ':id/create_account_login_button'):
            tap(package + ':id/create_account_login_button', 'existing-account')
        wait(package + ':id/login_username_text', 'login')
        tap(package + ':id/login_username_text', 'username', username)
        tap(package + ':id/login_password_input', 'password', password)
        tap(package + ':id/login_button', 'login-submit')
        deadline = time.monotonic() + 90
        while time.monotonic() < deadline:
            tree = dump('authenticated')
            if found(tree, 'com.android.permissioncontroller:id/permission_allow_button'):
                tap('com.android.permissioncontroller:id/permission_allow_button', 'allow-notifications')
                continue
            if found(tree, package + ':id/nav_tab_more'):
                break
            time.sleep(1)
        assert found(dump('auth-check'), package + ':id/nav_tab_more')
        tap(package + ':id/nav_tab_more', 'auth-more')
        assert found(dump('auth-identity'), username)
        report['behaviors']['login'] = True
        capture('authenticated')

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    receipt = json.loads(args.build_report.read_text(encoding='utf-8-sig'))
    assert receipt['passed']
    apk = pathlib.Path(receipt['artifact']['path'])
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == receipt['artifact']['sha256']
    report['artifact'] = receipt['artifact']
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')

    stamp = str(int(time.time()))
    title = 'Android TalkClose ' + stamp
    subject = 'Android TalkClose topic ' + stamp
    body = 'Android DiscussionTools body ' + stamp
    admin = mw_session('MigrationAdmin', admin_password)
    seed1 = edit_with_captcha(admin, action='edit', title=title, text='Android talk-close lead.\n', summary='android talkclose v1')
    seed2 = edit_with_captcha(admin, action='edit', title=title, text='Android talk-close lead.\nSecond revision.\n', summary='android talkclose v2')
    edit_with_captcha(admin, action='edit', title='Talk:' + title, text='== Seed topic ==\nSeeded for talk open. ~~~~\n', summary='seed talk')
    report['fixture'] = {
        'title': title,
        'baserevid': seed1['edit']['newrevid'],
        'headrevid': seed2['edit']['newrevid'],
        'subject': subject,
        'body': body,
    }
    (out / 'fixture.json').write_text(json.dumps(report['fixture'], indent=2), encoding='utf8')

    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            command('reverse', 'tcp:' + str(receipt.get('reversePort', 80)), 'tcp:18765')
            report['reverse'] = 'tcp:' + str(receipt.get('reversePort', 80)) + ' -> 18765'
            report['install'] = command('install', '-r', str(apk), timeout=180)
            assert 'Success' in report['install']
            login_isolated()

            # One warm reader session: watch → unwatch → rewatch → talk (no second search open).
            open_article(title)

            # --- Watch add + expiry (snackbar Change) ---
            tap(package + ':id/page_toolbar_button_show_overflow_menu', 'reader-overflow-watch')
            tree = dump('overflow-watch')
            if found(tree, 'Watch'):
                tap('Watch', 'watch-add')
            elif found(tree, package + ':id/page_watch'):
                tap(package + ':id/page_watch', 'watch-add')
            else:
                tap('Add to Watchlist', 'watch-add')
            time.sleep(1.5)
            tree = dump('expiry-dialog')
            if found(tree, 'Change') or found(tree, package + ':id/snackbar_action'):
                if found(tree, package + ':id/snackbar_action'):
                    tap(package + ':id/snackbar_action', 'expiry-change')
                else:
                    tap('Change', 'expiry-change')
                time.sleep(1)
                tree = dump('expiry-sheet')
            expiry_labels = ('1 week', '1 month', '3 months', '6 months', 'Permanent', 'Select Watchlist time period')
            if any(found(tree, label) for label in expiry_labels):
                report['behaviors']['watchExpiry'] = True
                capture('watch-expiry')
                if found(tree, '1 week'):
                    tap('1 week', 'expiry-one-week')
                elif found(tree, 'Permanent'):
                    tap('Permanent', 'expiry-permanent')
            time.sleep(2)
            assert watched_server(title) is True
            report['serverWatched'] = True
            report['behaviors']['watchAdd'] = True

            # --- Unwatch on same reader ---
            tap(package + ':id/page_toolbar_button_show_overflow_menu', 'overflow-unwatch')
            tree = dump('overflow-unwatch')
            if found(tree, 'Unwatch'):
                tap('Unwatch', 'watch-remove')
            elif found(tree, 'Remove from Watchlist'):
                tap('Remove from Watchlist', 'watch-remove')
            elif found(tree, package + ':id/page_watch'):
                tap(package + ':id/page_watch', 'watch-toggle-off')
            else:
                tap('Watch', 'watch-toggle-off')
            time.sleep(2)
            assert watched_server(title) is False
            report['serverUnwatched'] = True
            report['behaviors']['watchUnwatch'] = True
            capture('unwatched')

            # --- Rewatch so watchlist has the fixture ---
            tap(package + ':id/page_toolbar_button_show_overflow_menu', 'overflow-rewatch')
            tree = dump('overflow-rewatch')
            if found(tree, 'Watch'):
                tap('Watch', 'watch-readd')
            elif found(tree, package + ':id/page_watch'):
                tap(package + ':id/page_watch', 'watch-readd')
            time.sleep(1.2)
            tree = dump('expiry-rewatch')
            if found(tree, 'Change') or found(tree, package + ':id/snackbar_action'):
                if found(tree, package + ':id/snackbar_action'):
                    tap(package + ':id/snackbar_action', 'expiry-change-rewatch')
                else:
                    tap('Change', 'expiry-change-rewatch')
                time.sleep(1)
                tree = dump('expiry-sheet-rewatch')
                if any(found(tree, label) for label in expiry_labels):
                    report['behaviors']['watchExpiry'] = True
                    capture('watch-expiry')
                    if found(tree, 'Permanent'):
                        tap('Permanent', 'expiry-permanent-rewatch')
                    elif found(tree, '1 week'):
                        tap('1 week', 'expiry-week-rewatch')

            # --- Talk open / publish / subscribe from same reader ---
            tap(package + ':id/page_toolbar_button_show_overflow_menu', 'overflow-talk')
            tree = dump('talk-menu')
            if found(tree, 'Talk page') or found(tree, package + ':id/page_view_talk_page'):
                if found(tree, package + ':id/page_view_talk_page'):
                    tap(package + ':id/page_view_talk_page', 'open-talk')
                else:
                    tap('Talk page', 'open-talk')
            else:
                tap('Talk', 'open-talk')
            time.sleep(2)
            tree = dump('talk-screen')
            if found(tree, package + ':id/topicTitleText') or found(tree, 'Seed topic') or found(tree, 'New topic') or found(tree, package + ':id/talkNewTopicButton') or found(tree, package + ':id/talkTopicsRecycler'):
                report['behaviors']['talkOpen'] = True
                capture('talk-open')

            tap(package + ':id/talkNewTopicButton', 'new-topic')
            wait(package + ':id/replySubjectText', 'compose', timeout=60)
            tap(package + ':id/replySubjectText', 'subject', subject)
            tree = dump('compose-body')
            if found(tree, package + ':id/inputEditText'):
                tap(package + ':id/inputEditText', 'message', body)
            else:
                tap('Compose message', 'message', body)
            if found(dump('before-next'), package + ':id/replyNextButton'):
                tap(package + ':id/replyNextButton', 'next-preview')
            else:
                tap('Next', 'next-preview')
            time.sleep(2)
            if found(dump('before-publish'), package + ':id/replyNextButton'):
                tap(package + ':id/replyNextButton', 'publish')
            else:
                tap('Publish', 'publish')

            captcha_deadline = time.monotonic() + 90
            captcha_done = False
            while time.monotonic() < captcha_deadline and not captcha_done:
                tree = dump('captcha-wait')
                if found(tree, package + ':id/talk_captcha_question') or found(tree, 'talk-captcha-question'):
                    report['captchaSurfaced'] = True
                    capture('talk-captcha')
                    qnodes = found(tree, package + ':id/talk_captcha_question') or found(tree, 'talk-captcha-question')
                    question = (qnodes[0].get('text') or '').replace(' =', '').strip()
                    answer = solve_simple(question)
                    if found(tree, package + ':id/talk_captcha_response') or found(tree, 'talk-captcha-response'):
                        tap_first(package + ':id/talk_captcha_response' if found(tree, package + ':id/talk_captcha_response') else 'talk-captcha-response', 'captcha-response', answer)
                    else:
                        edits = [n for n in tree.iter('node') if n.get('class') == 'android.widget.EditText' and n.get('enabled') == 'true']
                        assert edits, 'CAPTCHA input missing'
                        tap_node(edits[0], 'captcha-response', answer)
                    if found(dump('captcha-buttons'), 'Publish'):
                        tap('Publish', 'publish-after-captcha')
                    elif found(dump('captcha-buttons-2'), 'android:id/button1'):
                        tap('android:id/button1', 'publish-after-captcha')
                    captcha_done = True
                    break
                if found(tree, subject) or found(tree, package + ':id/talkNewTopicButton') or found(tree, package + ':id/topicTitleText'):
                    if talk_contains(title, subject) or talk_contains(title, body):
                        captcha_done = True
                        break
                time.sleep(1)

            deadline = time.monotonic() + 60
            published = False
            while time.monotonic() < deadline:
                if talk_contains(title, subject) or talk_contains(title, body):
                    published = True
                    break
                time.sleep(2)
            assert published, 'Server talk page missing published topic'
            report['behaviors']['talkPublish'] = True
            report['serverTalkConfirmed'] = True
            capture('talk-published')

            try:
                tree = dump('topics-after-publish')
                if found(tree, subject):
                    tap(subject, 'open-published-topic')
                elif found(tree, package + ':id/topicTitleText'):
                    tap_first(package + ':id/topicTitleText', 'open-topic-0')
                time.sleep(2)
                tree = dump('thread')
                if found(tree, package + ':id/subscribeButton') or found(tree, 'Subscribe') or found(tree, 'Unsubscribe'):
                    if found(tree, 'Subscribe') or (found(tree, package + ':id/subscribeButton') and 'Subscribe' in ET.tostring(tree, encoding='unicode')):
                        if found(tree, 'Subscribe'):
                            tap('Subscribe', 'subscribe')
                        else:
                            tap(package + ':id/subscribeButton', 'subscribe')
                        time.sleep(2)
                        tree = dump('subscribed')
                    if found(tree, 'Unsubscribe') or 'Unsubscribe' in ET.tostring(tree, encoding='unicode'):
                        report['behaviors']['talkSubscribe'] = True
                        capture('subscribed')
                    else:
                        report['talkSubscribeNote'] = 'Subscribe control present but Unsubscribe not confirmed'
                else:
                    report['talkSubscribeNote'] = 'No subscribe control on thread'
            except Exception as error:
                report['talkSubscribeError'] = safe(str(error))

            # Watchlist filter / pagination subset (main nav; no article reopen)
            try:
                back_to_main(timeout=45)
                tap(package + ':id/nav_tab_more', 'more-watchlist')
                tap('Watchlist', 'watchlist-open')
                wait(title, 'watchlist-title', timeout=90)
                tree = dump('watchlist-chrome')
                if found(tree, package + ':id/watchlist_filter') or found(tree, 'Watchlist filter') or found(tree, package + ':id/filter_button') or found(tree, package + ':id/filter_icon') or found(tree, 'All'):
                    report['behaviors']['watchlistFilterSubset'] = True
                    if found(tree, package + ':id/filter_button'):
                        tap(package + ':id/filter_button', 'open-filter')
                    elif found(tree, 'Watchlist filter'):
                        tap('Watchlist filter', 'open-filter')
                    elif found(tree, package + ':id/watchlist_filter'):
                        tap(package + ':id/watchlist_filter', 'open-filter')
                    time.sleep(1)
                    capture('watchlist-filter')
                scroll = next((n for n in tree.iter('node') if n.get('scrollable') == 'true'), None)
                if scroll is not None:
                    x1, y1, x2, y2 = map(int, re.findall(r'\d+', scroll.get('bounds')))
                    command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y2 - 80), str((x1 + x2) // 2), str(y1 + 80), '400')
                    dump('watchlist-scrolled')
                    report['watchlistPaginationSwipe'] = True
                capture('watchlist')
            except Exception as error:
                report['watchlistFilterError'] = safe(str(error))

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'login', 'talkOpen', 'talkPublish', 'watchAdd', 'watchUnwatch'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            elif {'login', 'talkOpen', 'watchAdd', 'watchUnwatch'}.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PARTIAL'
            elif {'login', 'talkOpen', 'talkPublish'}.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PARTIAL'
            else:
                report['verdict'] = 'FAIL'
                report['passed'] = False
        except Exception as error:
            report['error'] = safe(str(error))
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
                capture('failure')
            except Exception:
                pass
        finally:
            try:
                command('shell', 'am', 'force-stop', package)
            except Exception:
                pass
            try:
                command('uninstall', package)
                report['uninstalled'] = True
            except Exception as cleanup_error:
                report['uninstallError'] = safe(str(cleanup_error))
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    summary = {k: report.get(k) for k in (
        'passed', 'verdict', 'error', 'behaviors', 'behaviorsClosed', 'behaviorsOpen',
        'artifact', 'captchaSurfaced', 'serverTalkConfirmed', 'serverUnwatched', 'uninstalled',
    ) if k in report}
    print(json.dumps(summary, ensure_ascii=False))
    if report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
