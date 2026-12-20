"""Native Android short-description publish against the private MediaWiki loopback service."""
import argparse, hashlib, http.cookiejar, json, os, pathlib, re, shlex, subprocess, sys, time, urllib.parse, urllib.request, xml.etree.ElementTree as ET
ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import android_sdk
from ltb_filelock import LOCK_EX, flock, lock_path

p = argparse.ArgumentParser()
p.add_argument('--build-report', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--serial', default='emulator-5554')
p.add_argument('--probe', action='store_true')
a = p.parse_args()
out = a.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
package = 'org.wikipedia.integration'
adb = str(android_sdk() / 'platform-tools/adb.exe')
password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()
report = {
    'passed': False, 'agentResult': False, 'platform': 'android',
    'kind': 'real-vendor-service-native-ui', 'feature': 'english-short-description', 'steps': [],
    'probeOnly': a.probe,
}

def safe(text):
    return text.replace(password, '[redacted]')

def command(*values, timeout=60):
    args = [adb, '-s', a.serial, *values] if values[0] != 'shell' else [adb, '-s', a.serial, 'shell', shlex.join(values[1:])]
    r = subprocess.run(args, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
    if r.returncode:
        raise RuntimeError(safe(r.stdout + r.stderr))
    return r.stdout

def dump(name):
    remote = '/data/local/tmp/wiki-description-' + str(os.getpid()) + '.xml'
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

def found(tree, value, field=None):
    nodes = []
    for n in tree.iter('node'):
        if n.get('enabled') != 'true':
            continue
        if field:
            if n.get(field) == value:
                nodes.append(n)
            continue
        if value in [n.get('resource-id'), n.get('text'), n.get('content-desc')]:
            nodes.append(n)
    return nodes

def wait(value, name, timeout=90, field=None):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = dump(name)
        items = found(tree, value, field)
        if items:
            return items
        time.sleep(1)
    raise AssertionError('Timed out: ' + value)

def tap_node(node, name, text=None):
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
        'name': name, 'selector': node.get('resource-id') or node.get('text') or node.get('content-desc'),
        'bounds': node.get('bounds'), 'realUi': True, 'input': text is not None,
    })
    time.sleep(0.7)

def tap(value, name, text=None, field=None):
    nodes = wait(value, name + '-before', field=field)
    clickable = [n for n in nodes if n.get('clickable') == 'true']
    if len(clickable) == 1:
        nodes = clickable
    assert len(nodes) == 1, (value, len(nodes), [(n.get('resource-id'), n.get('text'), n.get('clickable')) for n in nodes])
    node = nodes[0]
    if text is not None:
        inputs = [n for n in node.iter('node') if n.get('class') == 'android.widget.EditText']
        if len(inputs) == 1:
            node = inputs[0]
    tap_node(node, name, text)

def capture(name):
    command('shell', 'screencap', '-p', '/sdcard/wiki-description.png')
    command('pull', '/sdcard/wiki-description.png', str(out / (name + '.png')))

def start():
    command('shell', 'am', 'force-stop', package)
    result = command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
    assert 'Error:' not in result
    time.sleep(3)
    tree = dump('startup-permissions')
    if found(tree, 'com.android.permissioncontroller:id/permission_allow_button'):
        tap('com.android.permissioncontroller:id/permission_allow_button', 'allow-notifications')
        command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        time.sleep(2)

def api(params, post=False):
    query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
    url = 'http://127.0.0.1:18765/w/api.php'
    request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None)
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)

def ensure_fixture(title):
    jar = urllib.request.HTTPCookieProcessor()
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), jar)
    def call(params, post=False):
        query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
        url = 'http://127.0.0.1:18765/w/api.php'
        request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None)
        with opener.open(request, timeout=30) as response:
            return json.load(response)
    token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
    result = call({
        'action': 'clientlogin', 'username': 'MigrationAdmin', 'password': password,
        'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/',
    }, True)
    assert result['clientlogin']['status'] == 'PASS'
    csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
    text = '{{Short description|Old planet}}\nPrivate description native fixture lead.\n'
    edited = call({
        'action': 'edit', 'title': title, 'text': text,
        'summary': 'Private description native fixture', 'token': csrf,
    }, True)
    assert edited.get('edit', {}).get('result') == 'Success'
    return {'title': title, 'revision': edited['edit']['newrevid']}

def login_migration_admin():
    tap(package + ':id/nav_tab_more', 'more')
    tree = dump('more')
    if found(tree, 'MigrationAdmin'):
        capture('authenticated')
        report['steps'].append({'name': 'already-authenticated', 'selector': 'MigrationAdmin', 'realUi': True})
        return
    if not found(tree, 'Log in / join Wikipedia') and not found(tree, package + ':id/main_drawer_login_button'):
        # Signed in as someone else; force a clean account state.
        tap('Settings', 'settings')
        for attempt in range(18):
            tree = dump('settings-scroll-' + str(attempt))
            if found(tree, package + ':id/logoutButton'):
                break
            scroll = next((n for n in tree.iter('node') if n.get('scrollable') == 'true'), None)
            assert scroll is not None, 'Settings cannot scroll to logout'
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', scroll.get('bounds')))
            command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y2 - 100), str((x1 + x2) // 2), str(y1 + 100), '400')
            time.sleep(0.5)
        tap(package + ':id/logoutButton', 'logout')
        tap('android:id/button1', 'confirm-logout')
        wait(package + ':id/nav_tab_more', 'logout-home')
        time.sleep(2)
        start()
        tree = dump('home-after-logout')
        if found(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip-after-logout')
            time.sleep(1)
        if found(tree, package + ':id/closeButton'):
            tap(package + ':id/closeButton', 'close-intro-after-logout')
        tap(package + ':id/nav_tab_more', 'anonymous-more')
        tree = dump('more-anonymous')
    if found(tree, package + ':id/main_drawer_login_button'):
        tap(package + ':id/main_drawer_login_button', 'login-entry')
    else:
        tap('Log in / join Wikipedia', 'login-entry')
    time.sleep(1)
    entry = dump('account-entry')
    if found(entry, package + ':id/create_account_login_button'):
        tap(package + ':id/create_account_login_button', 'existing-account')
    wait(package + ':id/login_username_text', 'login')
    tap(package + ':id/login_username_text', 'username', 'MigrationAdmin')
    tap(package + ':id/login_password_input', 'password', password)
    tap(package + ':id/login_button', 'login-submit')
    deadline = time.monotonic() + 90
    while time.monotonic() < deadline:
        tree = dump('authenticated')
        if found(tree, 'com.android.permissioncontroller:id/permission_allow_button'):
            tap('com.android.permissioncontroller:id/permission_allow_button', 'allow-notifications')
            continue
        if found(tree, package + ':id/nav_tab_more'):
            break
        errors = found(tree, package + ':id/view_wiki_error_text')
        if errors:
            capture('authenticated-error')
            raise AssertionError(errors[0].get('text'))
        time.sleep(1)
    assert found(tree, package + ':id/nav_tab_more'), 'Login did not return to main screen'
    capture('authenticated')
    tap(package + ':id/nav_tab_more', 'authenticated-more')
    assert found(dump('authenticated-identity'), 'MigrationAdmin'), 'Authenticated account name missing'

def open_fixture(title):
    # Prefer in-app search so language/site routing matches the bound WikiSite.
    start()
    tree = dump('home-after-login')
    if found(tree, package + ':id/fragment_onboarding_skip_button'):
        tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding-again')
        time.sleep(1)
        tree = dump('home-after-skip')
    if found(tree, package + ':id/closeButton'):
        tap(package + ':id/closeButton', 'close-introduction-again')
    tree = dump('home-for-search')
    if found(tree, package + ':id/nav_tab_search'):
        tap(package + ':id/nav_tab_search', 'search-tab')
    elif found(tree, package + ':id/search_card'):
        tap(package + ':id/search_card', 'open-search-card-home')
    else:
        tap(package + ':id/nav_tab_explore', 'explore-for-search')
        tap(package + ':id/search_card', 'open-search-card')
    tree = dump('search-tab')
    if found(tree, package + ':id/search_card') and not found(tree, package + ':id/search_src_text'):
        tap(package + ':id/search_card', 'open-search')
    wait(package + ':id/search_src_text', 'search-ready')
    tap(package + ':id/search_src_text', 'search-title', title)
    deadline = time.monotonic() + 60
    matches = []
    while time.monotonic() < deadline and not matches:
        tree = dump('search-results')
        matches = [
            n for n in tree.iter('node')
            if n.get('text') == title and n.get('resource-id') != package + ':id/search_src_text' and n.get('enabled') == 'true'
        ]
        if not matches:
            time.sleep(1)
    assert matches, 'Fixture title not visible in search'
    tap_node(matches[0], 'open-fixture')
    wait(package + ':id/page_save', 'reader-ready', timeout=120)
    capture('reader')

def dismiss_description_tutorial():
    tree = dump('description-tutorial-check')
    # Tutorial uses onboarding-style pages with a final "Start editing" control.
    for attempt in range(8):
        tree = dump('description-tutorial-' + str(attempt))
        if found(tree, package + ':id/view_description_edit_text') or found(tree, package + ':id/view_description_edit_save_button'):
            return
        if found(tree, 'Start editing'):
            tap('Start editing', 'tutorial-start')
            time.sleep(1)
            return
        if found(tree, package + ':id/fragment_onboarding_forward_button'):
            tap(package + ':id/fragment_onboarding_forward_button', 'tutorial-forward-' + str(attempt))
            continue
        if found(tree, 'Continue'):
            tap('Continue', 'tutorial-continue-' + str(attempt))
            continue
        time.sleep(1)

def open_description_editor():
    # Prefer the accessible description CTA (private REST facade / PCS pencil / popup).
    for attempt in range(12):
        tree = dump('reader-edit-search-' + str(attempt))
        if found(tree, package + ':id/view_description_edit_text') or found(tree, package + ':id/view_description_edit_save_button'):
            return
        for label in (
            'Edit article description',
            'Add article description',
            'pcs-edit-section-title-description',
        ):
            hits = found(tree, label)
            if not hits:
                continue
            tap_node(hits[0], 'reader-edit-entry-' + label.replace(' ', '-'))
            time.sleep(1.2)
            tree = dump('after-edit-entry')
            # PopupMenu from section-0 pencil exposes the same label again.
            menu = [n for n in found(tree, 'Edit article description') if n.get('class', '').endswith('TextView') or n.get('clickable') == 'true']
            if menu and not found(tree, package + ':id/view_description_edit_text'):
                # If the tapped node only opened a popup, choose the description action.
                if len(found(tree, 'Edit article description')) >= 1 and found(tree, 'Edit lead section'):
                    tap('Edit article description', 'choose-edit-description')
            return
        web = next((n for n in tree.iter('node') if n.get('class') == 'android.webkit.WebView'), None)
        if web is not None:
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', web.get('bounds')))
            # Private facade places the CTA near the top of the article body.
            for dx, dy in ((x1 + 220, y1 + 220), (x1 + 280, y1 + 280), (x2 - 90, y1 + 120), (x2 - 140, y1 + 180)):
                if dx <= x1 or dy <= y1 or dx >= x2 or dy >= y2:
                    continue
                command('shell', 'input', 'tap', str(dx), str(dy))
                report['steps'].append({'name': 'webview-description-cta-try', 'bounds': f'[{dx},{dy}]', 'realUi': True})
                time.sleep(1)
                tree = dump('webview-edit-after')
                if found(tree, package + ':id/view_description_edit_text') or found(tree, 'Start editing') or found(tree, package + ':id/fragment_onboarding_forward_button'):
                    return
                if found(tree, 'Edit article description') and found(tree, 'Edit lead section'):
                    tap('Edit article description', 'choose-edit-description')
                    return
            command('shell', 'input', 'swipe', str((x1 + x2) // 2), str(y1 + 160), str((x1 + x2) // 2), str(y2 - 200), '400')
            time.sleep(0.5)
    raise AssertionError('Could not open DescriptionEdit UI from reader')

(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
receipt = json.loads(a.build_report.read_text(encoding='utf8'))
assert receipt['passed']
apk = pathlib.Path(receipt['artifact']['path'])
assert hashlib.sha256(apk.read_bytes()).hexdigest() == receipt['artifact']['sha256']
report['artifact'] = receipt['artifact']
(out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')

fixture_title = 'Android description native ' + str(int(time.time()))
fixture = ensure_fixture(fixture_title)
(out / 'fixture.json').write_text(json.dumps(fixture, indent=2), encoding='utf8')
report['fixture'] = fixture

with lock_path('ltb-android-device-' + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock, LOCK_EX)
    try:
        command('reverse', 'tcp:' + str(receipt.get('reversePort', 80)), 'tcp:18765')
        report['install'] = command('install', '-r', str(apk), timeout=180)
        assert 'Success' in report['install']
        start()
        tree = dump('launch')
        if found(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip')
            time.sleep(2)
            tree = dump('home')
        if found(tree, package + ':id/closeButton'):
            tap(package + ':id/closeButton', 'close-introduction')
            tree = dump('home-ready')
        capture('home')
        login_migration_admin()
        open_fixture(fixture_title)
        if a.probe:
            tree = dump('probe-reader')
            report['observedControls'] = [
                {k: n.get(k) for k in ['resource-id', 'text', 'content-desc', 'class', 'bounds']}
                for n in tree.iter('node')
                if n.get('text') or n.get('content-desc') or 'WebView' in (n.get('class') or '')
            ]
            capture('probe-reader')
            report['passed'] = True
        else:
            open_description_editor()
            dismiss_description_tutorial()
            wait(package + ':id/view_description_edit_text', 'description-screen', timeout=90)
            capture('description-screen')
            tap(package + ':id/view_description_edit_text', 'description-input', 'Third planet from the Sun')
            wait(package + ':id/view_description_edit_save_button', 'publish-ready')
            # First Publish opens review; second Publish submits.
            tap(package + ':id/view_description_edit_save_button', 'publish-review')
            time.sleep(1)
            wait(package + ':id/view_description_edit_save_button', 'publish-confirm-ready')
            tap(package + ':id/view_description_edit_save_button', 'publish-click')
            # Optional success screen.
            deadline = time.monotonic() + 60
            while time.monotonic() < deadline:
                tree = dump('publish-result')
                if found(tree, package + ':id/view_description_edit_success_done_button'):
                    tap(package + ':id/view_description_edit_success_done_button', 'success-done')
                    break
                if found(tree, package + ':id/page_save'):
                    break
                errors = found(tree, package + ':id/view_wiki_error_text')
                if errors:
                    capture('publish-error')
                    raise AssertionError(errors[0].get('text'))
                time.sleep(1)
            time.sleep(2)
            source = api({
                'action': 'query', 'titles': fixture_title, 'prop': 'revisions',
                'rvslots': 'main', 'rvprop': 'content|comment|ids', 'rvsection': '0',
            })
            page = source['query']['pages'][0]
            text = page['revisions'][0]['slots']['main']['content']
            comment = page['revisions'][0].get('comment') or ''
            assert '{{Short description|Third planet from the Sun}}' in text
            assert 'Old planet' not in text
            assert 'Updated short description' in comment
            report['serverConfirmed'] = {'revision': page['revisions'][0]['revid'], 'summary': comment}
            capture('published')
            report['passed'] = True
    except Exception as error:
        report['error'] = safe(str(error))
        try:
            dump('failure'); capture('failure')
        except Exception:
            pass
        raise
    finally:
        command('shell', 'am', 'force-stop', package)
        (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

print(json.dumps({k: report[k] for k in ['passed', 'error', 'serverConfirmed', 'artifact', 'probeOnly'] if k in report}, ensure_ascii=False))
