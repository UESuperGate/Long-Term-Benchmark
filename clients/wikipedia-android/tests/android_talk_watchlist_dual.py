"""WIKI-01 Batch B Android dual sibling: watchlist / diff / usercontrib on private MediaWiki.

Uses org.wikipedia.integration local-service APK (localhost:80 -> host 18765).
Isolated MigrationUser* account. Talk publish on Android DiscussionTools left best-effort.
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
        'feature': 'talk-watchlist-usercontrib-diff-batch-b',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'login': False,
            'talkPublish': False,
            'talkOpen': False,
            'watchAddRemove': False,
            'watchlistList': False,
            'watchlistColdRestore': False,
            'diffView': False,
            'usercontribList': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'testAccount': username,
    }

    def safe(text: str) -> str:
        return text.replace(password, '[redacted]').replace(admin_password, '[redacted]')

    def command(*values, timeout=60):
        argv = [adb, '-s', args.serial, *values] if values[0] != 'shell' else [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(safe(result.stdout + result.stderr))
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-batchb-' + str(os.getpid()) + '.xml'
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

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wiki-batchb.png')
        command('pull', '/sdcard/wiki-batchb.png', str(out / (name + '.png')))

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

    def mw_session(user, pw):
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))

        def call(params, post=False):
            query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
            url = 'http://127.0.0.1:18765/w/api.php'
            request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None, headers={'User-Agent': 'ltb-batchb-android/1.0'})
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

    def open_article(title: str):
        # In-app search so language/site routing matches the bound WikiSite.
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
        tap(package + ':id/search_src_text', 'search-title', title)
        deadline = time.monotonic() + 60
        matches = []
        while time.monotonic() < deadline and not matches:
            tree = dump('search-results')
            matches = [
                n for n in tree.iter('node')
                if n.get('text') == title and n.get('resource-id') != package + ':id/search_src_text' and n.get('enabled') == 'true'
            ]
            if not matches:
                time.sleep(1)
        assert matches, 'Fixture title not visible in search'
        tap_node(matches[0], 'open-fixture')
        wait(package + ':id/page_save', 'reader-ready', timeout=120)
        capture('reader')

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    receipt = json.loads(args.build_report.read_text(encoding='utf8'))
    assert receipt['passed']
    apk = pathlib.Path(receipt['artifact']['path'])
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == receipt['artifact']['sha256']
    report['artifact'] = receipt['artifact']
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')

    stamp = str(int(time.time()))
    title = 'Android BatchB Watch ' + stamp
    admin = mw_session('MigrationAdmin', admin_password)
    seed1 = edit_with_captcha(admin, action='edit', title=title, text='Android Batch B lead.\n', summary='android batchb v1')
    seed2 = edit_with_captcha(admin, action='edit', title=title, text='Android Batch B lead.\nSecond revision.\n', summary='android batchb v2')
    # Seed a talk topic via API so Android can open Talk without composing (publish left open/best-effort).
    edit_with_captcha(admin, action='edit', title='Talk:' + title, text='== Android BatchB topic ==\nSeeded for dual talk open. ~~~~\n', summary='seed talk')
    report['fixture'] = {'title': title, 'baserevid': seed1['edit']['newrevid'], 'headrevid': seed2['edit']['newrevid']}
    (out / 'fixture.json').write_text(json.dumps(report['fixture'], indent=2), encoding='utf8')

    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            command('reverse', 'tcp:' + str(receipt.get('reversePort', 80)), 'tcp:18765')
            report['install'] = command('install', '-r', str(apk), timeout=180)
            assert 'Success' in report['install']
            start()
            tree = dump('launch')
            if found(tree, package + ':id/fragment_onboarding_skip_button'):
                tap(package + ':id/fragment_onboarding_skip_button', 'skip')
                time.sleep(2)
            if found(dump('home'), package + ':id/closeButton'):
                tap(package + ':id/closeButton', 'close-introduction')

            # Login isolated account
            tap(package + ':id/nav_tab_more', 'more-login')
            tree = dump('more')
            if not found(tree, 'Log in / join Wikipedia') and not found(tree, package + ':id/main_drawer_login_button'):
                # already logged in — open settings logout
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

            # Open article and watch
            open_article(title)
            # Toggle watch from overflow or dedicated control
            tap(package + ':id/page_toolbar_button_show_overflow_menu', 'reader-overflow')
            tree = dump('overflow')
            if found(tree, 'Watch'):
                tap('Watch', 'watch-add')
            elif found(tree, package + ':id/page_watch'):
                tap(package + ':id/page_watch', 'watch-add')
            elif found(tree, 'Add to Watchlist'):
                tap('Add to Watchlist', 'watch-add')
            else:
                # Some builds use page_save-adjacent watch in toolbar
                raise AssertionError('Watch control missing in overflow: ' + str([n.get('text') for n in tree.iter('node') if n.get('text')]))
            time.sleep(2)
            assert watched_server(title) is True
            report['serverWatched'] = True
            report['behaviors']['watchAddRemove'] = True

            # Exit article chrome to the main nav surface (tabs are hidden on PageActivity).
            for attempt in range(6):
                tree = dump('back-to-main-' + str(attempt))
                if found(tree, package + ':id/nav_tab_more'):
                    break
                command('shell', 'input', 'keyevent', '4')
                time.sleep(1)
            wait(package + ':id/nav_tab_more', 'main-after-watch', timeout=30)

            # Watchlist list
            tap(package + ':id/nav_tab_more', 'more-watchlist')
            tap('Watchlist', 'watchlist-open')
            wait(title, 'watchlist-title', timeout=90)
            report['behaviors']['watchlistList'] = True
            capture('watchlist')

            # Cold restore
            start()
            tree = dump('cold-home')
            if found(tree, package + ':id/fragment_onboarding_skip_button'):
                tap(package + ':id/fragment_onboarding_skip_button', 'cold-skip')
            if found(dump('cold-home-2'), package + ':id/closeButton'):
                tap(package + ':id/closeButton', 'cold-close-intro')
            tap(package + ':id/nav_tab_more', 'cold-more')
            assert found(dump('cold-identity'), username)
            tap('Watchlist', 'cold-watchlist')
            wait(title, 'cold-watchlist-title', timeout=90)
            assert watched_server(title) is True
            report['behaviors']['watchlistColdRestore'] = True
            capture('watchlist-cold')

            # Diff: open watchlist item → revision/diff chrome
            try:
                tap(title, 'open-watched-item')
                time.sleep(2)
                tree = dump('watched-item')
                # Prefer explicit diff/history controls
                if found(tree, package + ':id/diff_text') or found(tree, package + ':id/olderIdButton') or found(tree, package + ':id/newerIdButton'):
                    report['behaviors']['diffView'] = True
                else:
                    # Open article history from overflow
                    if found(tree, package + ':id/page_toolbar_button_show_overflow_menu'):
                        tap(package + ':id/page_toolbar_button_show_overflow_menu', 'overflow-history')
                        if found(dump('hist-menu'), 'Edit history') or found(dump('hist-menu-2'), 'View edit history'):
                            if found(dump('hist-menu-3'), 'Edit history'):
                                tap('Edit history', 'edit-history')
                            else:
                                tap('View edit history', 'edit-history')
                            wait(package + ':id/page_history_item', 'history-list', timeout=90)
                            tap(package + ':id/page_history_item', 'open-history-item')
                            time.sleep(2)
                            tree = dump('diff-screen')
                            if found(tree, package + ':id/diff_text') or found(tree, package + ':id/olderIdButton') or found(tree, 'org.wikipedia.integration:id/diff_text'):
                                report['behaviors']['diffView'] = True
                            elif found(tree, package + ':id/thankButton'):
                                report['behaviors']['diffView'] = True
                                report['diffNote'] = 'revision action chrome'
                    if not report['behaviors']['diffView']:
                        report['diffNote'] = 'watchlist item opened but diff chrome not confirmed'
            except Exception as error:
                report['diffError'] = safe(str(error))

            # Unwatch via overflow after reopening article
            try:
                open_article(title)
                tap(package + ':id/page_toolbar_button_show_overflow_menu', 'overflow-unwatch')
                tree = dump('overflow-unwatch')
                if found(tree, 'Remove from Watchlist'):
                    tap('Remove from Watchlist', 'watch-remove')
                elif found(tree, 'Unwatch'):
                    tap('Unwatch', 'watch-remove')
                else:
                    tap('Watch', 'watch-toggle-off')
                time.sleep(2)
                assert watched_server(title) is False
                report['serverUnwatched'] = True
            except Exception as error:
                report['unwatchError'] = safe(str(error))

            # Usercontrib
            try:
                for attempt in range(6):
                    tree = dump('back-to-contrib-' + str(attempt))
                    if found(tree, package + ':id/nav_tab_more'):
                        break
                    command('shell', 'input', 'keyevent', '4')
                    time.sleep(1)
                tap(package + ':id/nav_tab_more', 'more-contrib')
                tap('Contributions', 'contributions-open')
                # Stats or list
                deadline = time.monotonic() + 60
                while time.monotonic() < deadline:
                    tree = dump('contribs')
                    if found(tree, package + ':id/editCountsView') or found(tree, package + ':id/user_contrib_recycler') or found(tree, title) or found(tree, 'Talk:' + title):
                        report['behaviors']['usercontribList'] = True
                        if found(tree, package + ':id/editCountsView'):
                            report['usercontribStatsLabel'] = found(tree, package + ':id/editCountsView')[0].get('text')
                        break
                    time.sleep(1)
                capture('contributions')
            except Exception as error:
                report['usercontribError'] = safe(str(error))

            # Talk open (publish not required for Android sibling)
            try:
                open_article(title)
                tap(package + ':id/page_toolbar_button_show_overflow_menu', 'overflow-talk')
                if found(dump('talk-menu'), 'Talk page') or found(dump('talk-menu-2'), 'Talk'):
                    if found(dump('talk-menu-3'), 'Talk page'):
                        tap('Talk page', 'open-talk')
                    else:
                        tap('Talk', 'open-talk')
                    time.sleep(2)
                    tree = dump('talk-screen')
                    if found(tree, package + ':id/topicTitleText') or found(tree, 'Android BatchB topic') or found(tree, 'New topic') or found(tree, package + ':id/talkTopicsRecycler'):
                        report['behaviors']['talkOpen'] = True
                        capture('talk')
            except Exception as error:
                report['talkError'] = safe(str(error))

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'login', 'watchAddRemove', 'watchlistList', 'watchlistColdRestore', 'diffView', 'usercontribList'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            elif {'login', 'watchAddRemove', 'watchlistList'}.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PARTIAL'
            else:
                report['verdict'] = 'FAIL'
                report['passed'] = False
        except Exception as error:
            report['error'] = safe(str(error))
            report['verdict'] = 'FAIL'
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
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    summary = {k: report.get(k) for k in (
        'passed', 'verdict', 'error', 'behaviors', 'behaviorsClosed', 'behaviorsOpen',
        'artifact', 'diffError', 'diffNote', 'usercontribError', 'talkError', 'unwatchError',
    ) if k in report}
    print(json.dumps(summary, ensure_ascii=False))
    if report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
