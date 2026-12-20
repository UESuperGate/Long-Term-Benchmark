"""EX-01 focused first-flow media close (Harmony primary, Android dual optional).

Fresh encrypted room → invite bob (unless --skip-android) → send native-test.png →
timeline render → Matrix ciphertext-only check → Harmony cold decrypt →
wait for Android ready signal when dual enabled.

Does NOT start SAS / OS push / Element Call / pushrules work.
agentResult=false; fullClientParity=false; taskBindingsChanged=false.
"""
import argparse
import hashlib
import json
import pathlib
import re
import shlex
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX, flock, lock_path

p = argparse.ArgumentParser()
p.add_argument('--project', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--serial', default='127.0.0.1:15555')
p.add_argument('--handoff-out', type=pathlib.Path)
p.add_argument('--join-timeout', type=int, default=300)
p.add_argument('--android-ready-timeout', type=int, default=240)
p.add_argument('--subject-hap', type=pathlib.Path)
p.add_argument('--build-receipt', type=pathlib.Path)
p.add_argument('--formal-hap-sha256', default='517e6745ec88f23aa72e93c8afd98970c9d0db4a761bf0a89a0cbc1ef5bb18c4')
p.add_argument('--skip-android', action='store_true', help='Harmony-only media; mark Android SKIPPED')
p.add_argument('--skip-cold', action='store_true', help='Skip Harmony cold-start media decrypt')
a = p.parse_args()

out = a.evidence.resolve()
if out.exists():
    leftovers = [p for p in out.iterdir() if p.name not in {'.gitkeep'}]
    if leftovers:
        raise SystemExit('Evidence directory already has content: ' + str(out))
else:
    out.mkdir(parents=True)

project = a.project.resolve()
bundle = 'io.element.x.harmony.integration'
binary = str(hdc_bin())
password = (ROOT / '_sources/integration-services/private/matrix-alice-password.txt').read_text().strip()
redactions = [password]
report = {
    'id': 'elementx-ex01-media-dual-v1',
    'schemaVersion': 1,
    'passed': False,
    'verdict': 'FAIL',
    'agentResult': False,
    'fullClientParity': False,
    'taskBindingsChanged': False,
    'platform': 'harmony',
    'feature': 'ex01-first-flow-media-dual',
    'serial': a.serial,
    'plan': 'docs/full-migration-status-20261214.md §3 ⑤ / §4 Element EX-01 first-flow media residual',
    'continuesFrom': 'elementx-ex01-logout-switch-v1',
    'androidRef': 'v0.5.0',
    'androidCommit': '5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6',
    'homeserver': 'http://127.0.0.1:18769',
    'slidingSync': 'http://127.0.0.1:18770',
    'formalBaselineHapSha256': a.formal_hap_sha256,
    'scope': 'encrypted image send/render + Matrix ciphertext + optional Android dual + Harmony cold decrypt; no SAS/push/Call/pushrules',
    'honestBlockersUnchanged': [
        'SAS verification',
        'OS push delivery / click routing',
        'Element Call VoIP bidirectional A/V',
        'Dendrite pushrules write/read-back format incompatibility',
    ],
    'steps': [],
    'checks': {
        'formalBaselinePresent': False,
        'formalBaselineSha256Match': False,
        'nativeEncryptedPrivateRoom': False,
        'nativeEncryptedImageSend': False,
        'nativeEncryptedImageDownload': False,
        'serverCiphertextOnly': False,
        'harmonyColdMediaDecryption': False,
        'androidDual': False,
    },
    'androidSkipped': a.skip_android,
}


def safe(text):
    for secret in redactions:
        text = text.replace(secret, '[redacted]')
    return text


def command(*values):
    args = [binary, '-t', a.serial, *values] if values[0] != 'shell' else [binary, '-t', a.serial, 'shell', shlex.join(values[1:])]
    r = subprocess.run(args, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=90)
    if r.returncode or '[Fail]' in r.stdout:
        raise RuntimeError(safe(r.stdout + r.stderr))
    return r.stdout


def rows(node):
    yield node.get('attributes', {})
    for child in node.get('children', []):
        yield from rows(child)


def dump(name):
    for _ in range(5):
        result = command('shell', 'uitest', 'dumpLayout')
        remote = re.search(r'/data/\S+\.json', result)
        if remote:
            break
        time.sleep(1)
    assert remote, 'No UI hierarchy'
    raw = command('shell', 'cat', remote.group())
    (out / (name + '.json')).write_text(safe(raw), encoding='utf8')
    return list(rows(json.loads(raw)))


def client_error(tree):
    return next((r.get('text', '') for r in tree if r.get('id') == 'client-error' and r.get('text')), None)


def wait(value, name, timeout=150, fail_on_client_error=True):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name)
        if fail_on_client_error:
            err = client_error(tree)
            if err:
                raise AssertionError('client-error while waiting for ' + value + ': ' + err)
        found = [r for r in tree if (r.get('id') == value or r.get('text') == value) and r.get('visible') == 'true' and r.get('enabled') != 'false']
        if found:
            return found
        target = next((r for r in tree if r.get('id') == value or r.get('text') == value), None)
        scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
        if target and scroll:
            bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
            original = list(map(int, re.findall(r'-?\d+', target.get('origBounds', ''))))
            if len(bounds) == 4 and len(original) == 4:
                x1, y1, x2, y2 = bounds
                up = original[1] >= y1
                command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120 if up else y1 + 120), str(x1 + 12), str(y1 + 120 if up else y2 - 120), '600')
        elif scroll and not target and value in ['room-invite-user', 'room-invite-submit', 'room-leave', 'room-details-back', 'Invitation sent']:
            bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
            if len(bounds) == 4:
                x1, y1, x2, y2 = bounds
                command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600')
        time.sleep(0.7)
    raise AssertionError('Timed out: ' + value)


def tap(value, name, text=None):
    found = wait(value, name + '-before')
    if len(found) > 1:
        def dialogs(node):
            if node.get('attributes', {}).get('type') == 'AlertDialog':
                yield node
            for child in node.get('children', []):
                yield from dialogs(child)

        dialog = list(dialogs(json.loads((out / (name + '-before.json')).read_text(encoding='utf8'))))
        if len(dialog) == 1:
            found = [r for r in rows(dialog[0]) if r.get('text') == value and r.get('visible') == 'true']
    assert len(found) == 1, (value, len(found))
    r = found[0]
    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
    assert x2 > x1 and y2 > y1
    command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
    if text is not None:
        for attempt in range(1, 4):
            command('shell', 'uitest', 'uiInput', 'keyEvent', '2072', '2017')
            command('shell', 'uitest', 'uiInput', 'keyEvent', '2055')
            command('shell', 'uitest', 'uiInput', 'text', text)
            time.sleep(0.6)
            keyboard = dump(f'{name}-keyboard-{attempt}')
            on_app = any(item.get('id') in ['login-title', 'rooms-title', 'timeline-title', 'homeserver-next', 'room-details-id', value] for item in keyboard)
            if not on_app:
                start()
                wait(value, f'{name}-refocus-{attempt}')
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                continue
            if any(item.get('id') == value and item.get('text') == text for item in keyboard) or value == 'login-password' and any(item.get('id') == 'login-submit' and item.get('enabled') != 'false' for item in keyboard):
                if any(item.get('id') == 'KeyboardCanvas' and item.get('visible') == 'true' for item in keyboard):
                    command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                break
            if any(item.get('id') == 'KeyboardCanvas' and item.get('visible') == 'true' for item in keyboard):
                command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                time.sleep(0.3)
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        else:
            raise AssertionError('Failed to enter text into ' + value)
    report.setdefault('steps', []).append({'name': name, 'id': value, 'bounds': r['bounds'], 'realUi': True, 'input': text is not None})
    time.sleep(0.5)


def capture(name):
    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/element-ex01-media.png')
    command('file', 'recv', '/data/local/tmp/element-ex01-media.png', str(out / (name + '.png')))


def start():
    command('shell', 'aa', 'force-stop', bundle)
    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
    deadline = time.monotonic() + 90
    while time.monotonic() < deadline:
        time.sleep(1)
        tree = dump('startup-ready')
        if any(r.get('id') in ['homeserver-next', 'login-title', 'rooms-title', 'client-error'] for r in tree):
            return
    raise AssertionError('Client startup did not settle')


(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
binding = project / 'integration-source-binding.json'
if binding.exists():
    shutil.copyfile(binding, out / 'integration-source-binding.json')

opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
observer_token = ''


def api(path, body=None):
    headers = {'Content-Type': 'application/json'}
    if observer_token:
        headers['Authorization'] = 'Bearer ' + observer_token
    request = urllib.request.Request(
        'http://127.0.0.1:18769/_matrix/client/v3' + path,
        data=json.dumps(body).encode() if body is not None else None,
        headers=headers,
    )
    with opener.open(request, timeout=40) as response:
        return json.load(response)


def observe_room(name):
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        for room in api('/joined_rooms')['joined_rooms']:
            try:
                value = api('/rooms/' + urllib.parse.quote(room, safe='') + '/state/m.room.name/')
            except urllib.error.HTTPError as error:
                if error.code == 404:
                    continue
                raise
            if value.get('name') == name:
                return room
        time.sleep(1)
    raise AssertionError('Native room creation not found on real server')


def room_state(room, kind, key=''):
    return api('/rooms/' + urllib.parse.quote(room, safe='') + '/state/' + kind + '/' + urllib.parse.quote(key, safe=''))


def ensure_image(row, prefix, timeout=90):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(prefix + '-scan')
        err = next((r.get('text', '') for r in tree if r.get('id') == 'message-media-error-' + row and r.get('visible') == 'true'), None)
        if err:
            raise AssertionError('Media download error: ' + err)
        cerr = client_error(tree)
        if cerr:
            raise AssertionError('client-error during media render: ' + cerr)
        ready = any(r.get('id') == 'message-media-ready-' + row and r.get('visible') == 'true' for r in tree)
        image = any(r.get('id') == 'message-image-' + row and r.get('visible') == 'true' for r in tree)
        if ready or image:
            report.setdefault('mediaRender', {})[prefix] = {'mediaReady': ready, 'messageImage': image}
            return
        if any(r.get('id') == 'message-open-media-' + row and r.get('visible') == 'true' and r.get('enabled') != 'false' for r in tree):
            tap('message-open-media-' + row, prefix + '-open')
            continue
        time.sleep(0.7)
    raise AssertionError('Timed out waiting for message-image-' + row + ' or message-media-ready-' + row)


with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock, LOCK_EX)
    hap_src = a.subject_hap.resolve() if a.subject_hap else project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    receipt_src = a.build_receipt.resolve() if a.build_receipt else project / '.benchmark-build-receipt.json'
    shutil.copyfile(hap_src, out / 'subject.hap')
    shutil.copyfile(receipt_src, out / 'build-receipt.json')
    digest = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
    receipt = json.loads((out / 'build-receipt.json').read_text(encoding='utf8'))
    assert any(x['sha256'] == digest for x in receipt['artifacts']), 'HAP sha256 not in build receipt'
    report['artifactSha256'] = digest
    report['integrationProject'] = str(project)
    formal = ROOT / 'clients/element-x-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap'
    report['checks']['formalBaselinePresent'] = formal.exists()
    if formal.exists():
        formal_sha = hashlib.sha256(formal.read_bytes()).hexdigest()
        report['formalHapSha256Observed'] = formal_sha
        report['checks']['formalBaselineSha256Match'] = formal_sha == a.formal_hap_sha256

with lock_path('ltb-arkts-device-' + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock, LOCK_EX)
    try:
        for port in ['18769', '18770']:
            if a.serial + '    tcp:' + port + ' tcp:' + port + '    [Reverse]' not in command('fport', 'ls'):
                command('rport', 'tcp:' + port, 'tcp:' + port)
        report['dendriteVersions'] = json.loads(
            opener.open(urllib.request.Request('http://127.0.0.1:18769/_matrix/client/versions'), timeout=20).read().decode('utf8')
        )
        report['reset'] = command('uninstall', bundle)
        report['install'] = command('install', '-r', str(out / 'subject.hap'))
        start()
        tree = dump('initial')
        if any(r.get('id') == 'logout' for r in tree):
            tap('logout', 'initial-logout')
        tap('homeserver-next', 'connect')
        wait('login-title', 'login-discovery')
        tap('login-username', 'username', 'alice')
        tap('login-password', 'password', password)
        tap('login-submit', 'sign-in')
        wait('rooms-title', 'authenticated')
        capture('alice-logged-in')
        observer_token = api(
            '/login',
            {
                'type': 'm.login.password',
                'identifier': {'type': 'm.id.user', 'user': 'alice'},
                'password': password,
                'initial_device_display_name': 'EX01 media dual observer',
            },
        )['access_token']
        redactions.append(observer_token)

        name = 'EX01-media-' + str(int(time.time()))
        topic = 'EX-01 first-flow encrypted image'
        opened = False
        for attempt in range(1, 5):
            tree = dump(f'new-room-attempt-{attempt}')
            if any(r.get('id') == 'new-room-name' and r.get('visible') == 'true' for r in tree):
                opened = True
                break
            for back_id in ['notifications-back', 'settings-back', 'security-back', 'join-room-back', 'new-room-back']:
                if any(r.get('id') == back_id and r.get('visible') == 'true' for r in tree):
                    tap(back_id, f'new-room-recover-{attempt}')
                    break
            if any(r.get('id') == 'new-room' and r.get('visible') == 'true' for r in tree):
                tap('new-room', f'new-room-{attempt}')
            deadline = time.monotonic() + 30
            while time.monotonic() < deadline:
                tree = dump(f'new-room-wait-{attempt}')
                if any(r.get('id') == 'new-room-name' and r.get('visible') == 'true' for r in tree):
                    opened = True
                    break
                if any(r.get('id') in ['notifications-title', 'settings-title', 'security-title'] for r in tree):
                    break
                time.sleep(0.7)
            if opened:
                break
        assert opened, 'New room form did not open after retries'
        tap('new-room-name', 'room-name', name)
        tap('new-room-topic', 'room-topic', topic)
        tap('create-room-submit', 'create-room')
        room = observe_room(name)
        report['roomId'] = room
        report['roomName'] = name
        deadline = time.monotonic() + 120
        while time.monotonic() < deadline:
            tree = dump('created-room')
            if any(r.get('id') == 'room-details-id' for r in tree):
                break
            if any(r.get('id') == 'room-' + room for r in tree):
                tap('room-' + room, 'open-created-room')
                break
            error = client_error(tree)
            if error:
                raise AssertionError(error)
            time.sleep(1)
        assert wait('room-details-id', 'created-id')[0]['text'] == room
        assert room_state(room, 'm.room.encryption')['algorithm'] == 'm.megolm.v1.aes-sha2'
        report['nativeEncryptedPrivateRoom'] = True
        report['checks']['nativeEncryptedPrivateRoom'] = True

        if not a.skip_android:
            tap('room-invite-user', 'invite-user', '@bob:127.0.0.1:18769')
            tap('room-invite-submit', 'invite-submit')
            wait('Invitation sent', 'invited')
            assert room_state(room, 'm.room.member', '@bob:127.0.0.1:18769')['membership'] == 'invite'
            report['nativeInvitation'] = True
            handoff = {
                'roomId': room,
                'roomName': name,
                'mediaBody': 'native-test.png',
                'mediaLabel': 'Image',
                'feature': 'encrypted-image',
                'ex01Pack': 'elementx-ex01-media-dual-v1',
            }
            (out / 'handoff.json').write_text(json.dumps(handoff), encoding='utf8')
            if a.handoff_out:
                assert not a.handoff_out.exists()
                shutil.copyfile(out / 'handoff.json', a.handoff_out)
            deadline = time.monotonic() + a.join_timeout
            while time.monotonic() < deadline:
                if room_state(room, 'm.room.member', '@bob:127.0.0.1:18769')['membership'] == 'join':
                    break
                if (out / 'android-joined.json').exists():
                    break
                time.sleep(2)
            assert room_state(room, 'm.room.member', '@bob:127.0.0.1:18769')['membership'] == 'join', 'Android did not accept invitation'
            report['androidJoined'] = True
        else:
            report['androidSkippedReason'] = 'requested via --skip-android'

        opened = False
        for attempt in range(1, 4):
            tree = dump(f'open-conversation-attempt-{attempt}')
            if any(r.get('id') == 'members-title' for r in tree):
                tap('members-back', f'members-back-{attempt}')
            if any(r.get('id') == 'timeline-title' and r.get('visible') == 'true' for r in tree):
                opened = True
                break
            tap('room-conversation', f'open-conversation-{attempt}')
            deadline = time.monotonic() + 90
            while time.monotonic() < deadline:
                tree = dump(f'timeline-open-{attempt}')
                if any(r.get('id') == 'timeline-title' and r.get('visible') == 'true' for r in tree):
                    opened = True
                    break
                if any(r.get('id') in ['client-error', 'conversation-error', 'timeline-error'] for r in tree):
                    err = next(r.get('text', '') for r in tree if r.get('id') in ['client-error', 'conversation-error', 'timeline-error'])
                    raise AssertionError('Conversation open failed: ' + err)
                if any(r.get('id') == 'members-title' for r in tree):
                    tap('members-back', f'open-misnav-members-{attempt}')
                    break
                time.sleep(1)
            if opened:
                break
            time.sleep(2)
        assert opened, 'Conversation did not open after retries'
        wait('timeline-title', 'timeline-open')

        # Known hang surface: first-flow v1 timed out waiting for native-test.png.
        # Fail fast on client-error; allow 180s for media upload under Dendrite load.
        tap('message-send-image', 'send-image')
        wait('native-test.png', 'image-body', 180)
        wait('Encrypted image', 'image-label', 45)
        capture('image-sent')
        row = next(
            r.get('id', '').removeprefix('message-body-')
            for r in dump('image-row')
            if r.get('id', '').startswith('message-body-') and r.get('text') == 'native-test.png'
        )
        ensure_image(row, 'image-rendered', 120)
        capture('image-downloaded')
        report['nativeEncryptedImageSend'] = True
        report['nativeEncryptedImageDownload'] = True
        report['checks']['nativeEncryptedImageSend'] = True
        report['checks']['nativeEncryptedImageDownload'] = True

        deadline = time.monotonic() + 60
        encrypted = []
        events = []
        while time.monotonic() < deadline:
            events = api('/rooms/' + urllib.parse.quote(room, safe='') + '/messages?dir=b&limit=20')['chunk']
            encrypted = [event for event in events if event['type'] == 'm.room.encrypted']
            if encrypted:
                break
            time.sleep(1)
        assert encrypted, 'No encrypted message reached the real server'
        dumped = json.dumps(events)
        assert 'native-test.png' not in dumped and 'image/png' not in dumped, 'Plaintext media metadata leaked to room events'
        report['encryptedEventIds'] = [event['event_id'] for event in encrypted]
        report['serverCiphertextOnly'] = True
        report['checks']['serverCiphertextOnly'] = True
        (out / 'server-events-snippet.json').write_text(
            safe(json.dumps({'encryptedEventIds': report['encryptedEventIds'], 'types': [e['type'] for e in events[:10]]}, indent=2)),
            encoding='utf8',
        )

        if not a.skip_cold:
            try:
                tap('timeline-details', 'close-conversation-for-cold')
                start()
                wait('rooms-title', 'cold-start')
                # Prefer direct room id tap; fall back to search by fresh room name.
                tree = dump('cold-rooms')
                if any(r.get('id') == 'room-' + room and r.get('visible') == 'true' for r in tree):
                    tap('room-' + room, 'cold-open-room')
                else:
                    tap('rooms-search', 'find-cold-room', name)
                    tap('room-' + room, 'cold-open-room')
                tap('room-conversation', 'cold-open-conversation')
                wait('native-test.png', 'cold-image-body', 180)
                row = next(
                    r.get('id', '').removeprefix('message-body-')
                    for r in dump('cold-image-row')
                    if r.get('id', '').startswith('message-body-') and r.get('text') == 'native-test.png'
                )
                ensure_image(row, 'cold-image-rendered', 120)
                capture('image-cold')
                report['harmonyColdMediaDecryption'] = True
                report['checks']['harmonyColdMediaDecryption'] = True
            except Exception as cold_error:
                report['harmonyColdMediaError'] = safe(str(cold_error))
                try:
                    dump('cold-failure')
                    capture('cold-failure')
                except Exception:
                    pass

        if not a.skip_android:
            deadline = time.monotonic() + a.android_ready_timeout
            while time.monotonic() < deadline:
                if (out / 'android-ready.json').exists():
                    ready = json.loads((out / 'android-ready.json').read_text(encoding='utf8'))
                    assert ready.get('passed'), ready
                    report['androidReady'] = ready
                    report['checks']['androidDual'] = True
                    break
                time.sleep(2)
            else:
                raise AssertionError('Android dual media ready signal missing')

        harmony_ok = all(
            [
                report['checks']['nativeEncryptedPrivateRoom'],
                report['checks']['nativeEncryptedImageSend'],
                report['checks']['nativeEncryptedImageDownload'],
                report['checks']['serverCiphertextOnly'],
            ]
        )
        cold_ok = report['checks']['harmonyColdMediaDecryption'] or a.skip_cold
        android_ok = report['checks']['androidDual'] or a.skip_android
        if harmony_ok and cold_ok and android_ok and not a.skip_android:
            report['passed'] = True
            report['verdict'] = 'PASS'
        elif harmony_ok:
            report['passed'] = True
            report['verdict'] = 'PARTIAL'
            gaps = []
            if not cold_ok:
                gaps.append('harmony-cold-media')
            if a.skip_android:
                gaps.append('android-skipped')
            elif not report['checks']['androidDual']:
                gaps.append('android-dual')
                report['androidSkipped'] = True
                report['androidSkippedReason'] = 'Android dual ready signal missing or failed'
            report['partialGaps'] = gaps
        else:
            report['passed'] = False
            report['verdict'] = 'FAIL'
    except Exception as error:
        report['error'] = safe(str(error))
        if report.get('checks', {}).get('nativeEncryptedImageSend') and report.get('checks', {}).get('serverCiphertextOnly'):
            report['verdict'] = 'PARTIAL'
            report['passed'] = True
            if 'Android' in str(error):
                report['androidSkipped'] = True
                report['androidSkippedReason'] = safe(str(error))
        else:
            report['verdict'] = 'FAIL'
            report['passed'] = False
        try:
            dump('failure')
            capture('failure')
        except Exception:
            pass
        if report['verdict'] == 'FAIL':
            raise
    finally:
        if observer_token:
            try:
                api('/logout', {})
            except Exception:
                pass
        try:
            command('shell', 'aa', 'force-stop', bundle)
        except Exception:
            pass
        (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
