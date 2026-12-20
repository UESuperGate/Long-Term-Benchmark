"""WIKI-01 Android createaccount password-mismatch dual counterpart (`createaccount.validate.password-mismatch`).

Public/offline Wikipedia prodDebug APK on Android emulator. Opens More -> Log in / join Wikipedia,
fills username + mismatched password/repeat, taps submit, asserts client-side password-mismatch
error is shown and no account is created, then uninstalls cleanly.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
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
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'createaccount-password-mismatch-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'createAccountFormVisible': False,
            'passwordMismatchBlocked': False,
            'noAccountCreated': True,
        },
        'mismatchErrorTexts': [],
        'passed': False,
        'publicWikipedia': True,
        'counterpartOf': 'harmony-account-integration-v4',
        'subjectApkCopiedToEvidence': False,
        'artifact': {
            'sha256': digest,
            'bytes': apk.stat().st_size,
            'kind': 'upstream-prodDebug-r50566',
            'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
            'reuseMatchedBaseline': digest.startswith('c286ec73a08b'),
        },
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())

    def command(*values, timeout=60):
        argv = [adb, '-s', args.serial, *values] if values[0] != 'shell' else [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-mismatch-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                command('shell', 'uiautomator', 'dump', remote)
                raw = command('shell', 'cat', remote)
                tree = ET.fromstring(raw)
                (out / (name + '.xml')).write_text(raw, encoding='utf8')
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

    def tap_node(node, name, text=None):
        if text is not None:
            editable = {'android.widget.EditText', 'android.widget.AutoCompleteTextView', 'android.widget.MultiAutoCompleteTextView'}
            inputs = [node] if node.get('class') in editable else [n for n in node.iter('node') if n.get('class') in editable]
            assert len(inputs) == 1, (node.get('resource-id'), len(inputs))
            node = inputs[0]
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds')))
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

    def wait(value, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            items = found(tree, value)
            if items:
                return items
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap(value, name, text=None):
        nodes = wait(value, name + '-before')
        tap_node(nodes[0], name, text)

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(apk), timeout=180)
            command('shell', 'pm', 'clear', package)
            command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
            time.sleep(3)
            for _ in range(6):
                tree = dump('startup')
                skip = (
                    found(tree, package + ':id/fragment_onboarding_skip_button')
                    or found(tree, package + ':id/closeButton')
                    or found(tree, 'Skip')
                )
                if skip:
                    tap_node(skip[0], 'dismiss-startup')
                    time.sleep(0.5)
                else:
                    break

            tap(package + ':id/nav_tab_more', 'more')
            tree = dump('more-drawer')
            if found(tree, package + ':id/main_drawer_login_button'):
                tap(package + ':id/main_drawer_login_button', 'login-entry')
            else:
                tap('Log in / join Wikipedia', 'login-entry')

            wait(package + ':id/create_account_username', 'create-form', timeout=60)
            report['behaviors']['createAccountFormVisible'] = True

            tap(package + ':id/create_account_username', 'username', 'MismatchCheck991')
            tap(package + ':id/create_account_password_input', 'password', 'AlphaPass123!')
            tap(package + ':id/create_account_password_repeat', 'repeat', 'BetaPass456!')
            tap(package + ':id/create_account_submit_button', 'submit-mismatch')
            time.sleep(1.0)

            after = dump('after-mismatch-submit')
            mismatch_hits = [
                (n.get('text') or '').strip()
                for n in after.iter('node')
                if 'match' in (n.get('text') or '').lower() and (n.get('text') or '').strip()
            ]
            report['mismatchErrorTexts'] = list(dict.fromkeys(mismatch_hits))
            assert mismatch_hits, 'Expected password mismatch error message'
            # Still on CreateAccountActivity (submit button still present, no account created).
            assert found(after, package + ':id/create_account_submit_button'), 'Unexpectedly left create account form'
            report['behaviors']['passwordMismatchBlocked'] = True
            report['behaviors']['noAccountCreated'] = True
            report['passed'] = True
            report['verdict'] = 'PASS'
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            try:
                command('shell', 'am', 'force-stop', package)
            except Exception:
                pass
            try:
                command('uninstall', package)
                report['cleanupUninstalled'] = True
            except Exception as cleanup_error:
                report['cleanupUninstallWarning'] = str(cleanup_error)
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'behaviors': report['behaviors'], 'mismatchErrorTexts': report['mismatchErrorTexts']}, indent=2))


if __name__ == '__main__':
    main()
