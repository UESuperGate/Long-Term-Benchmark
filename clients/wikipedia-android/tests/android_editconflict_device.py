"""Android native edit-conflict dialog against private MediaWiki (baserevid stale)."""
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
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import android_sdk

p = argparse.ArgumentParser()
p.add_argument('--build-report', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--serial', default='emulator-5554')
a = p.parse_args()
out = a.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)

package = 'org.wikipedia.integration'
adb = str(android_sdk() / 'platform-tools/adb.exe')
password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()
report = {
    'passed': False,
    'agentResult': False,
    'platform': 'android',
    'kind': 'real-vendor-service-native-ui',
    'feature': 'editconflict-native-dialog',
    'steps': [],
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
    remote = '/data/local/tmp/wiki-editconflict-' + str(os.getpid()) + '.xml'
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
        command('shell', 'input', 'keycombination', '113', '29')  # CTRL+A
        command('shell', 'input', 'keyevent', '67')  # DEL
        command('shell', 'input', 'text', text.replace(' ', '%s'))
        ime = command('shell', 'dumpsys', 'input_method')
        if 'mInputShown=true' in ime or 'mIsInputViewShown=true' in ime:
            command('shell', 'input', 'keyevent', '4')
    report['steps'].append({
        'name': name,
        'selector': node.get('resource-id') or node.get('text') or node.get('content-desc'),
        'bounds': node.get('bounds'),
        'realUi': True,
        'input': text is not None,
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
    command('shell', 'screencap', '-p', '/sdcard/wiki-editconflict.png')
    command('pull', '/sdcard/wiki-editconflict.png', str(out / (name + '.png')))


def start():
    command('shell', 'am', 'force-stop', package)
    result = command(
        'shell', 'am', 'start', '-W',
        '-a', 'android.intent.action.MAIN',
        '-c', 'android.intent.category.LAUNCHER',
        '-n', package + '/org.wikipedia.main.MainActivity',
        '--activity-clear-task',
    )
    assert 'Error:' not in result
    time.sleep(3)
    tree = dump('startup-permissions')
    if found(tree, 'com.android.permissioncontroller:id/permission_allow_button'):
        tap('com.android.permissioncontroller:id/permission_allow_button', 'allow-notifications')
        command(
            'shell', 'am', 'start', '-W',
            '-n', package + '/org.wikipedia.main.MainActivity',
            '--activity-clear-task',
        )
        time.sleep(2)
    # Last-read article restore can skip the tabbed home; back out until tabs appear.
    for attempt in range(8):
        tree = dump('home-recover-' + str(attempt))
        if found(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding-recover')
            continue
        if found(tree, package + ':id/closeButton'):
            tap(package + ':id/closeButton', 'close-intro-recover')
            continue
        if found(tree, package + ':id/nav_tab_more') or found(tree, package + ':id/nav_tab_explore'):
            return
        command('shell', 'input', 'keyevent', '4')
        time.sleep(0.7)
    tree = dump('home-recover-final')
    if not (found(tree, package + ':id/nav_tab_more') or found(tree, package + ':id/nav_tab_explore')):
        # Fall back to explore via toolbar search dismissal path.
        if found(tree, package + ':id/page_toolbar_button_search'):
            tap(package + ':id/page_toolbar_button_search', 'toolbar-search-from-article')
            time.sleep(1)
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.5)
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.5)


def mw_session():
    jar = urllib.request.HTTPCookieProcessor()
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), jar)

    def call(params, post=False):
        query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
        url = 'http://127.0.0.1:18765/w/api.php'
        request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None)
        with opener.open(request, timeout=60) as response:
            return json.load(response)

    token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
    result = call({
        'action': 'clientlogin', 'username': 'MigrationAdmin', 'password': password,
        'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/',
    }, True)
    assert result['clientlogin']['status'] == 'PASS', result
    csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
    return call, csrf


def seed_fixture(title):
    call, csrf = mw_session()
    text = '== Lead ==\nPrivate editconflict native fixture body.\n'
    edited = call({
        'action': 'edit', 'title': title, 'text': text,
        'summary': 'seed editconflict native fixture', 'token': csrf, 'createonly': '1', 'assert': 'user',
    }, True)
    assert edited.get('edit', {}).get('result') == 'Success', edited
    return {
        'title': title,
        'baserevid': edited['edit']['newrevid'],
        'seed': text,
        'call': call,
        'csrf': csrf,
    }


def winning_edit(fixture):
    winner = fixture['call']({
        'action': 'edit',
        'title': fixture['title'],
        'text': fixture['seed'] + '<!--winner-native-->\n',
        'summary': 'winning concurrent edit for native conflict',
        'token': fixture['csrf'],
        'baserevid': str(fixture['baserevid']),
        'assert': 'user',
    }, True)
    assert winner.get('edit', {}).get('result') == 'Success', winner
    fixture['winner_revid'] = winner['edit']['newrevid']
    (out / 'winning-edit.json').write_text(safe(json.dumps(winner, indent=2)), encoding='utf8')
    return fixture


def ensure_home_tabs():
    for attempt in range(10):
        tree = dump('ensure-home-' + str(attempt))
        if found(tree, package + ':id/nav_tab_more'):
            return
        if found(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip-home-' + str(attempt))
            continue
        if found(tree, package + ':id/closeButton'):
            tap(package + ':id/closeButton', 'close-home-' + str(attempt))
            continue
        command('shell', 'input', 'keyevent', '4')
        time.sleep(0.6)
    wait(package + ':id/nav_tab_more', 'home-tabs', timeout=30)


def login_migration_admin():
    ensure_home_tabs()
    tap(package + ':id/nav_tab_more', 'more')
    tree = dump('more')
    if found(tree, 'MigrationAdmin'):
        capture('authenticated')
        report['steps'].append({'name': 'already-authenticated', 'selector': 'MigrationAdmin', 'realUi': True})
        return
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
    tree = dump('authenticated-wait')
    while time.monotonic() < deadline:
        tree = dump('authenticated')
        if found(tree, 'com.android.permissioncontroller:id/permission_allow_button'):
            tap('com.android.permissioncontroller:id/permission_allow_button', 'allow-notifications')
            continue
        if found(tree, package + ':id/nav_tab_more'):
            break
        time.sleep(1)
    assert found(tree, package + ':id/nav_tab_more'), 'Login did not return to main screen'
    capture('authenticated')


def open_fixture(title):
    start()
    tree = dump('home-after-login')
    if found(tree, package + ':id/fragment_onboarding_skip_button'):
        tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding')
        time.sleep(1)
    if found(dump('home-intro'), package + ':id/closeButton'):
        tap(package + ':id/closeButton', 'close-introduction')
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


def open_introduction_editor():
    for attempt in range(14):
        tree = dump('reader-edit-search-' + str(attempt))
        if found(tree, package + ':id/edit_section_text'):
            return
        for label in ('Edit introduction', 'Edit article', 'menu_edit_article'):
            hits = found(tree, label)
            if hits:
                tap_node(hits[0], 'reader-edit-' + label.replace(' ', '-'))
                time.sleep(1.2)
                tree = dump('after-edit-entry')
                if found(tree, 'Edit introduction') and found(tree, 'Edit article description'):
                    tap('Edit introduction', 'choose-edit-introduction')
                if found(dump('editor-check'), package + ':id/edit_section_text'):
                    return
        if found(tree, package + ':id/page_toolbar_button_show_overflow_menu'):
            tap(package + ':id/page_toolbar_button_show_overflow_menu', 'overflow-' + str(attempt))
            time.sleep(0.8)
            tree = dump('overflow-menu')
            for label in ('Edit article', 'Edit introduction'):
                if found(tree, label):
                    tap(label, 'overflow-' + label.replace(' ', '-'))
                    time.sleep(1)
                    if found(dump('after-overflow-edit'), package + ':id/edit_section_text'):
                        return
            command('shell', 'input', 'keyevent', '4')
        web = next((n for n in tree.iter('node') if n.get('class') == 'android.webkit.WebView'), None)
        if web is not None:
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', web.get('bounds')))
            for dx, dy in ((x2 - 90, y1 + 120), (x1 + 220, y1 + 220), (x2 - 140, y1 + 180)):
                if not (x1 < dx < x2 and y1 < dy < y2):
                    continue
                command('shell', 'input', 'tap', str(dx), str(dy))
                report['steps'].append({'name': 'webview-edit-cta-try', 'bounds': f'[{dx},{dy}]', 'realUi': True})
                time.sleep(1)
                tree = dump('webview-edit-after')
                if found(tree, 'Edit introduction'):
                    tap('Edit introduction', 'choose-edit-introduction-popup')
                if found(dump('editor-after-webview'), package + ':id/edit_section_text'):
                    return
        time.sleep(0.5)
    raise AssertionError('Could not open EditSectionActivity from reader')


def dismiss_edit_notices():
    tree = dump('edit-notices-check')
    if found(tree, package + ':id/editNoticeCloseButton'):
        tap(package + ':id/editNoticeCloseButton', 'dismiss-edit-notices')
    elif found(tree, 'Got it') or found(tree, 'OK'):
        for label in ('Got it', 'OK'):
            if found(tree, label):
                tap(label, 'dismiss-notice-' + label)
                break


def publish_with_conflict():
    wait(package + ':id/edit_section_text', 'editor-ready', timeout=120)
    dismiss_edit_notices()
    capture('editor-before-edit')
    # Append distinct loser marker without wiping seed (select-all can be flaky).
    editor = found(dump('editor'), package + ':id/edit_section_text')[0]
    x1, y1, x2, y2 = map(int, re.findall(r'\d+', editor.get('bounds')))
    command('shell', 'input', 'tap', str((x1 + x2) // 2), str(min(y2 - 40, y1 + 120)))
    time.sleep(0.3)
    command('shell', 'input', 'text', '%s<!--loser-native-->')
    report['steps'].append({'name': 'append-loser-marker', 'realUi': True, 'input': True})
    time.sleep(0.8)
    # Hide keyboard so action bar Next is reachable.
    command('shell', 'input', 'keyevent', '4')
    time.sleep(0.5)

    # Next -> preview (private REST may 404 transform; Preview chrome is enough to proceed to save).
    if found(dump('before-next'), package + ':id/edit_actionbar_button_text'):
        tap(package + ':id/edit_actionbar_button_text', 'next-to-preview')
    else:
        tap('Next', 'next-to-preview')
    deadline = time.monotonic() + 120
    preview_ok = False
    while time.monotonic() < deadline:
        tree = dump('preview-ready')
        if (
            found(tree, package + ':id/edit_preview_webview')
            or found(tree, package + ':id/edit_preview_container')
            or (found(tree, 'Preview') and found(tree, package + ':id/edit_actionbar_button_text'))
        ):
            preview_ok = True
            break
        time.sleep(1)
    assert preview_ok, 'Preview step did not open'
    capture('preview')

    # Next -> summary
    if found(dump('before-summary'), package + ':id/edit_actionbar_button_text'):
        tap(package + ':id/edit_actionbar_button_text', 'next-to-summary')
    else:
        tap('Next', 'next-to-summary')
    time.sleep(1)
    tree = dump('summary')
    if found(tree, 'Fixed typo'):
        tap('Fixed typo', 'summary-typo-tag')
    elif found(tree, package + ':id/edit_summary_tag_other'):
        tap(package + ':id/edit_summary_tag_other', 'summary-other')
    capture('summary')

    # Concurrent winner before Publish (app still holds stale baserevid).
    return True


(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
receipt = json.loads(a.build_report.read_text(encoding='utf8'))
assert receipt['passed']
apk = pathlib.Path(receipt['artifact']['path'])
assert hashlib.sha256(apk.read_bytes()).hexdigest() == receipt['artifact']['sha256']
report['artifact'] = receipt['artifact']
(out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')

try:
    title = 'Edit conflict native ' + str(int(time.time()))
    fixture = seed_fixture(title)
    report['fixture'] = {'title': title, 'baserevid': fixture['baserevid']}
    report['steps'].append({'name': 'seed', 'title': title, 'baserevid': fixture['baserevid']})

    start()
    tree = dump('home')
    if found(tree, package + ':id/fragment_onboarding_skip_button'):
        tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding-initial')
    if found(dump('home2'), package + ':id/closeButton'):
        tap(package + ':id/closeButton', 'close-intro-initial')
    login_migration_admin()
    open_fixture(title)
    open_introduction_editor()
    publish_with_conflict()
    fixture = winning_edit(fixture)
    report['steps'].append({
        'name': 'winning-edit',
        'newrevid': fixture['winner_revid'],
        'baserevid': fixture['baserevid'],
    })

    # Publish stale edit
    if found(dump('before-publish'), package + ':id/edit_actionbar_button_text'):
        tap(package + ':id/edit_actionbar_button_text', 'publish-stale')
    else:
        tap('Publish', 'publish-stale')

    deadline = time.monotonic() + 90
    conflict = False
    while time.monotonic() < deadline:
        tree = dump('conflict-wait')
        if found(tree, 'Edit conflict'):
            conflict = True
            capture('edit-conflict-dialog')
            report['steps'].append({'name': 'editconflict-dialog', 'title': 'Edit conflict', 'realUi': True})
            if found(tree, 'OK') or found(tree, 'android:id/button1'):
                if found(tree, 'OK'):
                    tap('OK', 'dismiss-conflict')
                else:
                    tap('android:id/button1', 'dismiss-conflict')
            break
        err = found(tree, package + ':id/view_wiki_error_text')
        if err:
            capture('publish-error')
            raise AssertionError('Unexpected error instead of conflict: ' + (err[0].get('text') or ''))
        time.sleep(1)
    assert conflict, 'Edit conflict dialog not shown'
    report['editconflictSurfaced'] = True
    report['passed'] = True
except Exception as error:
    try:
        capture('failure')
    except Exception:
        pass
    report['error'] = safe(str(error))

(out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps({'passed': report['passed'], 'error': report.get('error'), 'evidence': str(out)}, indent=2))
raise SystemExit(0 if report['passed'] else 1)
