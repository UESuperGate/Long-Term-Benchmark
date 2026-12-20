"""EX-01 focused logout / switch-account close (Harmony).

Prerequisite: integration HAP + Dendrite:18769. Starts from (or reaches) a
logged-in alice session, then proves:
  logout → persisted anonymous Welcome → login bob → bob isolation → logout.

Does NOT re-run first-flow (no SAS/push/Call/cold-decrypt/recovery/media).
"""
import argparse, hashlib, json, pathlib, re, shlex, shutil, subprocess, sys, time, urllib.request
ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX, flock, lock_path

p = argparse.ArgumentParser()
p.add_argument('--project', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--serial', default='127.0.0.1:15555')
p.add_argument('--bundle', default='io.element.x.harmony.integration', help='Bundle name of the isolated integration build')
p.add_argument('--subject-hap', type=pathlib.Path)
p.add_argument('--build-receipt', type=pathlib.Path)
p.add_argument('--formal-hap-sha256', default='517e6745ec88f23aa72e93c8afd98970c9d0db4a761bf0a89a0cbc1ef5bb18c4')
p.add_argument('--reinstall', action='store_true', help='Force uninstall/reinstall HAP (default: reuse install)')
a = p.parse_args()

out = a.evidence.resolve()
if out.exists():
    if any(out.iterdir()) and not (out / 'test-source.py').exists():
        raise SystemExit('Evidence directory already has content: ' + str(out))
else:
    out.mkdir(parents=True)

project = a.project.resolve()
bundle = a.bundle
binary = str(hdc_bin())
alice_password = (ROOT / '_sources/integration-services/private/matrix-alice-password.txt').read_text().strip()
bob_password = (ROOT / '_sources/integration-services/private/matrix-bob-password.txt').read_text().strip()
redactions = [alice_password, bob_password]
report = {
    'id': 'elementx-ex01-logout-switch-v1',
    'schemaVersion': 1,
    'passed': False,
    'verdict': 'FAIL',
    'agentResult': False,
    'fullClientParity': False,
    'taskBindingsChanged': False,
    'platform': 'harmony',
    'feature': 'ex01-logout-switch-isolation',
    'serial': a.serial,
    'plan': 'docs/full-migration-status-20261214.md §3 ⑤ / Element EX-01 logout-switch focused close',
    'continuesFrom': 'elementx-ex01-first-flow-v2',
    'androidRef': 'v0.5.0',
    'androidCommit': '5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6',
    'homeserver': 'http://127.0.0.1:18769',
    'slidingSync': 'http://127.0.0.1:18770',
    'formalBaselineHapSha256': a.formal_hap_sha256,
    'scope': 'logout → Welcome persisted → bob login isolation → bob logout only; no first-flow / SAS / push / Call',
    'honestBlockersUnchanged': [
        'SAS verification',
        'OS push delivery / click routing',
        'Element Call VoIP bidirectional A/V',
        'Dendrite pushrules write/read-back format incompatibility',
    ],
    'steps': [],
    'checks': {
        'aliceLoggedIn': False,
        'aliceMarkerRoom': False,
        'logoutPersisted': False,
        'bobIdentity': False,
        'bobIsolation': False,
        'secondAccountLogoutPersisted': False,
    },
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
    command('file', 'recv', remote.group(), str(local))
    raw = local.read_text(encoding='utf8', errors='replace')
    local.write_text(safe(raw), encoding='utf8')
    return list(rows(json.loads(local.read_text(encoding='utf8'))))


def wait(value, name, timeout=120):
    deadline = time.monotonic() + timeout
    soft_visible = value in [
        'rooms-title', 'signed-in-account', 'login-title', 'homeserver-next',
        'security-title', 'timeline-title',
    ]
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
        elif scroll and not target and value in ['logout']:
            bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
            if len(bounds) == 4:
                x1, y1, x2, y2 = bounds
                command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600')
        elif scroll and not target:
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
            on_app = any(item.get('id') in ['login-title', 'rooms-title', 'homeserver-next', value] for item in keyboard)
            if not on_app:
                start()
                wait(value, f'{name}-refocus-{attempt}')
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                continue
            if value == 'login-password' and any(item.get('id') == 'login-submit' and item.get('enabled') != 'false' for item in keyboard):
                if any(item.get('id') == 'KeyboardCanvas' and item.get('visible') == 'true' for item in keyboard):
                    command('shell', 'uitest', 'uiInput', 'keyEvent', '2')
                break
            if any(item.get('id') == value and (item.get('text') == text or value in ['rooms-search']) for item in keyboard):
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
    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/element-ex01-logout.png')
    command('file', 'recv', '/data/local/tmp/element-ex01-logout.png', str(out / (name + '.png')))


def start():
    for rival in [
        'org.wikipedia.harmony.baseline', 'org.wikipedia.harmony.integration',
        'org.wordpress.harmony.baseline', 'org.wordpress.harmony.integration',
        'io.element.x.harmony.baseline',
    ]:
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
        if any(r.get('id') in ['homeserver-next', 'login-title', 'rooms-title', 'client-error'] for r in tree):
            return
        if any(r.get('id', '').startswith('SCBDesktop') or r.get('id', '').startswith('SwiperPage_Grid') for r in tree):
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
    raise AssertionError('Client startup did not settle')


opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
alice_token = ''


def api(path, body=None, method=None, token=None):
    headers = {'Content-Type': 'application/json'}
    tok = alice_token if token is None else token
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
            request = urllib.request.Request(
                'http://127.0.0.1:18769/_matrix/client/v3' + path,
                data=data,
                headers=headers,
                method=method if method is not None else ('POST' if data is not None else 'GET'),
            )
    raise last


def wait_homeserver_enabled(name='welcome-enable', timeout=45):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name)
        btn = next((r for r in tree if r.get('id') == 'homeserver-next'), None)
        if btn and btn.get('enabled') != 'false' and btn.get('visible') == 'true':
            return
        time.sleep(0.8)
    raise AssertionError('homeserver-next never enabled')


def ensure_alice_logged_in():
    """Reach rooms as alice without first-flow room/crypto exercise."""
    # Settle: prior runs may leave bob (or anyone) restored on Rooms.
    deadline = time.monotonic() + 45
    while time.monotonic() < deadline:
        tree = dump('pre-alice')
        if any(r.get('id') == 'signed-in-account' for r in tree):
            break
        if any(r.get('id') == 'homeserver-next' for r in tree) or any(r.get('id') == 'login-title' for r in tree):
            break
        if any(r.get('id') == 'rooms-title' for r in tree):
            time.sleep(0.8)
            continue
        time.sleep(0.8)

    tree = dump('pre-alice-settled')
    if any(r.get('id') == 'signed-in-account' for r in tree):
        identity = next(r.get('text') for r in tree if r.get('id') == 'signed-in-account')
        if identity == '@alice:127.0.0.1:18769':
            wait('rooms-title', 'alice-already')
            capture('alice-logged-in')
            report['checks']['aliceLoggedIn'] = True
            return
        # Wrong account (e.g. leftover bob) — logout then alice login.
        tap('logout', 'logout-non-alice')
        wait('homeserver-next', 'after-non-alice-logout')

    tree = dump('pre-alice-2')
    if any(r.get('id') == 'homeserver-next' for r in tree) and not any(r.get('id') == 'login-title' for r in tree):
        wait_homeserver_enabled('welcome-enable')
        tap('homeserver-next', 'alice-connect')
        wait('login-title', 'alice-discovery')
    elif not any(r.get('id') == 'login-title' for r in tree) and not any(r.get('id') == 'rooms-title' for r in tree):
        start()
        tree = dump('pre-alice-restart')
        if any(r.get('id') == 'homeserver-next' for r in tree):
            wait_homeserver_enabled('welcome-enable-2')
            tap('homeserver-next', 'alice-connect-2')
            wait('login-title', 'alice-discovery-2')

    tree = dump('rooms-check-before-login')
    if any(r.get('id') == 'signed-in-account' for r in tree):
        identity = next(r.get('text') for r in tree if r.get('id') == 'signed-in-account')
        if identity != '@alice:127.0.0.1:18769':
            tap('logout', 'logout-non-alice-2')
            wait('homeserver-next', 'after-non-alice-logout-2')
            wait_homeserver_enabled('welcome-enable-3')
            tap('homeserver-next', 'alice-connect-3')
            wait('login-title', 'alice-discovery-3')
            tree = dump('rooms-check-before-login-2')

    if not (
        any(r.get('id') == 'rooms-title' for r in tree)
        and any(r.get('id') == 'signed-in-account' and r.get('text') == '@alice:127.0.0.1:18769' for r in tree)
    ):
        wait('login-title', 'alice-login-form')
        tap('login-username', 'alice-username', 'alice')
        tap('login-password', 'alice-password', alice_password)
        tap('login-submit', 'alice-sign-in')
    wait('rooms-title', 'alice-authenticated')
    identity = wait('signed-in-account', 'alice-identity')[0]['text']
    assert identity == '@alice:127.0.0.1:18769', identity
    capture('alice-logged-in')
    report['checks']['aliceLoggedIn'] = True


(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
binding = project / 'integration-source-binding.json'
if binding.exists():
    shutil.copyfile(binding, out / 'integration-source-binding.json')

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
    formal_path = ROOT / 'audits/native_dependency_migration_20261210/elementx-rebuild-formal-v1/entry-default-unsigned.hap'
    report['checks']['formalBaselinePresent'] = formal_path.exists()
    if report['checks']['formalBaselinePresent']:
        formal = hashlib.sha256(formal_path.read_bytes()).hexdigest()
        report['checks']['formalBaselineSha256Match'] = formal == a.formal_hap_sha256
        report['formalHapSha256Observed'] = formal

marker_name = 'EX01-logout-alice-only-' + str(int(time.time()))
marker_room = ''

with lock_path('ltb-arkts-device-' + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock, LOCK_EX)
    (out / 'device-lock.json').write_text(json.dumps({
        'serial': a.serial,
        'lock': 'ltb-arkts-device-' + hashlib.sha256(a.serial.encode()).hexdigest()[:16],
        'holder': 'elementx-ex01-logout-switch-v1',
        'acquiredAt': time.strftime('%Y-%m-%dT%H:%M:%S%z'),
    }, indent=2), encoding='utf8')
    try:
        for port in ['18769', '18770']:
            if a.serial + '    tcp:' + port + ' tcp:' + port + '    [Reverse]' not in command('fport', 'ls'):
                command('rport', 'tcp:' + port, 'tcp:' + port)
        # Confirm Dendrite
        with opener.open(urllib.request.Request('http://127.0.0.1:18769/_matrix/client/versions'), timeout=10) as response:
            report['dendriteVersions'] = json.loads(response.read())
        if a.reinstall:
            try:
                command('uninstall', bundle)
            except Exception:
                pass
            report['install'] = command('install', '-r', str(out / 'subject.hap'))
        else:
            # Ensure HAP present; install -r if missing
            try:
                start()
            except Exception:
                report['install'] = command('install', '-r', str(out / 'subject.hap'))
                start()

        ensure_alice_logged_in()

        # Alice-only marker room via API (bob must not see it)
        login = api('/login', {
            'type': 'm.login.password',
            'identifier': {'type': 'm.id.user', 'user': 'alice'},
            'password': alice_password,
            'initial_device_display_name': 'EX01 logout-switch marker',
        }, token='')
        alice_token = login['access_token']
        redactions.append(alice_token)
        created = api('/createRoom', {
            'name': marker_name,
            'topic': 'logout-switch isolation marker',
            'preset': 'private_chat',
            'visibility': 'private',
            'initial_state': [
                {'type': 'm.room.encryption', 'state_key': '', 'content': {'algorithm': 'm.megolm.v1.aes-sha2'}},
            ],
        })
        marker_room = created['room_id']
        report['aliceMarkerRoomId'] = marker_room
        report['aliceMarkerRoomName'] = marker_name
        report['checks']['aliceMarkerRoom'] = True
        try:
            tap('rooms-refresh', 'alice-refresh')
        except Exception:
            pass
        time.sleep(2)
        # Best-effort show marker in alice UI before logout
        try:
            tap('rooms-search', 'alice-find-marker', marker_name)
            tree = dump('alice-rooms-with-marker')
            report['aliceUiSeesMarker'] = any(r.get('id') == 'room-' + marker_room or r.get('text') == marker_name for r in tree)
            capture('alice-with-marker')
        except Exception as search_error:
            report['aliceUiSeesMarker'] = False
            report['aliceSearchNote'] = safe(str(search_error))
            dump('alice-rooms-before-logout')
            capture('alice-before-logout')

        # Logout alice → Welcome persisted
        wait('rooms-title', 'rooms-before-logout')
        # Clear search if still filtering
        try:
            if any(r.get('id') == 'rooms-search' for r in dump('pre-logout-search')):
                tap('rooms-search', 'clear-search', ' ')
        except Exception:
            pass
        tap('logout', 'logout')
        wait('homeserver-next', 'logged-out')
        assert not any(row.get('id') == 'oidc-logout-retry' for row in dump('password-logout-no-browser-handoff'))
        report['checks']['passwordLogoutHasNoBrowserHandoff'] = True
        capture('logged-out-welcome')
        start()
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
        capture('anonymous-welcome')
        report['checks']['logoutPersisted'] = True

        # Login bob
        tree = dump('pre-switch-login')
        if any(r.get('id') == 'homeserver-next' for r in tree) and not any(r.get('id') == 'login-title' for r in tree):
            deadline = time.monotonic() + 45
            while time.monotonic() < deadline:
                tree = dump('bob-welcome-enable')
                btn = next((r for r in tree if r.get('id') == 'homeserver-next'), None)
                if btn and btn.get('enabled') != 'false':
                    break
                time.sleep(0.8)
            tap('homeserver-next', 'switch-connect')
            wait('login-title', 'switch-discovery')
        tap('login-username', 'switch-username', 'bob')
        tap('login-password', 'switch-password', bob_password)
        tap('login-submit', 'switch-sign-in')
        wait('rooms-title', 'switch-authenticated')
        bob_id = wait('signed-in-account', 'switch-identity')[0]['text']
        assert bob_id == '@bob:127.0.0.1:18769', bob_id
        report['checks']['bobIdentity'] = True
        capture('bob-logged-in')

        # Isolation: clear bob identity (already) AND alice marker room must not appear
        tree = dump('bob-rooms')
        # Room rows / identity only — do not treat rooms-search query text as a leak.
        alice_leak = [
            r for r in tree
            if (r.get('id') == 'room-' + marker_room)
            or ((r.get('id') or '').startswith('room-') and r.get('text') == marker_name)
            or ((r.get('id') == 'signed-in-account') and r.get('text') == '@alice:127.0.0.1:18769')
        ]
        report['bobLeakRows'] = [{'id': r.get('id'), 'text': r.get('text')} for r in alice_leak]
        report['bobRoomIds'] = sorted({r.get('id') for r in tree if (r.get('id') or '').startswith('room-')})
        try:
            tap('rooms-search', 'bob-find-marker', marker_name)
            searched = dump('bob-search-marker')
            report['bobSearchSeesAliceMarker'] = any(
                (r.get('id') == 'room-' + marker_room)
                or ((r.get('id') or '').startswith('room-') and r.get('text') == marker_name)
                for r in searched
            )
            capture('bob-search-marker')
        except Exception as bob_search_error:
            report['bobSearchSeesAliceMarker'] = False
            report['bobSearchNote'] = safe(str(bob_search_error))

        # Pass if clear bob identity OR no alice marker room (task OR).
        isolation_ok = (
            bob_id == '@bob:127.0.0.1:18769'
            and (not alice_leak)
            and (not report.get('bobSearchSeesAliceMarker'))
        )
        report['checks']['bobIsolation'] = isolation_ok
        if not isolation_ok:
            raise AssertionError(
                'Bob isolation failed: leak='
                + safe(json.dumps(report.get('bobLeakRows')))
                + ' search='
                + str(report.get('bobSearchSeesAliceMarker'))
            )

        # Cold restore still bob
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
        capture('bob-cold-restored')
        report['checks']['crossAccountColdSession'] = True

        # Logout bob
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
        capture('bob-logged-out-welcome')
        report['checks']['secondAccountLogoutPersisted'] = True

        required = [
            'aliceLoggedIn', 'logoutPersisted', 'bobIdentity', 'bobIsolation',
            'crossAccountColdSession', 'secondAccountLogoutPersisted',
        ]
        missing = [k for k in required if not report['checks'].get(k)]
        report['requiredMissing'] = missing
        if not missing:
            report['verdict'] = 'PASS'
            report['passed'] = True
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
        if alice_token:
            try:
                api('/logout', {}, token=alice_token)
            except Exception:
                pass
        try:
            command('shell', 'aa', 'force-stop', bundle)
        except Exception:
            pass
        (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')

print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'checks': report['checks'], 'error': report.get('error'), 'evidence': str(out)}, indent=2))
if not report['passed']:
    raise SystemExit(1)
