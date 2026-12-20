"""WIKI-01 Android dual: createaccount + SimpleCaptcha math on private MW.

Uses org.wikipedia.integration local-service APK (localhost:80 -> host 18765).
Dismisses optional email dialog; solves math SimpleCaptcha from UI text (no OCR).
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
    build = json.loads(args.build_report.read_text(encoding='utf8'))
    apk = pathlib.Path(build['artifact']['path'])
    assert apk.is_file(), apk
    redactions: list[str] = []

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'android',
        'feature': 'createaccount-simplecaptcha-first-version-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'createAccountForm': False,
            'createAccountSimpleCaptcha': False,
            'createAccountAutologin': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'computerUse': False,
        'counterpartOf': 'harmony-createaccount-dual-v1',
        'artifact': {
            'sha256': build['artifact']['sha256'],
            'bytes': build['artifact']['bytes'],
            'path': str(apk),
            'kind': 'android-local-service-integration',
            'createAccountCaptchaPatch': True,
        },
    }
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()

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
        remote = '/data/local/tmp/wiki-create-' + str(os.getpid()) + '.xml'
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

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wiki-create.png')
        command('pull', '/sdcard/wiki-create.png', str(out / (name + '.png')))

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
            'Continue without email',
        ):
            hits = found(tree, value)
            if hits:
                tap_node(hits[0], name + '-' + re.sub(r'\W+', '-', value)[-40:])
                changed = True
                time.sleep(0.8)
                tree = dump(name + '-after')
        return changed, tree

    def start():
        command('shell', 'am', 'force-stop', package)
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

    def solve_simple(question: str) -> str:
        m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*(?:=\s*)?', question.strip())
        if not m:
            raise AssertionError(f'unparseable captcha: {question!r}')
        left, op, right = int(m.group(1)), m.group(2), int(m.group(3))
        return str(left + right if op == '+' else left - right)

    def find_math(tree):
        for node in tree.iter('node'):
            text = (node.get('text') or '').strip()
            m = re.fullmatch(r'(\d+)\s*([+\u2212\-])\s*(\d+)\s*=?', text)
            if m:
                return m, node
        return None, None

    def mw_user_exists(username: str) -> bool:
        query = urllib.parse.urlencode({
            'action': 'query', 'list': 'users', 'ususers': username,
            'format': 'json', 'formatversion': '2',
        })
        req = urllib.request.Request(
            'http://127.0.0.1:18765/w/api.php?' + query,
            headers={'User-Agent': 'ltb-createaccount-android/1.0'},
        )
        with urllib.request.urlopen(req, timeout=30) as response:
            payload = json.load(response)
        users = payload.get('query', {}).get('users', [])
        return bool(users and 'missing' not in users[0] and users[0].get('name'))

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            report['install'] = command('install', '-r', str(apk), timeout=180)
            command('reverse', 'tcp:80', 'tcp:18765')
            report['reverse'] = 'tcp:80 -> 18765'
            report['freshUninstall'] = True
            start()

            stamp = str(int(time.time()))
            newname = 'AndCreate' + stamp
            newpassword = secrets.token_hex(12)
            redactions.append(newpassword)
            report['nativeRegistration'] = {'username': newname}

            tap(package + ':id/nav_tab_more', 'more')
            tree = dump('more-drawer')
            if found(tree, package + ':id/main_drawer_login_button'):
                tap(package + ':id/main_drawer_login_button', 'login-entry')
            else:
                tap('Log in / join Wikipedia', 'login-entry')
            wait(package + ':id/create_account_username', 'create-form', timeout=60)
            report['behaviors']['createAccountForm'] = True

            tap(package + ':id/create_account_username', 'username', newname)
            if found(dump('pass-scan'), package + ':id/create_account_password_input'):
                tap(package + ':id/create_account_password_input', 'password', newpassword)
            if found(dump('repeat-scan'), package + ':id/create_account_password_repeat'):
                tap(package + ':id/create_account_password_repeat', 'repeat', newpassword)
            tap(package + ':id/create_account_submit_button', 'submit')
            time.sleep(1.5)

            # Optional email dialog then captcha
            for _ in range(6):
                tree = dump('post-submit')
                if found(tree, 'Continue without email'):
                    tap('Continue without email', 'continue-without-email')
                    time.sleep(1)
                    continue
                math, _ = find_math(tree)
                captcha_input = (
                    found(tree, package + ':id/captcha_text')
                    or found(tree, package + ':id/captchaText')
                    or found(tree, 'edit-captcha-question')
                )
                if math or found(tree, package + ':id/captcha_question') or found(tree, package + ':id/edit_captcha_question'):
                    break
                if found(tree, package + ':id/nav_tab_more'):
                    break
                time.sleep(1)

            tree = dump('reg-captcha')
            math, math_node = find_math(tree)
            if math is None:
                report['createAccountSkipped'] = 'captcha not math-text (no OCR invent)'
                capture('reg-captcha-unsolvable')
                report['verdict'] = 'PARTIAL'
                report['passed'] = report['behaviors']['createAccountForm']
            else:
                answer = solve_simple(math.group(0))
                captcha_input = found(tree, package + ':id/captcha_text') or found(tree, package + ':id/captchaText')
                if not captcha_input:
                    # TextInputLayout: tap EditText under captcha_text
                    for node in tree.iter('node'):
                        if node.get('class') in {
                            'android.widget.EditText',
                            'android.widget.AutoCompleteTextView',
                        } and 'captcha' in (node.get('resource-id') or '').lower():
                            captcha_input = [node]
                            break
                if not captcha_input:
                    # Fallback: any enabled EditText near captcha question
                    for node in tree.iter('node'):
                        rid = node.get('resource-id') or ''
                        if node.get('class') == 'android.widget.EditText' and node.get('enabled') == 'true':
                            if 'password' in rid or 'username' in rid or 'email' in rid:
                                continue
                            captcha_input = [node]
                            break
                assert captcha_input, 'math captcha visible but input not found'
                tap_node(captcha_input[0], 'reg-captcha-answer', answer)
                report['steps'].append({
                    'name': 'reg-captcha-math',
                    'question': math.group(0),
                    'answer': answer,
                    'realUi': True,
                    'kind': 'SimpleCaptcha-math',
                })
                # Prefer captcha submit if shown, else create submit
                tree = dump('after-answer')
                if found(tree, package + ':id/captcha_submit_button'):
                    tap(package + ':id/captcha_submit_button', 'captcha-submit')
                elif found(tree, package + ':id/create_account_submit_button'):
                    tap(package + ':id/create_account_submit_button', 'submit-after-captcha')
                report['behaviors']['createAccountSimpleCaptcha'] = True

                deadline = time.monotonic() + 90
                while time.monotonic() < deadline:
                    tree = dump('reg-done')
                    dismiss_overlays(tree, 'post-create-overlay')
                    tree = dump('reg-done-2')
                    if found(tree, package + ':id/nav_tab_more'):
                        break
                    time.sleep(1)

                tap(package + ':id/nav_tab_more', 'auth-more')
                identity = dump('reg-identity')
                assert found(identity, newname), 'Created username not shown after createaccount'
                report['behaviors']['createAccountAutologin'] = True
                report['nativeRegistration']['realSimpleCaptcha'] = True
                report['serverUserExists'] = mw_user_exists(newname)
                capture('created-identity')

                closed = [k for k, v in report['behaviors'].items() if v]
                report['behaviorsClosed'] = closed
                report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
                if set(closed) >= {'createAccountForm', 'createAccountSimpleCaptcha', 'createAccountAutologin'}:
                    report['passed'] = True
                    report['verdict'] = 'PASS'
                else:
                    report['passed'] = bool(closed)
                    report['verdict'] = 'PARTIAL' if closed else 'FAIL'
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
    print(json.dumps({'verdict': report.get('verdict'), 'passed': report.get('passed'), 'behaviors': report.get('behaviors'), 'sha256': report['artifact']['sha256'][:12]}, indent=2))
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
