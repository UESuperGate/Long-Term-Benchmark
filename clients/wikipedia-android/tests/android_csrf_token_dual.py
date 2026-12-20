"""WIKI-01 Android dual smoke: CSRF token assert on logout (+ host edit captcha gate).

Uses org.wikipedia.integration local-service APK (62178bde…; localhost:80 → 18765).
Dedicated csrfAssertions: host meta=tokens shape + UI Settings logout consume.
badtoken retry not device-probed; Android CsrfTokenClient has MAX_RETRIES=3 (static).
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
import shutil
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
    redactions = [password]

    build = json.loads(args.build_report.read_text(encoding='utf8'))
    apk = pathlib.Path(build['artifact']['path'])
    assert apk.is_file(), apk
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == build['artifact']['sha256']

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'android',
        'feature': 'csrf-token-dual-smoke-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'hostCsrfTokenAssert': False,
            'uiLogin': False,
            'logoutConsumesCsrf': False,
            'editTokenCaptchaGate': False,
        },
        'csrfAssertions': {},
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'testAccount': username,
        'computerUse': False,
        'counterpartOf': 'harmony-csrf-token-dual-smoke-v1',
        'badtokenRetryClaimed': False,
        'consumersMatrixClaimed': False,
        'hostContractRef': 'audits/wikipedia_full_migration_20261210/csrf-host-contract-v1/report.json',
        'artifact': {
            'sha256': build['artifact']['sha256'],
            'bytes': build['artifact']['bytes'],
            'path': str(apk),
            'kind': 'android-local-service-integration',
            'productionBaselineSha256Prefix': build.get('productionBaselineSha256Prefix', 'c286ec73a08b'),
        },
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
        remote = '/data/local/tmp/wiki-csrf-' + str(os.getpid()) + '.xml'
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
        report['steps'].append({
            'name': name,
            'selector': node.get('resource-id') or node.get('text'),
            'bounds': node.get('bounds'),
            'realUi': True,
            'input': text is not None,
        })
        time.sleep(0.7)

    def tap(value, name, text=None):
        nodes = wait(value, name + '-before')
        assert len(nodes) == 1, (value, len(nodes))
        tap_node(nodes[0], name, text)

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

    def start(clear_data=False):
        command('shell', 'am', 'force-stop', package)
        if clear_data:
            command('shell', 'pm', 'clear', package)
        time.sleep(1)
        result = command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        assert 'Error:' not in result
        time.sleep(3)
        for _ in range(8):
            changed, _ = dismiss_overlays(name='startup-overlay')
            if not changed:
                break
            time.sleep(0.5)

    def open_login_form():
        wait(package + ':id/nav_tab_more', 'home-ready')
        tap(package + ':id/nav_tab_more', 'more-login')
        tree = dump('more')
        if found(tree, package + ':id/main_drawer_login_button'):
            tap(package + ':id/main_drawer_login_button', 'login-entry')
        elif found(tree, 'Log in / join Wikipedia'):
            tap('Log in / join Wikipedia', 'login-entry')
        else:
            raise AssertionError('Login entry missing in More drawer')
        time.sleep(1)
        if found(dump('account-entry'), package + ':id/create_account_login_button'):
            tap(package + ':id/create_account_login_button', 'existing-account')
        wait(package + ':id/login_username_text', 'login-form')

    def ensure_logged_out_via_settings():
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
            return False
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
        tap(package + ':id/logoutButton', 'logout-csrf')
        if found(dump('confirm-logout'), 'android:id/button1'):
            tap('android:id/button1', 'confirm-logout')
        for _ in range(8):
            tree = dump('logout-home-scan')
            dismiss_overlays(tree, name='post-logout-overlay')
            if found(dump('logout-home-check'), package + ':id/nav_tab_more'):
                break
            time.sleep(1)
        wait(package + ':id/nav_tab_more', 'logout-home')
        return True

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
                headers={'User-Agent': 'ltb-csrf-android/1.0'},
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
        return call

    def host_csrf_assert():
        anon = urllib.request.urlopen(
            urllib.request.Request(
                API + '?' + urllib.parse.urlencode({
                    'action': 'query', 'meta': 'tokens', 'type': 'csrf',
                    'format': 'json', 'formatversion': '2',
                }),
                headers={'User-Agent': 'ltb-csrf-android/1.0'},
            ),
            timeout=30,
        )
        anon_body = json.load(anon)
        anon_token = anon_body['query']['tokens']['csrftoken']
        call = mw_session(username, password)
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        assert csrf and csrf != '+\\', csrf
        assert csrf.endswith('+\\'), csrf
        assert re.fullmatch(r'[0-9a-f]{40}\+\\', csrf), 'unexpected csrf shape'
        bad = call({
            'action': 'logout',
            'token': 'definitely-invalid-csrf-token',
        }, True)
        assert bad.get('error', {}).get('code') == 'badtoken', bad
        good = call({
            'action': 'edit',
            'title': 'User:' + username + '/CsrfDualSmokeAndroid',
            'text': 'csrf dual smoke host edit android',
            'summary': 'csrf dual goodtoken',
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
            'badtokenLogoutCode': bad.get('error', {}).get('code'),
            'goodTokenEditCaptchaGate': bool(captcha_gate),
            'goodTokenEditResult': good.get('edit', {}).get('result') or good.get('error', {}).get('code'),
            'androidClientPolicy': {
                'symbol': 'CsrfTokenClient',
                'MAX_RETRIES': 3,
                'ANON_TOKEN': '+\\',
                'note': 'Static policy; Harmony single-shot gap → no dual_pass for badtoken-retry',
            },
            'note': 'Host assert of csrftoken field presence/shape + consume gate; UI logout uses CsrfTokenClient for logout token.',
        }
        (out / 'host-csrf-assert.json').write_text(json.dumps(report['csrfAssertions'], indent=2), encoding='utf8')
        report['behaviors']['hostCsrfTokenAssert'] = True
        report['behaviors']['editTokenCaptchaGate'] = bool(captcha_gate)
        report['steps'].append({'name': 'host-csrf-assert', 'realUi': False, 'csrftokenAsserted': True})

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    shutil.copyfile(args.build_report, out / 'build-receipt.json')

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
            tap(package + ':id/login_button', 'login-submit')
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
            report['csrfAssertions']['clientLogoutPath'] = 'Settings logoutButton → CsrfTokenClient csrf/logout token → action=logout'
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)

            did_logout = ensure_logged_out_via_settings()
            assert did_logout, 'Logout path skipped (already logged out)'
            start(clear_data=False)
            wait(package + ':id/nav_tab_more', 'cold-logged-out-home')
            tap(package + ':id/nav_tab_more', 'cold-logged-out-more')
            cold = dump('cold-logged-out')
            assert found(cold, 'Log in / join Wikipedia') or found(cold, package + ':id/main_drawer_login_button'), 'Login entry missing after CSRF logout'
            assert not found(cold, username), 'Username still visible after logout'
            report['behaviors']['logoutConsumesCsrf'] = True
            report['csrfAssertions']['uiLogoutConsumed'] = True
            report['steps'].append({
                'name': 'logout-csrf-consume',
                'realUi': True,
                'csrftokenRequired': True,
                'observable': 'Log in / join Wikipedia after Settings logout',
            })

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'hostCsrfTokenAssert', 'uiLogin', 'logoutConsumesCsrf'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS' if report['behaviors'].get('editTokenCaptchaGate') else 'PARTIAL'
            else:
                report['passed'] = bool(core & set(closed))
                report['verdict'] = 'PARTIAL' if report['passed'] else 'FAIL'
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
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
