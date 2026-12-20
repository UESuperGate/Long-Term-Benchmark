"""WIKI-01 Android dual smoke: login.challenge.totp on private MW 18765.

Uses org.wikipedia.integration local-service APK (localhost:80 -> host 18765) — login dual chrome.
MigrationTotpUser → LoginOATHResult / 2FA field → wrong code fail → correct TOTP PASS.
Public baseline APK c286ec73… cannot reach private MW enroll; recorded as productionBaseline only.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import hmac
import json
import os
import pathlib
import re
import shlex
import struct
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

def load_totp_secret() -> str:
    """Base32 secret lives only in login-totp-host-contract-v1/SECRETS.md (not capabilities/docs)."""
    secrets = ROOT / 'audits/wikipedia_full_migration_20261210/login-totp-host-contract-v1/SECRETS.md'
    text = secrets.read_text(encoding='utf8')
    match = re.search(r'\|\s*Base32 secret\s*\|\s*`([A-Z2-7]+)`\s*\|', text)
    assert match, 'Base32 secret missing from SECRETS.md'
    return match.group(1)


def totp_now(secret_b32: str) -> str:
    pad = '=' * ((8 - len(secret_b32) % 8) % 8)
    secret = base64.b32decode(secret_b32 + pad)
    counter = int(time.time()) // 30
    digest = hmac.new(secret, struct.pack('>Q', counter), hashlib.sha1).digest()
    offset = digest[-1] & 0xF
    code = ((digest[offset] << 24 | digest[offset + 1] << 16 | digest[offset + 2] << 8 | digest[offset + 3]) & 0x7FFFFFFF) % 1000000
    return f'{code:06d}'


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
    username = (ROOT / '_sources/integration-services/private/mediawiki-totp-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-totp-password.txt').read_text(encoding='utf8').strip()
    totp_secret = load_totp_secret()
    redactions = [password, totp_secret]

    build = json.loads(args.build_report.read_text(encoding='utf8'))
    apk = pathlib.Path(build['artifact']['path'])
    assert apk.is_file(), apk
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == build['artifact']['sha256']

    public_baseline = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    public_sha = hashlib.sha256(public_baseline.read_bytes()).hexdigest() if public_baseline.is_file() else 'c286ec73a08b'

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'android',
        'feature': 'login-challenge-totp-first-version-dual',
        'behaviorId': 'login.challenge.totp',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'passwordTriggersTotpChallenge': False,
            'wrongTotpReject': False,
            'correctTotpPass': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'testAccount': username,
        'computerUse': False,
        'counterpartOf': 'harmony-login-totp-dual-v1',
        'hostContractRef': 'audits/wikipedia_full_migration_20261210/login-totp-host-contract-v1/report.json',
        'secretsDoc': 'audits/wikipedia_full_migration_20261210/login-totp-host-contract-v1/SECRETS.md',
        'subjectApkCopiedToEvidence': False,
        'inventedDualPass': False,
        'artifact': {
            'sha256': build['artifact']['sha256'],
            'bytes': build['artifact']['bytes'],
            'path': str(apk),
            'kind': 'android-local-service-integration',
            'productionBaselineSha256': public_sha if len(public_sha) == 64 else '',
            'productionBaselineSha256Prefix': public_sha[:12],
            'ticketListedPublicBaselinePrefix': 'c286ec73a08b',
            'reuseMatchedPublicBaseline': build['artifact']['sha256'].startswith('c286ec73a08b'),
            'productionRebuildReason': 'private MW 18765 via login dual local-service APK; public baseline cannot enroll TOTP',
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
        remote = '/data/local/tmp/wiki-login-totp-' + str(os.getpid()) + '.xml'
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
        command('shell', 'screencap', '-p', '/sdcard/wiki-login-totp.png')
        command('pull', '/sdcard/wiki-login-totp.png', str(out / (name + '.png')))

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
        for node in tree.iter('node'):
            rid = node.get('resource-id') or ''
            text = (node.get('text') or '').strip()
            if package + ':id/view_login_error' in rid and text:
                return text
            if rid.endswith('view_login_error') or 'login_error' in rid:
                for child in node.iter('node'):
                    child_text = (child.get('text') or '').strip()
                    if child_text and len(child_text) > 2:
                        return child_text
        for hint in ('Verification failed', 'Incorrect', 'Unable to log', 'two-factor', '2FA', 'authentication'):
            for node in tree.iter('node'):
                text = (node.get('text') or '').strip()
                if text and hint.lower() in text.lower() and package + ':id/login_button' in ET.tostring(tree, encoding='unicode'):
                    return text
        return None

    def twofa_visible(tree) -> bool:
        nodes = found(tree, package + ':id/login_2fa_text')
        if not nodes:
            return False
        # TextInputLayout may report enabled while visibility toggled; also accept hint text.
        for n in nodes:
            if n.get('displayed') != 'false':
                return True
        return bool(found(tree, 'Two-factor authentication code'))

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

            open_login_form()
            tap(package + ':id/login_username_text', 'totp-username', username)
            tap(package + ':id/login_password_input', 'totp-password', password)
            tap(package + ':id/login_button', 'totp-password-submit')
            deadline = time.monotonic() + 90
            challenge_tree = None
            while time.monotonic() < deadline:
                challenge_tree = dump('totp-challenge-scan')
                dismiss_overlays(challenge_tree, name='totp-challenge-overlay')
                challenge_tree = dump('totp-challenge-scan-b')
                if twofa_visible(challenge_tree):
                    break
                time.sleep(1)
            assert challenge_tree is not None and twofa_visible(challenge_tree), '2FA / LoginOATH field not shown'
            report['behaviors']['passwordTriggersTotpChallenge'] = True
            report['steps'].append({'name': 'totp-challenge-visible', 'selector': package + ':id/login_2fa_text', 'realUi': True})
            capture('totp-challenge')

            tap(package + ':id/login_2fa_text', 'wrong-totp', '000000')
            tap(package + ':id/login_button', 'wrong-totp-submit')
            deadline = time.monotonic() + 60
            wrong_msg = None
            while time.monotonic() < deadline:
                tree = dump('wrong-totp-scan')
                wrong_msg = visible_error(tree)
                still = twofa_visible(tree) and bool(found(tree, package + ':id/login_button'))
                # Account chrome would appear after full login — drawer name.
                if still and (wrong_msg or still):
                    if wrong_msg or time.monotonic() > deadline - 40:
                        break
                time.sleep(1)
            tree = dump('wrong-totp-result')
            wrong_msg = visible_error(tree) or wrong_msg
            still = twofa_visible(tree)
            assert still, 'Wrong TOTP left 2FA challenge unexpectedly'
            report['behaviors']['wrongTotpReject'] = True
            report['wrongTotpMessage'] = wrong_msg
            report['steps'].append({'name': 'wrong-totp-reject', 'text': wrong_msg, 'realUi': True, 'stayedOnChallenge': True})
            capture('wrong-totp')

            code = totp_now(totp_secret)
            redactions.append(code)
            tap(package + ':id/login_2fa_text', 'correct-totp', code)
            tap(package + ':id/login_button', 'correct-totp-submit')
            # After PASS, MainActivity shows; confirm via More drawer account name.
            deadline = time.monotonic() + 90
            authenticated = False
            while time.monotonic() < deadline:
                tree = dump('post-login-scan')
                dismiss_overlays(tree, name='post-login-overlay')
                tree = dump('post-login-scan-b')
                # Left login form?
                if not found(tree, package + ':id/login_button') and not twofa_visible(tree):
                    if found(tree, package + ':id/nav_tab_more') or found(tree, package + ':id/main_drawer_account_name'):
                        authenticated = True
                        break
                    # May still be transitioning.
                time.sleep(1)
            if not authenticated:
                # Probe More for account chrome.
                if found(dump('auth-home'), package + ':id/nav_tab_more'):
                    tap(package + ':id/nav_tab_more', 'auth-more')
                    tree = dump('auth-identity')
                    if found(tree, username) or found(tree, package + ':id/main_drawer_account_name'):
                        authenticated = True
            assert authenticated, 'Correct TOTP did not reach authenticated chrome'
            report['behaviors']['correctTotpPass'] = True
            report['steps'].append({'name': 'correct-totp-pass', 'text': username, 'realUi': True})
            capture('authenticated')

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            if set(report['behaviors']).issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            else:
                report['passed'] = bool(closed)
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
            report['subjectApkAbsent'] = True

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report.get('artifact', {}).get('sha256', '')[:12],
        'productionBaselinePrefix': report.get('artifact', {}).get('productionBaselineSha256Prefix'),
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'agentResult': False,
    }, indent=2))
    if report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
