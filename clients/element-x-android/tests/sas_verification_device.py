"""Exercise a real Matrix self-verification between isolated native sessions."""
from __future__ import annotations

import argparse
from contextlib import ExitStack
import hashlib
import json
import re
import secrets
import shlex
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from sas_android_session import AndroidSasRequester


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--trusted', type=Path, required=True)
    parser.add_argument('--requester', type=Path)
    parser.add_argument('--android-requester', action='store_true')
    parser.add_argument('--android-isolated-device', action='store_true')
    parser.add_argument('--android-serial', default='emulator-5554')
    negative = parser.add_mutually_exclusive_group()
    negative.add_argument('--decline', action='store_true', help='Decline the incoming request before accepting')
    negative.add_argument('--mismatch', action='store_true', help='Reject the emoji comparison after accepting')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    args = parser.parse_args()
    if bool(args.requester) == args.android_requester:
        parser.error('select either an isolated Harmony requester package or the pinned Android requester')
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    user = 'ltb_sas_' + secrets.token_hex(5)
    password = secrets.token_hex(24)
    projects = {'trusted': args.trusted.resolve()}
    if args.requester:
        projects['requester'] = args.requester.resolve()
    android = AndroidSasRequester(ROOT, out, args.android_serial, password, args.android_isolated_device) if args.android_requester else None
    bundles = {role: 'io.element.x.harmony.integration.' + role for role in projects}
    report = {'passed': False, 'agentResult': False, 'platform': 'harmony', 'controlledService': False,
              'feature': 'matrix-sas-two-device-verification', 'artifacts': {}, 'checks': {},
              'scenario': 'decline' if args.decline else 'mismatch' if args.mismatch else 'match'}
    if android:
        report.update(platform='android-and-harmony', androidDual=False)
    installed: list[str] = []

    def safe(value):
        return value.replace(password, '[redacted]')

    def command(*items):
        values = ('shell', shlex.join(items[1:])) if items[0] == 'shell' else items
        result = subprocess.run([binary, '-t', args.serial, *values], capture_output=True,
                                encoding='utf-8', errors='replace', timeout=90)
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(safe(result.stdout + result.stderr))
        return result.stdout

    def walk(node):
        yield node['attributes']
        for child in node.get('children', []):
            yield from walk(child)

    def dump(label):
        result = command('shell', 'uitest', 'dumpLayout')
        file = re.search(r'/data/\S+\.json', result)
        if not file:
            raise RuntimeError('No Harmony UI hierarchy available')
        tree = json.loads(command('shell', 'cat', file.group()))
        rows = list(walk(tree))
        for row in rows:
            for key in ('text', 'description'):
                if row.get(key):
                    row[key] = '[redacted]' if row.get('id') == 'recovery-key' else safe(row[key])
        (out / (label + '.json')).write_text(json.dumps(tree, ensure_ascii=False), encoding='utf-8')
        return rows

    def wait(identifier, label, timeout=100):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            rows = dump(label)
            target = next((row for row in rows if row.get('id') == identifier), None)
            if target and target.get('visible') == 'true' and target.get('enabled') != 'false':
                return target
            error = next((row.get('text') for row in rows if row.get('id') == 'client-error' and
                          row.get('visible') == 'true'), None)
            if error and identifier != 'device-verification-request':
                raise AssertionError(error)
            if target or identifier in ('device-verification-match', 'device-verification-mismatch',
                                       'device-verification-done', 'device-verification-cancel', 'device-verification-cancelled'):
                scroll = next((row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true'), None)
                if scroll:
                    left, top, right, bottom = map(int, re.findall(r'-?\d+', scroll['bounds']))
                    original = re.findall(r'-?\d+', target.get('origBounds', '') if target else '')
                    swipe_up = len(original) < 4 or int(original[1]) >= top
                    x = str((left+right)//2)
                    command('shell', 'uitest', 'uiInput', 'swipe', x, str(bottom-150 if swipe_up else top+150),
                            x, str(top+150 if swipe_up else bottom-150), '500')
            time.sleep(1)
        raise AssertionError('Timed out waiting for ' + identifier)

    def tap(identifier, label, value=None):
        row = wait(identifier, label)
        left, top, right, bottom = map(int, re.findall(r'-?\d+', row['bounds']))
        assert right > left and bottom > top
        coordinates = (str((left+right)//2), str((top+bottom)//2))
        command('shell', 'uitest', 'uiInput', 'click', *coordinates)
        if value is not None:
            command('shell', 'uitest', 'uiInput', 'text', value)
            if any(row.get('id') == 'KeyboardCanvas' and row.get('visible') == 'true' for row in dump(label+'-keyboard')):
                command('shell', 'uitest', 'uiInput', 'keyEvent', '2')

    def activate(role):
        command('shell', 'aa', 'start', '-b', bundles[role], '-a', 'EntryAbility')

    def login(role):
        activate(role)
        tap('homeserver-next', role+'-connect')
        tap('login-username', role+'-username', user)
        tap('login-password', role+'-password', password)
        tap('login-submit', role+'-login')
        wait('rooms-title', role+'-rooms')
        tap('security-open', role+'-security')
        wait('security-refresh', role+'-security-ready')
        device = wait('session-device-id', role+'-device')['text']
        assert device and device != 'Device id unavailable', 'Missing test session device ID'
        return device

    def create_test_user():
        db = ROOT / '_sources/integration-services/private/matrix-dendrite.yaml'
        binary_path = ROOT / 'audits/native_dependency_migration_20261210/matrix-services-build-v1/create-account.exe'
        with tempfile.TemporaryDirectory(prefix='ltb-matrix-sas-') as directory:
            path = Path(directory) / 'password'
            path.write_text(password, encoding='utf-8')
            proc = subprocess.run([str(binary_path), '-config', str(db), '-url', 'http://127.0.0.1:18769',
                                   '-username', user, '-passwordfile', str(path)], capture_output=True, timeout=60)
            if proc.returncode:
                raise RuntimeError('Could not create the isolated Matrix test account')

    device_lock = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    added_forwards: list[str] = []
    with ExitStack() as stack:
        lock = stack.enter_context(device_lock.open('a+'))
        flock(lock, LOCK_EX)
        if android:
            android_lock = lock_path('ltb-android-device-' + hashlib.sha256(args.android_serial.encode()).hexdigest()[:16])
            flock(stack.enter_context(android_lock.open('a+')), LOCK_EX)
        try:
            known = command('shell', 'bm', 'dump', '-a')
            assert all(bundle not in known for bundle in bundles.values()), 'An isolated test package is already installed'
            mappings = command('fport', 'ls')
            for port in ('tcp:18769', 'tcp:18770'):
                if port + ' ' + port not in mappings:
                    command('rport', port, port)
                    added_forwards.append(port)
            create_test_user()
            with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
                flock(build_lock, LOCK_EX)
                for role, project in projects.items():
                    receipt = json.loads((project / '.benchmark-build-receipt.json').read_bytes())
                    artifact = receipt['artifacts'][0]
                    assert hashlib.sha256((project / artifact['path']).read_bytes()).hexdigest() == artifact['sha256']
                    for record in receipt['sources']:
                        assert hashlib.sha256((project / record['path']).read_bytes()).hexdigest() == record['sha256']
                    report['artifacts'][role] = artifact
                    (out / (role + '-build-receipt.json')).write_text(json.dumps(receipt, indent=2), encoding='utf-8')
                    command('install', str(project / artifact['path']))
                    installed.append(bundles[role])

            trusted_id = login('trusted')
            tap('security-enable-recovery', 'bootstrap-test-cross-signing')
            wait('recovery-key', 'trusted-cross-signing-ready')
            wait('device-verification-request', 'trusted-verification-ready')
            if android:
                report['artifacts']['android'] = android.start()
                android.request(user)
                requester_id = None
            else:
                requester_id = login('requester')
                assert requester_id != trusted_id
                tap('device-verification-request', 'request-from-second-device')
                wait('device-verification-waiting', 'requester-waiting')
            activate('trusted')
            request = wait('device-verification-incoming', 'trusted-incoming-request')
            remote_id = request['text'].removeprefix('Verification request from ')
            assert remote_id and remote_id != trusted_id, 'Wrong device requested verification'
            if requester_id:
                assert remote_id == requester_id, 'Wrong device requested verification'
            report['checks']['separateDeviceSessions'] = True
            if args.decline:
                tap('device-verification-decline', 'trusted-declines-request')
                wait('device-verification-request', 'trusted-ready-after-decline')
                report['checks']['incomingRequestRemovedAfterDecline'] = True
                if android:
                    android.wait('Verification cancelled', 'requester-cancelled')
                else:
                    activate('requester')
                    wait('device-verification-cancelled', 'requester-cancelled')
                report['checks']['requesterReceivedCancellation'] = True
            else:
                tap('device-verification-accept', 'trusted-accepts-request')
                report['checks']['incomingRequestExplicitlyAccepted'] = True
                if android:
                    android.tap('Start', 'start-sas')
                else:
                    activate('requester')
                    tap('device-verification-start', 'requester-starts-sas')
                    requester = [wait('device-verification-emoji-'+str(index), 'requester-emoji-'+str(index))['text'] for index in range(7)]
                activate('trusted')
                trusted = [wait('device-verification-emoji-'+str(index), 'trusted-emoji-'+str(index))['text'] for index in range(7)]
                if android:
                    android.read_emoji([value.split(' ', 1)[1] for value in trusted])
                else:
                    assert requester == trusted, 'The SDK sessions displayed different verification emoji'
                report['checks']['sameSevenSasEmoji'] = True
                if args.mismatch:
                    tap('device-verification-mismatch', 'trusted-rejects-emoji')
                    wait('device-verification-cancelled', 'trusted-cancelled-after-mismatch')
                    if android:
                        android.wait('Verification cancelled', 'requester-cancelled-after-mismatch')
                    else:
                        activate('requester')
                        wait('device-verification-cancelled', 'requester-cancelled-after-mismatch')
                    report['checks']['bothSdkSessionsCancelledAfterEmojiMismatch'] = True
                else:
                    tap('device-verification-match', 'trusted-confirms-emoji')
                    if android:
                        android.tap('They match', 'confirm-emoji')
                        android.wait('Device verified', 'verification-complete')
                    else:
                        activate('requester')
                        tap('device-verification-match', 'requester-confirms-emoji')
                        wait('device-verification-done', 'requester-completed')
                    activate('trusted')
                    wait('device-verification-done', 'trusted-completed')
                    report['checks']['bothSdkSessionsFinished'] = True
            report['passed'] = True
            if android:
                report['androidDual'] = True
        except Exception as error:
            report['error'] = safe(str(error))
        finally:
            cleanup = android.close() if android else []
            for bundle in reversed(installed):
                try:
                    command('shell', 'aa', 'force-stop', bundle)
                    command('uninstall', bundle)
                except Exception as error:
                    cleanup.append(safe(str(error)))
            for port in reversed(added_forwards):
                try:
                    command('fport', 'rm', port, port)
                except Exception as error:
                    cleanup.append(safe(str(error)))
            report['cleanupErrors'] = cleanup
            (out / 'report.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    print(json.dumps(report))
    return 0 if report['passed'] and not report['cleanupErrors'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
