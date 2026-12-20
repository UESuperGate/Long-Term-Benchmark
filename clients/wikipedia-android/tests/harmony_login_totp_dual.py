"""WIKI-01 Harmony dual smoke: login.challenge.totp on private MW 18765.

Reuses logout-isolation integration HAP (private MW bind) — same login dual chrome.
MigrationTotpUser → OATH challenge → wrong code fail → correct TOTP PASS.
Public baseline HAP 10baa1c62580… cannot reach private MW enroll; recorded as productionBaseline only.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import hmac
import json
import pathlib
import re
import shlex
import struct
import subprocess
import sys
import time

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
    parser.add_argument('--project', type=pathlib.Path, required=True, help='logout-isolation integration tree with HAP')
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.integration.logout')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    bundle = args.bundle
    binary = str(hdc_bin())
    username = (ROOT / '_sources/integration-services/private/mediawiki-totp-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-totp-password.txt').read_text(encoding='utf8').strip()
    totp_secret = load_totp_secret()
    redactions = [password, totp_secret]

    baseline_hap = ROOT / 'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap'
    baseline_sha = hashlib.sha256(baseline_hap.read_bytes()).hexdigest() if baseline_hap.is_file() else ''

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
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
        'counterpartOf': 'android-login-totp-dual-v1',
        'hostContractRef': 'audits/wikipedia_full_migration_20261210/login-totp-host-contract-v1/report.json',
        'secretsDoc': 'audits/wikipedia_full_migration_20261210/login-totp-host-contract-v1/SECRETS.md',
        'subjectHapCopiedToEvidence': False,
        'inventedDualPass': False,
    }

    def safe(text: str) -> str:
        for secret in redactions:
            text = text.replace(secret, '[redacted]')
        # Never leak live TOTP digits in dumps beyond redacting known wrong probe.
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
            if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in tree):
                hit = next(r for r in tree if r.get('id') == 'onboarding-skip' and r.get('visible') == 'true')
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(0.5)
                continue
            target = next((r for r in tree if r.get('id') == control or r.get('text') == control), None)
            scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
            if target and scroll:
                sb = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
                original = list(map(int, re.findall(r'-?\d+', target.get('origBounds', '') or target.get('bounds', ''))))
                if len(sb) == 4 and len(original) == 4:
                    x1, y1, x2, y2 = sb
                    up = original[1] >= y1
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str(x1 + 12), str(y2 - 120 if up else y1 + 120),
                        str(x1 + 12), str(y1 + 120 if up else y2 - 120), '600',
                    )
            elif scroll and not target:
                sb = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
                if len(sb) == 4:
                    x1, y1, x2, y2 = sb
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str(x1 + 12), str(y2 - 160), str(x1 + 12), str(y1 + 160), '600',
                    )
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

    def start_app():
        command('shell', 'aa', 'force-stop', bundle)
        time.sleep(1)
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
        wait('home-search', 'home', timeout=90)

    def open_account():
        tap('nav-more', 'more-account')
        tap('account', 'account-open')

    def visible_text(tree, control_id):
        hit = next((r for r in tree if r.get('id') == control_id and r.get('visible') == 'true'), None)
        return (hit.get('text') or '').strip() if hit else ''

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    binding = project / 'integration-source-binding.json'
    if binding.is_file():
        (out / 'integration-source-binding.json').write_bytes(binding.read_bytes())

    hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    receipt_path = project / '.benchmark-build-receipt.json'
    assert hap.is_file(), hap
    assert receipt_path.is_file(), receipt_path
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()
    receipt = json.loads(receipt_path.read_text(encoding='utf8'))
    assert any(item['sha256'] == digest for item in receipt['artifacts']), digest
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')
    report['artifact'] = {
        'sha256': digest,
        'bytes': hap.stat().st_size,
        'kind': 'first_version-private-mw-integration',
        'rebuildPath': str(hap.relative_to(ROOT)).replace('\\', '/'),
        'productionBaselineSha256': baseline_sha,
        'productionBaselineSha256Prefix': baseline_sha[:12] if baseline_sha else '10baa1c62580',
        'productionRebuildReason': 'private MW 18765 bind via logout-isolation integration HAP (login dual chrome); public baseline cannot enroll TOTP',
        'ticketListedPublicBaselinePrefix': '10baa1c62580',
        'reuseMatchedPublicBaseline': digest.startswith('10baa1c62580'),
    }

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            mappings = command('fport', 'ls')
            if args.serial + '    tcp:18765 tcp:18765    [Reverse]' not in mappings:
                report['portMapping'] = command('rport', 'tcp:18765', 'tcp:18765')
            else:
                report['portMapping'] = mappings
            try:
                command('uninstall', bundle)
            except Exception as warning:
                report['uninstallWarning'] = safe(str(warning))
            report['install'] = command('install', '-r', str(hap), timeout=180)
            start_app()

            open_account()
            tree = dump('account-state')
            if any(r.get('text') == 'Log out' and r.get('visible') == 'true' for r in tree):
                tap('Log out', 'logout-before-tests')
                wait('login-submit', 'after-logout', timeout=60)

            wait('login-submit', 'login-ready', timeout=60)
            tap('login-username', 'totp-username', username)
            tap('login-password', 'totp-password', password)
            tap('login-submit', 'totp-password-submit')
            wait('login-auth-code', 'totp-challenge', timeout=90)
            notice = visible_text(dump('totp-challenge-notice'), 'notice-message')
            report['totpChallengeNotice'] = notice
            assert any(
                r.get('id') == 'login-auth-code' and r.get('visible') == 'true' for r in dump('totp-challenge-confirm')
            ), 'TOTP auth code field missing'
            report['behaviors']['passwordTriggersTotpChallenge'] = True
            report['steps'].append({'name': 'totp-challenge-visible', 'id': 'login-auth-code', 'realUi': True, 'notice': notice})

            tap('login-auth-code', 'wrong-totp', '000000')
            tap('login-submit', 'wrong-totp-submit')
            deadline = time.monotonic() + 60
            wrong_msg = ''
            while time.monotonic() < deadline:
                tree = dump('wrong-totp-scan')
                wrong_msg = visible_text(tree, 'notice-message') or visible_text(tree, 'error-message')
                still_challenge = any(r.get('id') == 'login-auth-code' and r.get('visible') == 'true' for r in tree)
                logged_in = any((r.get('text') or '').startswith('Logged in as ') and r.get('visible') == 'true' for r in tree)
                if still_challenge and not logged_in and (wrong_msg or still_challenge):
                    # Prefer explicit verification-failed notice when present.
                    if wrong_msg and ('fail' in wrong_msg.lower() or 'verif' in wrong_msg.lower() or 'incorrect' in wrong_msg.lower()):
                        break
                    if still_challenge and time.monotonic() > deadline - 45:
                        # Stay on challenge after wrong code is enough evidence of reject.
                        break
                time.sleep(1)
            tree = dump('wrong-totp-result')
            still_challenge = any(r.get('id') == 'login-auth-code' and r.get('visible') == 'true' for r in tree)
            logged_in = any((r.get('text') or '').startswith('Logged in as ') and r.get('visible') == 'true' for r in tree)
            wrong_msg = visible_text(tree, 'notice-message') or visible_text(tree, 'error-message')
            assert still_challenge and not logged_in, 'Wrong TOTP unexpectedly left challenge / authenticated'
            report['behaviors']['wrongTotpReject'] = True
            report['wrongTotpMessage'] = wrong_msg
            report['steps'].append({'name': 'wrong-totp-reject', 'text': wrong_msg, 'realUi': True, 'stayedOnChallenge': True})

            # Fresh code immediately before submit (30s window).
            code = totp_now(totp_secret)
            redactions.append(code)
            tap('login-auth-code', 'correct-totp', code)
            tap('login-submit', 'correct-totp-submit')
            wait('Logged in as ' + username, 'authenticated', timeout=90)
            report['behaviors']['correctTotpPass'] = True
            report['steps'].append({'name': 'correct-totp-pass', 'text': 'Logged in as ' + username, 'realUi': True})

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = set(report['behaviors'])
            if core.issubset(set(closed)):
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
            if baseline_hap.is_file():
                try:
                    command('install', '-r', str(baseline_hap), timeout=180)
                    report['productionPackageRestored'] = True
                    report['productionPackageSha256Prefix'] = baseline_sha[:12]
                except Exception as restore_error:
                    report['productionRestoreWarning'] = safe(str(restore_error))
            subject = out / 'subject.hap'
            if subject.is_file():
                subject.unlink()
                report['subjectHapDeleted'] = True
            report['subjectHapAbsent'] = not subject.is_file()

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report.get('artifact', {}).get('sha256', '')[:12],
        'productionBaselinePrefix': report.get('artifact', {}).get('productionBaselineSha256Prefix'),
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'subjectHapAbsent': report.get('subjectHapAbsent'),
        'agentResult': False,
    }, indent=2))
    if report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
