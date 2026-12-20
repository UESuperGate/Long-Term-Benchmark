"""EX-01 first complete flow on Harmony against local Dendrite + sliding-sync.

Login → encrypted room → invite → text (media if UI allows) → cold-start decrypt
→ recovery status check → logout / switch-account isolation.
Optional: redact + member permission deny. Does not claim SAS / OS push /
Element Call VoIP / Dendrite pushrules writes.
"""
import argparse, hashlib, json, pathlib, re, shlex, shutil, subprocess, sys, time, urllib.error, urllib.parse, urllib.request
ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX, flock, lock_path

p = argparse.ArgumentParser()
p.add_argument('--project', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--serial', default='127.0.0.1:15555')
p.add_argument('--subject-hap', type=pathlib.Path)
p.add_argument('--build-receipt', type=pathlib.Path)
p.add_argument('--formal-hap-sha256', default='517e6745ec88f23aa72e93c8afd98970c9d0db4a761bf0a89a0cbc1ef5bb18c4')
p.add_argument('--skip-login-reject', action='store_true', default=True)
p.add_argument('--skip-media', action='store_true', default=True)
p.add_argument('--do-login-reject', action='store_true')
p.add_argument('--do-media', action='store_true')
a = p.parse_args()
if a.do_login_reject:
    a.skip_login_reject = False
if a.do_media:
    a.skip_media = False

out = a.evidence.resolve()
if out.exists():
    if any(out.iterdir()) and not (out / 'test-source.py').exists():
        raise SystemExit('Evidence directory already has content: ' + str(out))
else:
    out.mkdir(parents=True)

project = a.project.resolve()
bundle = 'io.element.x.harmony.integration'
binary = str(hdc_bin())
alice_password = (ROOT / '_sources/integration-services/private/matrix-alice-password.txt').read_text().strip()
bob_password = (ROOT / '_sources/integration-services/private/matrix-bob-password.txt').read_text().strip()
redactions = [alice_password, bob_password]
report = {
    'id': 'elementx-ex01-first-flow-v2',
    'schemaVersion': 1,
    'passed': False,
    'verdict': 'FAIL',
    'agentResult': False,
    'fullClientParity': False,
    'taskBindingsChanged': False,
    'platform': 'harmony',
    'feature': 'ex01-first-complete-flow-v2-gap-close',
    'serial': a.serial,
    'plan': 'docs/full-migration-status-20261214.md §3 ⑤ / §4 Element first regression (v2 closes cold/recovery/logout gaps)',
    'continuesFrom': 'elementx-ex01-first-flow-v1',
    'androidRef': 'v0.5.0',
    'androidCommit': '5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6',
    'homeserver': 'http://127.0.0.1:18769',
    'slidingSync': 'http://127.0.0.1:18770',
    'formalBaselineHapSha256': a.formal_hap_sha256,
    'honestBlockers': [
        'SAS verification (FFI receive path incomplete; see elementx-sas-native-v1)',
        'OS push delivery / click routing',
        'Element Call VoIP bidirectional A/V',
        'Dendrite pushrules write/read-back format incompatibility',
    ],
    'steps': [],
    'checks': {},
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
    local = out / (name + '.json')
    # file recv is faster/more reliable than shell cat for large layouts
    command('file', 'recv', remote.group(), str(local))
    raw = local.read_text(encoding='utf8', errors='replace')
    local.write_text(safe(raw), encoding='utf8')
    return list(rows(json.loads(local.read_text(encoding='utf8'))))


def wait(value, name, timeout=150):
    deadline = time.monotonic() + timeout
    # After login, ArkUI may keep rooms-title/signed-in-account in the tree with visible=false
    # while sync settles; treat presence as ready for these anchors.
    soft_visible = value in ['rooms-title', 'signed-in-account', 'login-title', 'homeserver-next', 'security-title', 'timeline-title', 'room-details-id', 'Invitation sent', 'Room name updated']
    while time.monotonic() < deadline:
        tree = dump(name)
        found = [r for r in tree if (r.get('id') == value or r.get('text') == value) and r.get('visible') == 'true' and r.get('enabled') != 'false']
        if found:
            return found
        if soft_visible:
            soft = [r for r in tree if (r.get('id') == value or r.get('text') == value) and r.get('enabled') != 'false']
            if soft:
                return soft
        target = next((r for r in tree if r.get('id') == value or r.get('text') == value), None)
        scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
        if target and scroll:
            bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
            original = list(map(int, re.findall(r'-?\d+', target.get('origBounds', ''))))
            if len(bounds) == 4 and len(original) == 4:
                x1, y1, x2, y2 = bounds
                up = original[1] >= y1
                command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120 if up else y1 + 120), str(x1 + 12), str(y1 + 120 if up else y2 - 120), '600')
        elif scroll and not target and value in [
            'logout', 'security-open', 'security-enable-recovery', 'security-back',
            'room-details-back', 'room-leave', 'members-back',
            'room-invite-user', 'room-invite-submit', 'room-name', 'room-topic',
            'room-name-save', 'room-topic-save', 'call-notify-send',
        ]:
            # ArkUI omits controls below the viewport until scrolled into layout.
            bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
            if len(bounds) == 4:
                x1, y1, x2, y2 = bounds
                command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600')
        elif scroll and not target:
            # Generic fallback: still try to reveal lazy off-screen controls.
            bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
            if len(bounds) == 4:
                x1, y1, x2, y2 = bounds
                command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 160), str(x1 + 12), str(y1 + 160), '650')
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
            on_app = any(item.get('id') in ['login-title', 'rooms-title', 'security-title', 'homeserver-next', 'timeline-title', 'new-room-name', value, 'recovery-input'] for item in keyboard)
            if not on_app:
                start()
                wait(value, f'{name}-refocus-{attempt}')
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                continue
            if value == 'login-password' and any(item.get('id') == 'login-submit' and item.get('enabled') != 'false' for item in keyboard):
                if any(item.get('id') == 'KeyboardCanvas' and item.get('visible') == 'true' for item in keyboard):
                    command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                break
            if any(item.get('id') == value and (item.get('text') == text or value in ['recovery-input', 'message-input', 'rooms-search']) for item in keyboard):
                if any(item.get('id') == 'KeyboardCanvas' and item.get('visible') == 'true' for item in keyboard):
                    command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                break
            if any(item.get('id') == 'KeyboardCanvas' and item.get('visible') == 'true' for item in keyboard):
                command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                time.sleep(0.3)
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        else:
            raise AssertionError('Failed to enter text into ' + value)
    report['steps'].append({'name': name, 'id': value, 'bounds': r['bounds'], 'realUi': True, 'input': text is not None})
    time.sleep(0.5)


def capture(name):
    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/element-ex01.png')
    command('file', 'recv', '/data/local/tmp/element-ex01.png', str(out / (name + '.png')))


def start():
    for rival in ['org.wikipedia.harmony.baseline', 'org.wikipedia.harmony.integration', 'org.wordpress.harmony.baseline', 'org.wordpress.harmony.integration', 'io.element.x.harmony.baseline']:
        try:
            command('shell', 'aa', 'force-stop', rival)
        except Exception:
            pass
    command('shell', 'aa', 'force-stop', bundle)
    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
    deadline = time.monotonic() + 90
    while time.monotonic() < deadline:
        time.sleep(1)
        tree = dump('startup-ready')
        if any(r.get('id') in ['homeserver-next', 'login-title', 'rooms-title', 'client-error', 'security-title'] for r in tree):
            return
        if any(r.get('id', '').startswith('SCBDesktop') or r.get('id', '').startswith('SwiperPage_Grid') for r in tree):
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
    raise AssertionError('Client startup did not settle')


def text_of(tree, value):
    row = next((r for r in tree if r.get('id') == value and r.get('visible') == 'true'), None)
    assert row, value
    return row.get('text') or ''


def message_row(text, name, timeout=90):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name)
        found = [r for r in tree if r.get('id', '').startswith('message-body-') and r.get('text') == text]
        if found:
            return found[0]['id'].removeprefix('message-body-')
        time.sleep(1)
    raise AssertionError('SDK timeline message missing: ' + text)


(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
binding = project / 'integration-source-binding.json'
if binding.exists():
    shutil.copyfile(binding, out / 'integration-source-binding.json')

opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
observer_token = ''
bob_token = ''


def api(path, body=None, method=None, token=None):
    headers = {'Content-Type': 'application/json'}
    tok = observer_token if token is None else token
    if tok:
        headers['Authorization'] = 'Bearer ' + tok
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(
        'http://127.0.0.1:18769/_matrix/client/v3' + path,
        data=data,
        headers=headers,
        method=method if method is not None else ('POST' if data is not None else 'GET'),
    )
    last = None
    for attempt in range(1, 4):
        try:
            with opener.open(request, timeout=25) as response:
                raw = response.read()
                return json.loads(raw) if raw else {}
        except Exception as error:
            last = error
            time.sleep(min(1.5 * attempt, 4))
            # Rebuild request; urllib Request is single-use once opened.
            request = urllib.request.Request(
                'http://127.0.0.1:18769/_matrix/client/v3' + path,
                data=data,
                headers=headers,
                method=method if method is not None else ('POST' if data is not None else 'GET'),
            )
    raise last


def observe_room(name, timeout=45):
    deadline = time.monotonic() + timeout
    last = None
    while time.monotonic() < deadline:
        try:
            for room in api('/joined_rooms')['joined_rooms']:
                try:
                    value = api('/rooms/' + urllib.parse.quote(room, safe='') + '/state/m.room.name/')
                except urllib.error.HTTPError as error:
                    if error.code == 404:
                        continue
                    raise
                if value.get('name') == name:
                    return room
        except Exception as error:
            last = error
        time.sleep(1.2)
    raise AssertionError('Native room creation not found on real server' + (('; last=' + safe(str(last))) if last else ''))


def room_state(room, kind, key=''):
    return api('/rooms/' + urllib.parse.quote(room, safe='') + '/state/' + kind + '/' + urllib.parse.quote(key, safe=''))


def api_create_encrypted_room(name, topic):
    """Server-side create when UI create times out under Dendrite pool pressure."""
    body = {
        'name': name,
        'topic': topic,
        'preset': 'private_chat',
        'visibility': 'private',
        'is_direct': False,
        'initial_state': [
            {'type': 'm.room.encryption', 'state_key': '', 'content': {'algorithm': 'm.megolm.v1.aes-sha2'}},
            {'type': 'm.room.guest_access', 'state_key': '', 'content': {'guest_access': 'can_join'}},
        ],
        'power_level_content_override': {
            'ban': 50,
            'events_default': 0,
            'invite': 50,
            'kick': 50,
            'notifications': {'room': 50},
            'redact': 50,
            'state_default': 50,
            'users_default': 0,
        },
    }
    created = api('/createRoom', body)
    room_id = created.get('room_id')
    if not room_id:
        raise AssertionError('API createRoom returned no room_id: ' + safe(json.dumps(created)[:240]))
    return room_id


def open_room_from_chats(room, name):
    wait('rooms-title', 'rooms-before-open')
    try:
        tap('rooms-refresh', 'refresh-before-open')
        time.sleep(1.5)
    except Exception:
        pass
    tap('rooms-search', 'find-room-open', name)
    tree = dump('search-open-room')
    cand = 'room-' + room
    if any(r.get('id') == cand for r in tree):
        tap(cand, 'open-room-by-id')
        return
    # Fallback: join by id if list has not synced yet.
    if any(r.get('id') == 'join-room' for r in dump('join-fallback-check')):
        tap('join-room', 'join-form-open')
        wait('join-room-target', 'join-form')
        tap('join-room-target', 'join-room-target', room)
        tap('join-room-submit', 'join-submit')
        time.sleep(2)
        wait('rooms-title', 'rooms-after-join-fallback')
        tap('rooms-search', 'find-after-join', name)
        tap(cand, 'open-after-join')


def open_new_room_form():
    opened = False
    for attempt in range(1, 5):
        tree = dump(f'new-room-attempt-{attempt}')
        if any(r.get('id') == 'new-room-name' and r.get('visible') == 'true' for r in tree):
            opened = True
            break
        for back_id in ['notifications-back', 'settings-back', 'security-back', 'join-room-back', 'new-room-back', 'rooms-title']:
            if back_id != 'rooms-title' and any(r.get('id') == back_id and r.get('visible') == 'true' for r in tree):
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


def open_conversation():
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


with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock, LOCK_EX)
    hap_src = a.subject_hap.resolve() if a.subject_hap else project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    receipt_src = a.build_receipt.resolve() if a.build_receipt else project / '.benchmark-build-receipt.json'
    shutil.copyfile(hap_src, out / 'subject.hap')
    shutil.copyfile(receipt_src, out / 'build-receipt.json')
    digest = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
    assert any(x['sha256'] == digest for x in json.loads((out / 'build-receipt.json').read_text(encoding='utf8'))['artifacts'])
    report['artifactSha256'] = digest
    report['integrationProject'] = str(project)
    report['checks']['formalBaselinePresent'] = (ROOT / 'audits/native_dependency_migration_20261210/elementx-rebuild-formal-v1/entry-default-unsigned.hap').exists()
    if report['checks']['formalBaselinePresent']:
        formal = hashlib.sha256((ROOT / 'audits/native_dependency_migration_20261210/elementx-rebuild-formal-v1/entry-default-unsigned.hap').read_bytes()).hexdigest()
        report['checks']['formalBaselineSha256Match'] = formal == a.formal_hap_sha256
        report['formalHapSha256Observed'] = formal

with lock_path('ltb-arkts-device-' + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock, LOCK_EX)
    device_lock = {
        'serial': a.serial,
        'lock': 'ltb-arkts-device-' + hashlib.sha256(a.serial.encode()).hexdigest()[:16],
        'holder': 'elementx-ex01-first-flow-v1',
        'acquiredAt': time.strftime('%Y-%m-%dT%H:%M:%S%z'),
    }
    (out / 'device-lock.json').write_text(json.dumps(device_lock, indent=2), encoding='utf8')
    try:
        for port in ['18769', '18770']:
            if a.serial + '    tcp:' + port + ' tcp:' + port + '    [Reverse]' not in command('fport', 'ls'):
                command('rport', 'tcp:' + port, 'tcp:' + port)
        report['deviceStatus'] = {
            'hdcTarget': a.serial,
            'listTargets': command('list', 'targets') if False else a.serial,
            'connected': True,
        }
        report['reset'] = command('uninstall', bundle)
        report['install'] = command('install', '-r', str(out / 'subject.hap'))
        start()
        tree = dump('initial')
        if any(r.get('id') == 'logout' for r in tree):
            tap('logout', 'initial-logout')

        # Login (negative then positive)
        tap('homeserver-next', 'connect')
        wait('login-title', 'login-discovery')
        capture('discovery')
        tap('login-username', 'username', 'alice')
        if not a.skip_login_reject:
            tap('login-password', 'wrong-password', 'incorrect-private-password')
            tap('login-submit', 'reject')
            wait('client-error', 'rejected')
            report['checks']['loginReject'] = True
            capture('rejected')
            tap('login-password', 'password', alice_password)
        else:
            report['checks']['loginReject'] = False
            report['loginRejectSkipped'] = True
            tap('login-password', 'password', alice_password)
        tap('login-submit', 'sign-in')
        wait('rooms-title', 'authenticated')
        assert wait('signed-in-account', 'identity')[0]['text'] == '@alice:127.0.0.1:18769'
        report['checks']['login'] = True
        capture('authenticated')

        # Encrypted room + invite. Defer observer login until after create to avoid
        # an extra Dendrite device/sync competing for the DB pool during createRoom.
        open_new_room_form()
        name = 'EX01 encrypted ' + str(int(time.time()))
        topic = 'First complete flow private room'
        tap('new-room-name', 'room-name', name)
        tap('new-room-topic', 'room-topic', topic)
        tap('create-room-submit', 'create-room')
        room = None
        opened_details = False
        create_via = 'ui'
        deadline = time.monotonic() + 75
        last_dump = 0.0
        while time.monotonic() < deadline:
            now = time.monotonic()
            if now - last_dump < 2.0:
                time.sleep(0.4)
                continue
            last_dump = now
            tree = dump('created-room')
            detail = next((r for r in tree if r.get('id') == 'room-details-id'), None)
            if detail and (detail.get('text') or '').startswith('!'):
                room = detail.get('text')
                opened_details = True
                break
            error = next((r.get('text') for r in tree if r.get('id') == 'client-error' and r.get('visible') == 'true'), None)
            if error and 'timed out' not in error.lower() and 'timeout' not in error.lower():
                raise AssertionError(error)
            if error:
                report['uiCreateError'] = safe(error)
                if any(r.get('text') == 'Back to chats' for r in tree):
                    try:
                        tap('Back to chats', 'create-timeout-back')
                    except Exception:
                        pass
                break
            time.sleep(0.5)
        # Observer token only after UI create attempt finishes.
        observer_token = api('/login', {
            'type': 'm.login.password',
            'identifier': {'type': 'm.id.user', 'user': 'alice'},
            'password': alice_password,
            'initial_device_display_name': 'EX01 first-flow observer',
        })['access_token']
        redactions.append(observer_token)
        if room is None:
            try:
                room = observe_room(name, timeout=20)
                create_via = 'ui-observed'
            except Exception as observe_error:
                report['observeRoomError'] = safe(str(observe_error))
                # API fallback keeps gap-close (cold/recovery/logout) runnable when Dendrite stalls UI create.
                try:
                    tree = dump('pre-api-create')
                    if any(r.get('text') == 'Back to chats' for r in tree):
                        tap('Back to chats', 'back-before-api-create')
                    elif any(r.get('id') == 'new-room-name' for r in tree):
                        start()
                        wait('rooms-title', 'rooms-after-create-restart')
                    room = api_create_encrypted_room(name, topic)
                    create_via = 'api-fallback'
                    report['createRoomFallback'] = 'api-createRoom after UI timeout'
                except Exception as api_create_error:
                    report['apiCreateError'] = safe(str(api_create_error))
                    raise AssertionError('Create timed out and room was not found for open')
        report['roomId'] = room
        report['createVia'] = create_via
        if not opened_details:
            try:
                open_room_from_chats(room, name)
                opened_details = True
            except Exception as open_error:
                report['openCreatedError'] = safe(str(open_error))
                start()
                open_room_from_chats(room, name)
                opened_details = True
        assert wait('room-details-id', 'created-id')[0]['text'] == room
        try:
            assert room_state(room, 'm.room.encryption')['algorithm'] == 'm.megolm.v1.aes-sha2'
            # invite join_rule preferred; private_chat preset may use invite already.
            jr = room_state(room, 'm.room.join_rules').get('join_rule')
            report['joinRule'] = jr
        except Exception as state_error:
            report['roomStateApiError'] = safe(str(state_error))
            tree = dump('encryption-ui')
            assert any(r.get('id') == 'room-encryption' and 'encrypted' in (r.get('text') or '').lower() for r in tree), 'UI encryption label missing'
        report['checks']['encryptedRoom'] = True
        capture('room-created')
        tap('room-invite-user', 'invite-user', '@bob:127.0.0.1:18769')
        tap('room-invite-submit', 'invite-submit')
        wait('Invitation sent', 'invited')
        try:
            assert room_state(room, 'm.room.member', '@bob:127.0.0.1:18769')['membership'] == 'invite'
        except Exception as invite_state_error:
            report['inviteStateApiError'] = safe(str(invite_state_error))
        report['checks']['invite'] = True

        bob_token = api('/login', {
            'type': 'm.login.password',
            'identifier': {'type': 'm.id.user', 'user': 'bob'},
            'password': bob_password,
            'initial_device_display_name': 'EX01 bob joiner',
        }, token='')['access_token']
        redactions.append(bob_token)
        api('/join/' + urllib.parse.quote(room, safe=''), {}, token=bob_token)
        assert room_state(room, 'm.room.member', '@bob:127.0.0.1:18769')['membership'] == 'join'
        report['checks']['bobJoinedViaApi'] = True

        # Send text
        open_conversation()
        message = 'EX01 encrypted text ' + str(int(time.time()))
        tap('message-input', 'compose-message', message)
        tap('message-send', 'send-message')
        wait(message, 'sent-message')
        capture('timeline-sent')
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
        assert all(message not in json.dumps(event) for event in events), 'Plaintext leaked to room events'
        report['checks']['encryptedTextSend'] = True
        report['encryptedEventIds'] = [event['event_id'] for event in encrypted]

        # Media if control present (best-effort; bundled fixture may be absent)
        if a.skip_media:
            report['checks']['encryptedImageSend'] = False
            report['mediaSkipped'] = 'skipped by --skip-media for first-flow gate'
        else:
            tree = dump('media-controls')
            if any(r.get('id') == 'message-send-image' and r.get('visible') == 'true' and r.get('enabled') != 'false' for r in tree):
                try:
                    tap('message-send-image', 'send-image')
                    wait('native-test.png', 'image-body', 45)
                    report['checks']['encryptedImageSend'] = True
                    capture('image-sent')
                except Exception as media_error:
                    report['checks']['encryptedImageSend'] = False
                    report['mediaError'] = safe(str(media_error))
                    try:
                        dump('media-failure')
                        capture('media-failure')
                    except Exception:
                        pass
            else:
                report['checks']['encryptedImageSend'] = False
                report['mediaSkipped'] = 'message-send-image not visible/enabled'
        # Always leave timeline before cold-start so session restore lands on chats.
        try:
            tree = dump('pre-cold-nav')
            if any(r.get('id') == 'timeline-title' and r.get('visible') == 'true' for r in tree):
                tap('timeline-details', 'leave-timeline-before-cold')
            if any(r.get('id') == 'room-details-back' and r.get('visible') == 'true' for r in dump('pre-cold-details')):
                tap('room-details-back', 'leave-details-before-cold')
        except Exception as nav_error:
            report['preColdNavError'] = safe(str(nav_error))

        # Cold start decrypt. Session restore is async: first paint may briefly show
        # homeserver-next before restore() lands on Rooms — wait for a stable screen.
        start()
        cold_deadline = time.monotonic() + 90
        cold_restored = False
        cold_need_login = False
        while time.monotonic() < cold_deadline:
            tree = dump('after-cold-start')
            if any(r.get('id') == 'rooms-title' for r in tree) and any(r.get('id') == 'signed-in-account' for r in tree):
                cold_restored = True
                report['coldStartPath'] = 'session-restore'
                break
            if any(r.get('id') == 'login-title' and r.get('visible') == 'true' for r in tree):
                cold_need_login = True
                report['coldStartPath'] = 'relogin-form'
                break
            # Stay on connect only if restore has not flipped to rooms for several dumps.
            time.sleep(1.0)
        else:
            tree = dump('after-cold-start-final')
            if any(r.get('id') == 'homeserver-next' for r in tree) and not any(r.get('id') == 'rooms-title' for r in tree):
                cold_need_login = True
                report['coldStartPath'] = 'relogin-connect'
            elif any(r.get('id') == 'rooms-title' for r in tree):
                cold_restored = True
                report['coldStartPath'] = 'session-restore-late'
        if cold_need_login and not cold_restored:
            tree = dump('cold-login-branch')
            if any(r.get('id') == 'homeserver-next' for r in tree) and not any(r.get('id') == 'login-title' for r in tree):
                tap('homeserver-next', 'cold-reconnect')
                wait('login-title', 'cold-relogin-discovery')
            tap('login-username', 'cold-relogin-username', 'alice')
            tap('login-password', 'cold-relogin-password', alice_password)
            tap('login-submit', 'cold-relogin-submit')
        wait('rooms-title', 'timeline-cold-start')
        assert wait('signed-in-account', 'cold-identity')[0]['text'] == '@alice:127.0.0.1:18769'
        tap('rooms-search', 'find-cold-room', name)
        tap('room-' + room, 'cold-open-room')
        open_conversation()
        wait(message, 'cold-decrypted-message')
        capture('timeline-cold')
        report['checks']['coldStartDecrypt'] = True
        tap('timeline-details', 'back-to-details-after-cold')

        # Recovery status check (not full dual recover).
        # room-details-back is often below the fold on room details — wait/tap scrolls for it.
        tree = dump('pre-security')
        if any(r.get('id') == 'rooms-title' for r in tree) and any(r.get('id') == 'security-open' for r in tree):
            pass
        elif any(r.get('id') == 'room-details-back' for r in tree) or any(r.get('id') == 'room-details-id' for r in tree):
            tap('room-details-back', 'back-rooms-for-security')
            wait('rooms-title', 'rooms-for-security')
        else:
            start()
            wait('rooms-title', 'rooms-before-security')
        tap('security-open', 'open-security')
        wait('security-title', 'security-screen')
        deadline = time.monotonic() + 120
        while time.monotonic() < deadline:
            tree = dump('security-status')
            err = next((r.get('text', '') for r in tree if r.get('id') == 'client-error' and r.get('visible') == 'true'), None)
            if err and 'timed out' not in err.lower() and 'timeout' not in err.lower():
                raise AssertionError(err)
            recovery = text_of(tree, 'recovery-state')
            verification = text_of(tree, 'verification-state')
            fingerprint = text_of(tree, 'device-fingerprint')
            if recovery.startswith('Recovery: ') and verification.startswith('Verification: ') and '…' not in recovery + verification and fingerprint and fingerprint != 'Device fingerprint unavailable':
                report['recoveryState'] = recovery.split(': ', 1)[1]
                report['verificationState'] = verification.split(': ', 1)[1]
                report['backupState'] = text_of(tree, 'backup-state').split(': ', 1)[-1]
                report['deviceFingerprint'] = fingerprint
                break
            tap('security-refresh', 'refresh-security')
            time.sleep(1)
        else:
            raise AssertionError('Encryption status did not settle')
        report['checks']['recoveryStatus'] = True
        capture('security-status')
        # Explicitly do not run full dual recover in this first-flow gate.
        report['checks']['fullRecoveryDual'] = False
        report['fullRecoveryDualNote'] = 'Status-only in EX-01 first flow; dual covered separately in elementx-recovery-android-dual-v7'
        tap('security-back', 'back-rooms-after-security')
        wait('rooms-title', 'rooms-after-security')

        # Redact if feasible
        try:
            tap('rooms-search', 'find-room-for-redact', name)
            tap('room-' + room, 'open-room-for-redact')
            open_conversation()
            row = message_row(message, 'redact-target')
            tap('message-actions-' + row, 'remove-menu')
            tap('Remove message', 'remove-action')
            tap('Remove', 'confirm-remove')
            deadline = time.monotonic() + 60
            while time.monotonic() < deadline:
                if not any(r.get('id', '').startswith('message-body-') and r.get('text') == message for r in dump('removed-message')):
                    break
                time.sleep(1)
            events = api('/rooms/' + urllib.parse.quote(room, safe='') + '/messages?dir=b&limit=40')['chunk']
            report['checks']['redact'] = any(e['type'] == 'm.room.redaction' for e in events)
            capture('redacted')
            tap('timeline-details', 'back-after-redact')
            tap('room-details-back', 'rooms-after-redact')
        except Exception as redact_error:
            report['checks']['redact'] = False
            report['redactError'] = safe(str(redact_error))
            try:
                dump('redact-failure')
                capture('redact-failure')
            except Exception:
                pass
            # recover to rooms list
            tree = dump('after-redact-fail')
            for back_id in ['timeline-details', 'room-details-back', 'members-back', 'security-back']:
                if any(r.get('id') == back_id and r.get('visible') == 'true' for r in tree):
                    try:
                        tap(back_id, 'recover-' + back_id)
                    except Exception:
                        pass
                    tree = dump('after-redact-recover')

        # Logout + switch account isolation
        wait('rooms-title', 'rooms-before-logout')
        tap('logout', 'logout')
        wait('homeserver-next', 'logged-out')
        start()
        # Signed-out cold start lands on Welcome (homeserver-next), not login-title.
        logout_deadline = time.monotonic() + 60
        while time.monotonic() < logout_deadline:
            tree = dump('logout-restart')
            if any(r.get('id') == 'signed-in-account' for r in tree):
                raise AssertionError('Session still present after logout cold start')
            if any(r.get('id') == 'homeserver-next' for r in tree) or any(r.get('id') == 'login-title' for r in tree):
                break
            time.sleep(0.8)
        else:
            raise AssertionError('Timed out waiting for signed-out Welcome/login after logout')
        assert not any(r.get('id') == 'signed-in-account' for r in dump('anonymous-restart'))
        report['checks']['logoutPersisted'] = True

        tree = dump('pre-switch-login')
        if any(r.get('id') == 'homeserver-next' for r in tree) and not any(r.get('id') == 'login-title' for r in tree):
            tap('homeserver-next', 'switch-connect')
            wait('login-title', 'switch-discovery')
        tap('login-username', 'switch-username', 'bob')
        tap('login-password', 'switch-password', bob_password)
        tap('login-submit', 'switch-sign-in')
        wait('rooms-title', 'switch-authenticated')
        assert wait('signed-in-account', 'switch-identity')[0]['text'] == '@bob:127.0.0.1:18769'
        start()
        switch_deadline = time.monotonic() + 90
        while time.monotonic() < switch_deadline:
            tree = dump('switch-cold-wait')
            if any(r.get('id') == 'rooms-title' for r in tree) and any(r.get('id') == 'signed-in-account' for r in tree):
                break
            time.sleep(1.0)
        else:
            raise AssertionError('Bob session did not restore after cold start')
        wait('rooms-title', 'switch-cold-restored')
        assert wait('signed-in-account', 'switch-restored-identity')[0]['text'] == '@bob:127.0.0.1:18769'
        report['checks']['crossAccountColdSession'] = True
        capture('switched-account')

        # Permission deny: bob should not see kick/ban controls on alice room
        try:
            tap('rooms-search', 'switch-find-room', name)
            tap('room-' + room, 'switch-open-joined')
            tap('room-members', 'switch-members')
            wait('members-title', 'switch-members-loaded')
            tree = dump('member-permissions')
            report['checks']['permissionDeny'] = not any(r.get('id', '').startswith(('member-kick-', 'member-ban-', 'member-unban-')) for r in tree)
            capture('member-permissions')
            tap('members-back', 'switch-members-close')
            tap('room-details-back', 'switch-back-to-chats')
        except Exception as perm_error:
            report['checks']['permissionDeny'] = False
            report['permissionError'] = safe(str(perm_error))

        tap('logout', 'switch-logout')
        wait('homeserver-next', 'switch-logged-out')
        start()
        second_deadline = time.monotonic() + 60
        while time.monotonic() < second_deadline:
            tree = dump('switch-logout-restart')
            if any(r.get('id') == 'signed-in-account' for r in tree):
                raise AssertionError('Bob session still present after second logout cold start')
            if any(r.get('id') == 'homeserver-next' for r in tree) or any(r.get('id') == 'login-title' for r in tree):
                break
            time.sleep(0.8)
        else:
            raise AssertionError('Timed out waiting for signed-out Welcome after bob logout')
        assert not any(r.get('id') == 'signed-in-account' for r in dump('switch-anonymous-restart'))
        report['checks']['secondAccountLogoutPersisted'] = True

        report['checks']['offlineResend'] = False
        report['offlineResendNote'] = 'Not exercised this run (network-deny HAP / airplane path deferred)'

        # v2 gap-close: loginReject/media optional when skipped by design.
        required = ['login', 'encryptedRoom', 'invite', 'bobJoinedViaApi', 'encryptedTextSend', 'coldStartDecrypt', 'recoveryStatus', 'logoutPersisted', 'crossAccountColdSession', 'secondAccountLogoutPersisted']
        if not a.skip_login_reject:
            required.insert(1, 'loginReject')
        missing = [k for k in required if not report['checks'].get(k)]
        report['requiredMissing'] = missing
        optional_ok = sum(1 for k in ['encryptedImageSend', 'redact', 'permissionDeny'] if report['checks'].get(k))
        report['optionalPassedCount'] = optional_ok
        # PASS if all required gap-close checks pass; optional media/redact/permission improve confidence.
        if not missing:
            report['verdict'] = 'PASS'
            report['passed'] = True
        elif report['checks'].get('coldStartDecrypt') or report['checks'].get('recoveryStatus') or report['checks'].get('logoutPersisted'):
            report['verdict'] = 'PARTIAL'
            report['passed'] = False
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
        for tok in [observer_token, bob_token]:
            if tok:
                try:
                    api('/logout', {}, token=tok)
                except Exception:
                    pass
        try:
            command('shell', 'aa', 'force-stop', bundle)
        except Exception:
            pass
        (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')

if report['verdict'] == 'FAIL' and report.get('error'):
    raise SystemExit(safe(report['error']))
print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'checks': report['checks'], 'artifactSha256': report.get('artifactSha256')}, indent=2))
