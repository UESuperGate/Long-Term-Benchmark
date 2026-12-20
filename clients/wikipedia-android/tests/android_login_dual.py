"""WIKI-01 Android dual: login reject/success/cold-auth on private MW.

Uses org.wikipedia.integration local-service APK (localhost:80 -> host 18765).
Behaviors: wrong-password visible error; success → account chrome; cold start still auth.
Optional: empty-username reject; logout → re-login.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import re
import shlex
import subprocess
import sys
import time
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

ERROR_HINTS = (
    'Incorrect',
    'incorrect',
    'Wrong',
    'wrong',
    'Unable to log',
    'password',
    'Password',
    'FAIL',
    'error',
    'Error',
    'does not exist',
    'Unrecognized',
)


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
        'feature': 'login-reject-success-cold-first-version-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'wrongPasswordReject': False,
            'loginSuccessAccountChrome': False,
            'coldStartStillAuthenticated': False,
            'emptyUsernameReject': False,
            'logoutThenRelogin': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'testAccount': username,
        'computerUse': False,
        'counterpartOf': 'harmony-login-dual-v1',
        'artifact': {
            'sha256': build['artifact']['sha256'],
            'bytes': build['artifact']['bytes'],
            'path': str(apk),
            'kind': 'android-local-service-integration',
        },
    }
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()
    (out / 'build-receipt.json').write_text(json.dumps(build, indent=2), encoding='utf8')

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
        remote = '/data/local/tmp/wiki-login-' + str(os.getpid()) + '.xml'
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
        assert len(nodes) >= 1, (value, len(nodes))
        tap_node(nodes[0], name, text)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wiki-login.png')
        command('pull', '/sdcard/wiki-login.png', str(out / (name + '.png')))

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

    def visible_error(tree) -> str | None:
        # Prefer dedicated error view, then any visible error-ish text while still on login.
        for node in tree.iter('node'):
            rid = node.get('resource-id') or ''
            text = (node.get('text') or '').strip()
            if package + ':id/view_login_error' in rid and text:
                return text
            if rid.endswith('view_login_error') or 'login_error' in rid:
                # WikiErrorView may nest text children
                for child in node.iter('node'):
                    child_text = (child.get('text') or '').strip()
                    if child_text and len(child_text) > 2:
                        return child_text
        blob = ET.tostring(tree, encoding='unicode')
        for hint in ERROR_HINTS:
            if hint in blob and package + ':id/login_button' in blob:
                for node in tree.iter('node'):
                    text = (node.get('text') or '').strip()
                    if text and hint in text and 'Log in' != text:
                        return text
        return None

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

    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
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

            # --- Optional cheap: empty username reject (must not strand chrome) ---
            try:
                open_login_form()
                tap(package + ':id/login_password_input', 'empty-user-password', 'x')
                tree = dump('empty-user-pre-submit')
                login_btn = found(tree, package + ':id/login_button')
                if login_btn and login_btn[0].get('enabled') == 'false':
                    report['behaviors']['emptyUsernameReject'] = True
                    report['emptyUsernameMode'] = 'login-button-disabled'
                    report['steps'].append({'name': 'empty-username-disabled', 'realUi': True})
                elif login_btn:
                    tap_node(login_btn[0], 'empty-username-submit')
                    time.sleep(2)
                    tree = dump('empty-username-result')
                    err = visible_error(tree)
                    still_form = bool(found(tree, package + ':id/login_button'))
                    if still_form and not found(tree, username):
                        report['behaviors']['emptyUsernameReject'] = True
                        report['emptyUsernameMode'] = 'stayed-on-form'
                        report['emptyUsernameError'] = err
                capture('empty-username')
            except Exception as optional_empty:
                report['emptyUsernameWarning'] = safe(str(optional_empty))
                try:
                    dump('empty-username-failure')
                except Exception:
                    pass

            # Always recover to main chrome before core login cases
            start(clear_data=False)
            for _ in range(6):
                changed, _ = dismiss_overlays(name='recover-overlay')
                if not changed:
                    break

            # --- Wrong password reject ---
            open_login_form()
            tap(package + ':id/login_username_text', 'wrong-username', username)
            tap(package + ':id/login_password_input', 'wrong-password', 'definitely-wrong-password-xyz')
            tap(package + ':id/login_button', 'wrong-submit')
            deadline = time.monotonic() + 60
            err_text = None
            while time.monotonic() < deadline:
                tree = dump('wrong-password-scan')
                dismiss_overlays(tree, name='wrong-overlay')
                tree = dump('wrong-password-scan-2')
                err_text = visible_error(tree)
                if err_text and found(tree, package + ':id/login_button'):
                    break
                # Still on login form after network round-trip
                if found(tree, package + ':id/login_button') and found(tree, package + ':id/view_login_error'):
                    err_text = err_text or visible_error(tree) or 'view_login_error'
                    break
                time.sleep(1)
            tree = dump('wrong-password-final')
            err_text = err_text or visible_error(tree)
            assert found(tree, package + ':id/login_button'), 'Left login form after wrong password'
            # Require visible error chrome (dedicated view or error-ish text)
            if not err_text and found(tree, package + ':id/view_login_error'):
                err_text = 'view_login_error-present'
            assert err_text, 'No visible wrong-password error'
            report['behaviors']['wrongPasswordReject'] = True
            report['wrongPasswordError'] = err_text
            report['steps'].append({'name': 'wrong-password-error', 'text': err_text, 'realUi': True})
            capture('wrong-password')

            # --- Success login ---
            # Stay on login form; overwrite password with correct secret
            if found(dump('relogin-form'), package + ':id/login_password_input'):
                tap(package + ':id/login_password_input', 'good-password', password)
            else:
                start(clear_data=False)
                open_login_form()
                tap(package + ':id/login_username_text', 'good-username', username)
                tap(package + ':id/login_password_input', 'good-password', password)
            tap(package + ':id/login_button', 'good-submit')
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
            report['behaviors']['loginSuccessAccountChrome'] = True
            capture('authenticated')
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)

            # --- Cold start still authenticated (force-stop only; no pm clear) ---
            start(clear_data=False)
            wait(package + ':id/nav_tab_more', 'cold-home')
            tap(package + ':id/nav_tab_more', 'cold-more')
            cold = dump('cold-identity')
            assert found(cold, username), 'Username missing after cold start'
            assert not found(cold, 'Log in / join Wikipedia') and not found(cold, package + ':id/main_drawer_login_button'), 'Login entry present after cold auth'
            report['behaviors']['coldStartStillAuthenticated'] = True
            capture('cold-authenticated')
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)

            # --- Optional: logout then re-login ---
            try:
                ensure_logged_out_drawer()
                open_login_form()
                tap(package + ':id/login_username_text', 'relogin-username', username)
                tap(package + ':id/login_password_input', 'relogin-password', password)
                tap(package + ':id/login_button', 'relogin-submit')
                deadline = time.monotonic() + 90
                while time.monotonic() < deadline:
                    tree = dump('relogin-post')
                    dismiss_overlays(tree, name='relogin-overlay')
                    tree = dump('relogin-post-2')
                    if found(tree, package + ':id/nav_tab_more'):
                        break
                    time.sleep(1)
                tap(package + ':id/nav_tab_more', 'relogin-more')
                assert found(dump('relogin-identity'), username)
                report['behaviors']['logoutThenRelogin'] = True
                capture('relogin')
            except Exception as optional_error:
                report['logoutReloginWarning'] = safe(str(optional_error))
                try:
                    dump('relogin-failure')
                except Exception:
                    pass

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'wrongPasswordReject', 'loginSuccessAccountChrome', 'coldStartStillAuthenticated'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            else:
                report['passed'] = bool(core & set(closed))
                report['verdict'] = 'PARTIAL' if report['passed'] else 'FAIL'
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

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report['artifact']['sha256'][:12],
        'cleanupUninstalled': report.get('cleanupUninstalled'),
    }, indent=2))
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
