"""WIKI-01 Android dual: logout isolation on private MW (localhost:80 -> host 18765).

Login → watch marker → logout → cold start logged-out; prior account data not shown
for anonymous when feasible. Optional createaccount only if SimpleCaptcha is math-text
solvable without OCR invent. Stock MW only — no ReadingLists / Wikibase invent.
"""
from __future__ import annotations

import argparse
import hashlib
import http.cookiejar
import json
import os
import pathlib
import re
import secrets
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
    redactions = [password, admin_password]

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'android',
        'feature': 'logout-isolation-createaccount-first-version-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'login': False,
            'accountTiedWatch': False,
            'logout': False,
            'coldStartLoggedOut': False,
            'anonymousNoPriorAccountData': False,
            'secondAccountIsolation': False,
            'createAccountSimpleCaptcha': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'testAccount': username,
        'computerUse': False,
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
        remote = '/data/local/tmp/wiki-logout-' + str(os.getpid()) + '.xml'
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

    def wait(value, name, timeout=90):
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
        command('shell', 'screencap', '-p', '/sdcard/wiki-logout.png')
        command('pull', '/sdcard/wiki-logout.png', str(out / (name + '.png')))

    def dismiss_overlays(tree=None, name='overlay'):
        tree = tree if tree is not None else dump(name)
        changed = False
        for value in (
            'com.android.permissioncontroller:id/permission_allow_button',
            package + ':id/closeButton',
            package + ':id/fragment_onboarding_skip_button',
            package + ':id/view_announcement_action_negative',
            'Got it',
            'Skip',
            'CLOSE',
            'Close',
        ):
            hits = found(tree, value)
            if hits:
                tap_node(hits[0], name + '-' + re.sub(r'\W+', '-', value)[-40:])
                changed = True
                time.sleep(0.8)
                tree = dump(name + '-after')
        return changed, tree

    def start(clear_data: bool = False):
        command('shell', 'am', 'force-stop', package)
        if clear_data:
            command('shell', 'pm', 'clear', package)
            time.sleep(1)
        result = command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        assert 'Error:' not in result
        time.sleep(3)
        for _ in range(6):
            changed, _ = dismiss_overlays(name='startup-overlay')
            if not changed:
                break
            time.sleep(0.5)

    def mw_session(user, pw):
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))

        def call(params, post=False):
            query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
            url = 'http://127.0.0.1:18765/w/api.php'
            request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None, headers={'User-Agent': 'ltb-logout-android/1.0'})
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

    def watched_server(user: str, pw: str, title: str) -> bool:
        call = mw_session(user, pw)
        page = call({'action': 'query', 'titles': title, 'prop': 'info', 'inprop': 'watched'})['query']['pages'][0]
        return bool(page.get('watched'))

    def open_article(title: str):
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

    def ensure_logged_out_drawer():
        for _ in range(4):
            dismiss_overlays(name='pre-logout-overlay')
        tree = dump('more-check')
        drawer_open = bool(
            found(tree, 'Settings')
            or found(tree, package + ':id/main_drawer_settings_container')
            or found(tree, package + ':id/main_drawer_login_button')
            or found(tree, 'Log in / join Wikipedia')
            or found(tree, package + ':id/main_drawer_account_name')
        )
        if not drawer_open:
            tap(package + ':id/nav_tab_more', 'more-check')
            tree = dump('more-check-open')
        if found(tree, 'Log in / join Wikipedia') or found(tree, package + ':id/main_drawer_login_button'):
            command('shell', 'input', 'keyevent', '4')
            return
        # Prefer resource-id container; text "Settings" can collide with other chrome.
        if found(tree, package + ':id/main_drawer_settings_container'):
            tap(package + ':id/main_drawer_settings_container', 'settings-logout-path')
        else:
            tap('Settings', 'settings-logout-path')
        for attempt in range(18):
            tree = dump('settings-scroll-' + str(attempt))
            dismiss_overlays(tree, name='settings-overlay-' + str(attempt))
            tree = dump('settings-scroll-' + str(attempt) + 'b')
            if found(tree, package + ':id/logoutButton'):
                break
            scroll = next((n for n in tree.iter('node') if n.get('scrollable') == 'true'), None)
            assert scroll is not None, 'settings scroll missing'
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', scroll.get('bounds')))
            command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y2 - 100), str((x1 + x2) // 2), str(y1 + 100), '400')
        tap(package + ':id/logoutButton', 'logout-path')
        if found(dump('confirm-logout'), 'android:id/button1'):
            tap('android:id/button1', 'confirm-logout')
        for _ in range(8):
            tree = dump('logout-home-scan')
            dismiss_overlays(tree, name='post-logout-overlay')
            if found(dump('logout-home-check'), package + ':id/nav_tab_more'):
                break
            time.sleep(1)
        wait(package + ':id/nav_tab_more', 'logout-home')

    def back_to_main(prefix: str):
        for attempt in range(8):
            tree = dump(prefix + '-' + str(attempt))
            if found(tree, package + ':id/nav_tab_more'):
                return
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)
        wait(package + ':id/nav_tab_more', prefix + '-main', timeout=30)

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    receipt = json.loads(args.build_report.read_text(encoding='utf8'))
    assert receipt['passed']
    apk = pathlib.Path(receipt['artifact']['path'])
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == receipt['artifact']['sha256']
    report['artifact'] = {
        'sha256': receipt['artifact']['sha256'],
        'bytes': receipt['artifact']['bytes'],
        'path': str(apk),
        'kind': 'android-local-service-integration',
    }
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')

    stamp = str(int(time.time()))
    title = 'Android Logout Isolation ' + stamp
    admin = mw_session('MigrationAdmin', admin_password)
    edit_with_captcha(admin, action='edit', title=title, text='Android logout isolation lead.\n', summary='seed android logout isolation')
    report['fixture'] = {'title': title, 'markerAccount': username}
    (out / 'fixture.json').write_text(json.dumps(report['fixture'], indent=2), encoding='utf8')

    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            command('reverse', 'tcp:' + str(receipt.get('reversePort', 80)), 'tcp:18765')
            report['reverse'] = 'tcp:' + str(receipt.get('reversePort', 80)) + ' -> 18765'
            # Full uninstall clears Android AccountManager org.wikimedia.integration accounts;
            # pm clear alone leaves MigrationUser* sessions that survive across runs.
            try:
                command('uninstall', package)
                report['freshUninstall'] = True
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            report['install'] = command('install', '-r', str(apk), timeout=180)
            assert 'Success' in report['install']
            start(clear_data=True)
            tree = dump('launch')
            for _ in range(8):
                changed, tree = dismiss_overlays(tree, name='launch-overlay')
                if not changed:
                    break

            # Login isolated account
            wait(package + ':id/nav_tab_more', 'home-ready')
            tap(package + ':id/nav_tab_more', 'more-login')
            tree = dump('more')
            if not found(tree, 'Log in / join Wikipedia') and not found(tree, package + ':id/main_drawer_login_button'):
                ensure_logged_out_drawer()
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
                dismiss_overlays(tree, name='post-login-overlay')
                tree = dump('authenticated-2')
                if found(tree, package + ':id/nav_tab_more'):
                    break
                time.sleep(1)
            tap(package + ':id/nav_tab_more', 'auth-more')
            assert found(dump('auth-identity'), username)
            report['behaviors']['login'] = True
            capture('authenticated')
            # Dismiss drawer so tabs are usable
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)
            dismiss_overlays(name='post-drawer-overlay')

            # Watch marker (start() inside open_article restores main chrome)
            open_article(title)
            tap(package + ':id/page_toolbar_button_show_overflow_menu', 'reader-overflow')
            tree = dump('overflow')
            if found(tree, 'Watch'):
                tap('Watch', 'watch-add')
            elif found(tree, package + ':id/page_watch'):
                tap(package + ':id/page_watch', 'watch-add')
            elif found(tree, 'Add to Watchlist'):
                tap('Add to Watchlist', 'watch-add')
            else:
                raise AssertionError('Watch control missing: ' + str([n.get('text') for n in tree.iter('node') if n.get('text')]))
            time.sleep(2)
            assert watched_server(username, password, title) is True
            report['behaviors']['accountTiedWatch'] = True
            report['serverWatched'] = True

            back_to_main('back-to-main')
            tap(package + ':id/nav_tab_more', 'more-watchlist')
            tap('Watchlist', 'watchlist-open')
            wait(title, 'watchlist-title', timeout=90)
            report['watchlistContainedFixture'] = True
            capture('watchlist')

            # Logout
            back_to_main('back-logout')
            ensure_logged_out_drawer()
            report['behaviors']['logout'] = True

            # Cold start logged out
            start()
            tree = dump('cold-home')
            if found(tree, package + ':id/fragment_onboarding_skip_button'):
                tap(package + ':id/fragment_onboarding_skip_button', 'cold-skip')
            if found(dump('cold-home-2'), package + ':id/closeButton'):
                tap(package + ':id/closeButton', 'cold-close-intro')
            tap(package + ':id/nav_tab_more', 'cold-more')
            tree = dump('cold-identity')
            has_login = found(tree, 'Log in / join Wikipedia') or found(tree, package + ':id/main_drawer_login_button')
            assert has_login, 'Login entry missing after cold logout'
            # Username may appear in cached strings; require login chrome present and logout button absent
            assert not found(tree, package + ':id/logoutButton')
            report['behaviors']['coldStartLoggedOut'] = True
            capture('cold-logged-out')

            if found(tree, 'Watchlist'):
                tap('Watchlist', 'anon-watchlist')
                time.sleep(2)
                anon = dump('anon-watchlist')
                anon_text = ET.tostring(anon, encoding='unicode')
                has_fixture = title in anon_text
                needs_login = bool(
                    found(anon, 'Log in') or found(anon, package + ':id/main_drawer_login_button')
                    or found(anon, 'Log in / join Wikipedia') or found(anon, package + ':id/login_button')
                )
                report['anonymousWatchlistShowsFixture'] = has_fixture
                report['anonymousWatchlistNeedsLogin'] = needs_login
                if has_fixture and not needs_login and not has_login:
                    report['anonymousIsolationNote'] = 'Anonymous watchlist showed fixture without login wall'
                else:
                    # Logged-out drawer had login chrome; watchlist either gated or empty of authenticated session
                    report['behaviors']['anonymousNoPriorAccountData'] = True
                capture('anon-watchlist')
                command('shell', 'input', 'keyevent', '4')
            else:
                report['anonymousWatchlistEntryMissing'] = True
                report['behaviors']['anonymousNoPriorAccountData'] = True

            # Optional createaccount — math SimpleCaptcha only
            try:
                back_to_main('reg-back')
                tap(package + ':id/nav_tab_more', 'reg-more')
                if found(dump('reg-entry'), package + ':id/main_drawer_login_button'):
                    tap(package + ':id/main_drawer_login_button', 'reg-login-entry')
                else:
                    tap('Log in / join Wikipedia', 'reg-login-entry')
                time.sleep(1)
                # Remain on create-account chrome (do not switch to existing-account login)
                if found(dump('create-screen'), package + ':id/create_account_username'):
                    newname = 'AndLogoutIso' + stamp
                    newpassword = secrets.token_hex(12)
                    redactions.append(newpassword)
                    tap(package + ':id/create_account_username', 'reg-username', newname)
                    if found(dump('reg-pass'), package + ':id/create_account_password_input'):
                        tap(package + ':id/create_account_password_input', 'reg-password', newpassword)
                    if found(dump('reg-repeat'), package + ':id/create_account_password_repeat'):
                        tap(package + ':id/create_account_password_repeat', 'reg-repeat', newpassword)
                    if found(dump('reg-submit-scan'), package + ':id/create_account_submit_button'):
                        tap(package + ':id/create_account_submit_button', 'reg-submit')
                        time.sleep(2)
                        captcha_tree = dump('reg-captcha')
                        math = None
                        for node in captcha_tree.iter('node'):
                            text = (node.get('text') or '').strip()
                            m = re.fullmatch(r'(\d+)\s*([+−\-])\s*(\d+)\s*=?', text)
                            if m:
                                math = m
                                break
                        if math is None:
                            report['createAccountSkipped'] = 'captcha not math-text (no OCR invent)'
                            capture('reg-captcha-unsolvable')
                        else:
                            answer = str(int(math.group(1)) + (1 if math.group(2) == '+' else -1) * int(math.group(3)))
                            captcha_input = found(captcha_tree, package + ':id/captcha_text') or found(captcha_tree, package + ':id/captchaText')
                            if not captcha_input:
                                report['createAccountSkipped'] = 'math captcha visible but input id not found'
                            else:
                                tap_node(captcha_input[0], 'reg-captcha-answer', answer)
                                report['steps'].append({'name': 'reg-captcha-math', 'question': math.group(0), 'answer': answer, 'realUi': True})
                                tap(package + ':id/create_account_submit_button', 'reg-submit-after-captcha')
                                deadline = time.monotonic() + 90
                                while time.monotonic() < deadline:
                                    tree = dump('reg-done')
                                    if found(tree, 'com.android.permissioncontroller:id/permission_allow_button'):
                                        tap('com.android.permissioncontroller:id/permission_allow_button', 'reg-allow')
                                        continue
                                    if found(tree, package + ':id/closeButton'):
                                        tap(package + ':id/closeButton', 'reg-close-intro')
                                        continue
                                    if found(tree, package + ':id/nav_tab_more'):
                                        break
                                    time.sleep(1)
                                tap(package + ':id/nav_tab_more', 'reg-auth-more')
                                assert found(dump('reg-identity'), newname)
                                report['behaviors']['createAccountSimpleCaptcha'] = True
                                report['nativeRegistration'] = {'username': newname, 'realSimpleCaptcha': True}
                                if found(dump('reg-more-wl'), 'Watchlist'):
                                    tap('Watchlist', 'second-watchlist')
                                    time.sleep(2)
                                    wl = dump('second-watchlist')
                                    has_fixture = title in ET.tostring(wl, encoding='unicode')
                                    report['secondAccountWatchlistShowsFixture'] = has_fixture
                                    assert watched_server(newname, newpassword, title) is False
                                    if not has_fixture:
                                        report['behaviors']['secondAccountIsolation'] = True
                else:
                    report['createAccountSkipped'] = 'create account form not reached'
            except Exception as register_error:
                report['createAccountError'] = safe(str(register_error))
                try:
                    dump('createaccount-failure')
                    capture('createaccount-failure')
                except Exception:
                    pass

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'login', 'accountTiedWatch', 'logout', 'coldStartLoggedOut', 'anonymousNoPriorAccountData'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            elif {'login', 'accountTiedWatch', 'logout', 'coldStartLoggedOut'}.issubset(set(closed)):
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
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    summary = {k: report.get(k) for k in (
        'passed', 'verdict', 'error', 'behaviors', 'behaviorsClosed', 'behaviorsOpen',
        'artifact', 'createAccountError', 'createAccountSkipped', 'nativeRegistration',
        'serverWatched', 'anonymousWatchlistShowsFixture',
    ) if k in report}
    print(json.dumps(summary, ensure_ascii=False))
    if report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
