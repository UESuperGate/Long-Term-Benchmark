"""Android ReadingLists UI against MW+RL router (mock_pass), bound to a build receipt.

adb reverse tcp:80 -> host :18776 (scripts/serve_mw_readinglists_router.py) so
WikiSite localhost keeps MW on 18765 while /api/rest_v1/data/lists* hits :18772.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import re
import shlex
import subprocess
import sys
import threading
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk
from readinglists_delete_retry_fixture import DeleteRetryStore
from serve_mw_readinglists_router import Router, ThreadingHTTPServer
from serve_readinglists_mock import start_server

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}

MOCK = 'http://127.0.0.1:18772'
ROUTER = 18776


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--build-report', type=pathlib.Path, required=True)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--article-membership', action='store_true', help='Also save a local article and delete it, requiring independent server readback')
    parser.add_argument('--delete-retry', action='store_true', help='Observe Android reconciliation after a committed delete returns an error')
    parser.add_argument('--add-auth-failure', action='store_true', help='Expire the controlled login bridge on the first article upload')
    args = parser.parse_args()
    if args.delete_retry and not args.article_membership:
        parser.error('--delete-retry requires --article-membership')
    if args.add_auth_failure and not args.delete_retry:
        parser.error('--add-auth-failure requires --delete-retry')
    fault = DeleteRetryStore(add_auth_failure=args.add_auth_failure) if args.delete_retry else None
    mock_url, router_port = MOCK, ROUTER
    if fault:
        mock_server, _, _ = start_server('127.0.0.1', 0, fault)
        mock_port = mock_server.server_address[1]

        class FaultRouter(Router):
            rl_port = mock_port

            def log_message(self, fmt, *values):
                pass  # Requests can contain CSRF tokens.

        router = ThreadingHTTPServer(('127.0.0.1', 0), FaultRouter)
        threading.Thread(target=router.serve_forever, daemon=True).start()
        mock_url = f'http://127.0.0.1:{mock_port}'
        router_port = router.server_address[1]

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = 'org.wikipedia.integration'
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    username = (ROOT / '_sources/integration-services/private/mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()

    stamp = str(int(time.time()))
    list_name = 'RLMockA ' + stamp[-6:]

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'readinglists-mock-ui',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'status': 'fail',
        'dualNativePass': False,
        'inventedPass': False,
        'fullClientParity': False,
        'steps': [],
        'behaviors': {
            'login': False,
            'listCreate': False,
            'listListUi': False,
            'syncEnabled': False,
            'mockReadback': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'routerPort': router_port,
        'mockService': {
            'name': 'readinglists-mock',
            'kind': 'http-mock',
            'endpoint': mock_url,
            'implements': ['readinglists/v1'],
            'script': 'scripts/serve_readinglists_mock.py',
            'router': 'scripts/serve_mw_readinglists_router.py',
        },
        'testAccount': username,
        'fixtures': {'listName': list_name},
    }
    if args.article_membership:
        report['behaviors'].update(listAddArticle=False,listRemoveArticle=False)

    def safe(text: str) -> str:
        return text.replace(password, '[redacted]')

    def command(*values, timeout=90):
        argv = [adb, '-s', args.serial, *values] if values[0] != 'shell' else [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(safe(result.stdout + result.stderr))
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-rlmock-' + str(os.getpid()) + '.xml'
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
        return [n for n in tree.iter('node') if (n.get('resource-id') == value or n.get('text') == value or n.get('content-desc') == value) and n.get('enabled') == 'true']

    def wait(value, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            overlay=next((n for n in tree.iter('node') if n.get('enabled')=='true' and (n.get('resource-id') in ('com.android.permissioncontroller:id/permission_allow_button',package+':id/closeButton') or n.get('text') in ('Got it','No thanks'))),None)
            if overlay is not None and value not in (overlay.get('resource-id'),overlay.get('text')):
                tap_node(overlay,'dismiss-overlay');continue
            if found(tree, value):
                return found(tree, value)
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap_node(node, name, text=None):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds', '')))
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        if text is not None:
            existing=node.get('text','')
            if existing:
                command('shell','input','keyevent','KEYCODE_MOVE_END')
                command('shell','input','keyevent',*(['KEYCODE_DEL']*len(existing)))
            command('shell', 'input', 'text', text.replace(' ', '%s'))
        report['steps'].append({'name': name, 'bounds': node.get('bounds'), 'realUi': True, 'input': text is not None})
        time.sleep(0.8)

    def tap(value, name, text=None):
        tap_node(wait(value, name + '-before')[0], name, text)

    def return_to_saved(name):
        # Follow the actual activity back stack; starting MainActivity can leave
        # an existing reader above it on this integration build.
        for attempt in range(8):
            tree=dump(name+'-'+str(attempt))
            overlay=next((n for n in tree.iter('node') if n.get('enabled')=='true' and n.get('text') in ('No thanks','Got it')),None)
            if overlay is not None:
                tap_node(overlay,name+'-dismiss-prompt');continue
            if found(tree,package+':id/nav_tab_reading_lists'):
                tap(package+':id/nav_tab_reading_lists',name+'-saved');return
            command('shell','input','keyevent','KEYCODE_BACK');time.sleep(1)
        raise AssertionError('Could not return to saved-list navigation')

    def mock_get(path: str):
        try:
            with urllib.request.urlopen(mock_url + path, timeout=10) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            body = error.read().decode('utf8', errors='replace')
            try:
                payload = json.loads(body)
            except Exception:
                payload = {'raw': body}
            payload['__httpStatus'] = error.code
            return payload

    def mock_reset():
        req = urllib.request.Request(mock_url + '/_reset', data=b'', method='POST')
        with urllib.request.urlopen(req, timeout=10) as response:
            return json.load(response)

    receipt = json.loads(args.build_report.read_text(encoding='utf8'))
    assert any(row.get('file')=='app/build.gradle' and row.get('new')=="applicationId '"+package+"'" for row in receipt['integrationBindings']), 'Unexpected package binding'
    assert receipt['passed']
    apk = pathlib.Path(receipt['artifact']['path'])
    assert hashlib.sha256(apk.read_bytes()).hexdigest() == receipt['artifact']['sha256']
    report['artifact'] = dict(receipt['artifact'])
    report['artifact']['routerPort'] = router_port
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    if fault:
        fixture = pathlib.Path(__file__).with_name('readinglists_delete_retry_fixture.py')
        (out / 'delete-retry-fixture.py').write_bytes(fixture.read_bytes())

    # Probe router + mock
    with urllib.request.urlopen(f'http://127.0.0.1:{router_port}/', timeout=5) as response:
        report['routerProbe'] = json.loads(response.read().decode())
    report['mockProbe'] = mock_get('/')
    mock_reset()
    article_title=''
    if args.article_membership:
        try:
            for attempt in range(3):
                try:
                    with urllib.request.urlopen('http://127.0.0.1:18765/w/api.php?action=query&list=allpages&apprefix=RLMock%20Article&aplimit=1&format=json&formatversion=2',timeout=90) as response:
                        pages=json.load(response)['query']['allpages']
                    break
                except (urllib.error.HTTPError,TimeoutError) as error:
                    failure={'attempt':attempt+1,'stage':'read-only fixture discovery'}
                    if isinstance(error,urllib.error.HTTPError):
                        payload=error.read()
                        failure.update(httpStatus=error.code,bodySha256=hashlib.sha256(payload).hexdigest())
                        try:failure['serviceErrorCode']=json.loads(payload).get('error',{}).get('code','')
                        except (ValueError,AttributeError):pass
                        if error.code not in (500,502,503,504):raise
                    report.setdefault('preflightFailures',[]).append(failure)
                    if attempt==2:raise
                    time.sleep(2)
            assert pages, 'Existing local ReadingLists article fixture missing'
            article_title=pages[0]['title'];report['fixtures']['articleTitle']=article_title
        except Exception as error:
            report.update(error=safe(str(error)),stage='preflight',status='fail')
            (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
            raise

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    preexisting = True
    install_attempted = False
    def package_present():
        return ('package:' + package) in command('shell', 'pm', 'list', 'packages', package).splitlines()
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            preexisting = package_present()
            report['preInstallPresent'] = preexisting
            assert not preexisting, 'Candidate package already exists; preserving its data'
            command('reverse', 'tcp:' + str(receipt.get('reversePort', 80)), 'tcp:' + str(router_port))
            report['reverse'] = 'tcp:' + str(receipt.get('reversePort', 80)) + ' -> ' + str(router_port) + ' (mw+rl router)'
            install_attempted = True
            report['install'] = command('install', str(apk), timeout=180)
            assert 'Success' in report['install'], 'Android installation rejected'
            report['installed'] = package_present()
            assert report['installed'], 'Candidate package absent after install'
            command('shell', 'am', 'force-stop', package)
            command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
            time.sleep(2)
            if found(dump('initial'), package + ':id/fragment_onboarding_skip_button'):
                tap(package + ':id/fragment_onboarding_skip_button', 'skip')

            tap(package + ':id/nav_tab_more', 'more-login')
            tap(package + ':id/main_drawer_login_button', 'login-entry')
            if found(dump('create-or-login'), package + ':id/create_account_login_button'):
                tap(package + ':id/create_account_login_button', 'existing-account')
            tap('Username', 'username', username)
            tap('Password', 'password', password)
            tap(package + ':id/login_button', 'login-submit')
            time.sleep(2)
            if found(dump('perm'), 'com.android.permissioncontroller:id/permission_allow_button'):
                tap('com.android.permissioncontroller:id/permission_allow_button', 'allow')
            if found(dump('intro'), package + ':id/closeButton'):
                tap(package + ':id/closeButton', 'close-intro')
            # A submitted login is not a successful login. In particular, the
            # error panel may remain open after a server timeout.
            wait(package + ':id/nav_tab_reading_lists', 'authenticated-home')
            report['behaviors']['login'] = True

            # Saved tab -> create list
            tap(package + ':id/nav_tab_reading_lists', 'saved-tab')
            time.sleep(1)
            tree = dump('reading-lists')
            report['behaviors']['listListUi'] = bool(found(tree, package + ':id/item_title') or found(tree, 'Saved'))
            # overflow / new list
            if found(tree, package + ':id/menu_overflow_button') or found(tree, 'More options'):
                if found(tree, package + ':id/menu_overflow_button'):
                    tap(package + ':id/menu_overflow_button', 'lists-menu')
                else:
                    tap('More options', 'lists-menu')
                time.sleep(1)
            tree = dump('lists-menu')
            created = False
            for label in ('Create new', 'Create new list', 'New list', 'Create list'):
                if found(tree, label):
                    tap(label, 'create-new')
                    created = True
                    break
            if not created and found(dump('fab-scan'), package + ':id/reading_list_create_button'):
                tap(package + ':id/reading_list_create_button', 'create-fab')
                created = True
            if created:
                time.sleep(1)
                tree = dump('list-form')
                fields = [n for n in tree.iter('node') if n.get('class') == 'android.widget.EditText' and n.get('enabled') == 'true']
                assert fields, 'list name field missing'
                tap_node(fields[0], 'list-name', list_name)
                if found(dump('save-scan'), 'OK') or found(dump('save-scan-2'), 'Create') or found(dump('save-scan-3'), 'Save'):
                    for label in ('OK', 'Create', 'Save'):
                        if found(dump('save-' + label), label):
                            tap(label, 'save-list')
                            break
                time.sleep(2)
                tree = dump('after-create')
                report['behaviors']['listCreate'] = any(n.get('text') == list_name and n.get('resource-id')==package+':id/item_title' for n in tree.iter('node'))
                assert report['behaviors']['listCreate'], 'Created list name does not exactly match input'
            else:
                report['listCreateNote'] = 'Create-list control not found; continuing with sync toggle only'

            if args.article_membership:
                tap(package+':id/nav_tab_search','article-search-tab')
                tree=dump('article-search-tab')
                if found(tree,package+':id/search_card') and not found(tree,package+':id/search_src_text'):
                    tap(package+':id/search_card','article-search-open')
                tap(package+':id/search_src_text','article-search-query',article_title)
                deadline=time.monotonic()+60
                while True:
                    tree=dump('article-search-results')
                    if found(tree,'Turn on reading list sync?') and found(tree,'No thanks'):
                        tap('No thanks','defer-sync-prompt-until-after-article-save')
                        tap(package+':id/search_src_text','restore-query-after-deferred-sync-prompt',article_title)
                        continue
                    rows=[n for n in found(tree,article_title) if n.get('resource-id')!=package+':id/search_src_text']
                    if rows: break
                    if time.monotonic()>deadline: raise AssertionError('Local article search result missing')
                    time.sleep(1)
                tap_node(rows[0],'open-local-article')
                wait(package+':id/page_save','article-reader')
                assert 'Webpage not available' not in ET.tostring(dump('article-content'),encoding='unicode'), 'Local article failed to render'
                tap(package+':id/page_save','save-local-article')
                tree=dump('saved-default')
                if found(tree,'Add to list'):
                    tap('Add to list','choose-another-list')
                else:
                    # Pinned Android first saves to the default list. Its second
                    # bookmark tap opens the persistent membership menu.
                    time.sleep(2)
                    tap(package+':id/page_save','open-membership-menu')
                    tap('Add to another reading list','choose-another-list')
                tap(list_name,'save-to-test-list')
                return_to_saved('after-article-save')

            # Enable reading list sync (prompt dialog and/or settings preference)
            enabled = False
            tree = dump('sync-prompt-scan')
            if found(tree, 'Enable syncing') or 'Turn on reading list sync' in ET.tostring(tree, encoding='unicode'):
                if found(tree, 'Enable syncing'):
                    tap('Enable syncing', 'enable-syncing-dialog')
                    enabled = True
            if not enabled:
                tap(package + ':id/nav_tab_more', 'more-settings')
                tree = dump('more-menu')
                settings = next((n for n in tree.iter('node') if (n.get('text') or '') in ('Settings', '设置')), None)
                assert settings is not None, 'settings missing'
                tap_node(settings, 'open-settings')
                time.sleep(1)
                for attempt in range(12):
                    tree = dump('settings-' + str(attempt))
                    flat = ET.tostring(tree, encoding='unicode')
                    if found(tree, 'Enable syncing'):
                        tap('Enable syncing', 'enable-syncing-dialog')
                        enabled = True
                        break
                    if 'Reading list syncing' in flat or 'Turn on reading list sync' in flat:
                        node = next((n for n in tree.iter('node') if 'Enable syncing' in (n.get('text') or '') or 'Reading list sync' in (n.get('text') or '')), None)
                        if node is not None:
                            tap_node(node, 'toggle-sync')
                            enabled = True
                            break
                        switches = [n for n in tree.iter('node') if n.get('class') == 'android.widget.Switch' and n.get('enabled') == 'true']
                        if switches:
                            tap_node(switches[-1], 'toggle-sync-switch')
                            enabled = True
                            break
                    command('shell', 'input', 'swipe', '540', '1600', '540', '600', '400')
                    time.sleep(0.8)
            report['behaviors']['syncEnabled'] = enabled
            time.sleep(10)  # allow sync adapter / setup

            lists = mock_get('/api/rest_v1/data/lists/')
            report['mockListsAfterSync'] = lists
            if lists.get('lists'):
                report['behaviors']['mockReadback'] = True
            elif enabled:
                command('shell', 'input', 'keyevent', '4')
                time.sleep(1)
                if found(dump('nav-check'), package + ':id/nav_tab_reading_lists'):
                    tap(package + ':id/nav_tab_reading_lists', 'saved-nudge')
                time.sleep(12)
                lists = mock_get('/api/rest_v1/data/lists/')
                report['mockListsAfterNudge'] = lists
                report['behaviors']['mockReadback'] = bool(lists.get('lists'))
            if not report['behaviors']['mockReadback']:
                report['mockReadbackNote'] = 'Mock still not-set-up or empty after sync UI path'

            if args.article_membership:
                deadline=time.monotonic()+90
                manual_auth_retry=False
                while True:
                    lists=mock_get('/api/rest_v1/data/lists/')
                    custom=next((row for row in lists.get('lists',[]) if row.get('name')==list_name),None)
                    entries=mock_get(f"/api/rest_v1/data/lists/{custom['id']}/entries/") if custom else {}
                    present=[row for row in entries.get('entries',[]) if not row.get('deleted') and row.get('title','').replace('_',' ')==article_title]
                    if present: break
                    if args.add_auth_failure and fault.add_responses == [401] and not manual_auth_retry:
                        # Frozen manualSync refuses the attempted automatic
                        # retry while IN_PROGRESS is still true. Use the real
                        # user refresh after that worker has finished.
                        time.sleep(3)
                        assert fault.add_responses == [401], fault.add_responses
                        report['behaviors']['sourceCompatibleAuthFailurePending']=True
                        return_to_saved('auth-retry-saved')
                        swipe=wait(package+':id/swipe_refresh_layout','auth-refresh-container')[0]
                        x1,y1,x2,y2=map(int,re.findall(r'\d+',swipe.get('bounds')))
                        command('shell','input','swipe',str((x1+x2)//2),str(y1+25),str((x1+x2)//2),str(y1+(y2-y1)//2),'550')
                        manual_auth_retry=True
                        report['authenticationRetry']='Explicit user pull-to-refresh after frozen automatic retry was suppressed'
                    if time.monotonic()>deadline: raise AssertionError('Saved article did not reach mock server')
                    time.sleep(2)
                report['mockEntriesAfterAdd']=entries;report['behaviors']['listAddArticle']=True
                if args.add_auth_failure:
                    assert fault.add_responses[0] == 401 and 200 in fault.add_responses[1:], fault.add_responses
                    report['behaviors']['syncAuthenticationRecovery']=True
                    report['addFaultResponses']=fault.add_responses[:]
                if fault:
                    with fault.lock:
                        fault.target = (custom['id'], present[0]['id'])
                return_to_saved('before-article-delete')
                tap(list_name,'open-list-for-delete')
                tree=dump('delete-intro')
                if found(tree,'Got it'): tap('Got it','dismiss-share-intro')
                node=wait(article_title,'article-before-delete')[0]
                x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds')));x=str((x1+x2)//2);y=str((y1+y2)//2)
                command('shell','input','swipe',x,y,x,y,'1100')
                report['steps'].append({'name':'select-article-for-delete','realUi':True})
                if found(dump('longpress-selection-menu'),'Select'):
                    tap('Select','enter-selection-mode')
                tap(package+':id/menu_delete_selected','delete-article')
                tree=dump('delete-confirm')
                for label in ['Delete','Remove']:
                    if found(tree,label): tap(label,'confirm-delete');break
                deadline=time.monotonic()+90
                while True:
                    entries=mock_get(f"/api/rest_v1/data/lists/{custom['id']}/entries/")
                    assert isinstance(entries.get('entries'),list), 'Server readback failed after delete'
                    if not any(not row.get('deleted') and row.get('title','').replace('_',' ')==article_title for row in entries['entries']): break
                    if time.monotonic()>deadline: raise AssertionError('Removed article remains on mock server')
                    time.sleep(2)
                report['mockEntriesAfterDelete']=entries;report['behaviors']['listRemoveArticle']=True
                if fault:
                    def pending_delete():
                        filename = f'shared_prefs/{package}_preferences.xml'
                        root = ET.fromstring(command('exec-out', 'run-as', package, 'cat', filename))
                        text = root.findtext("./string[@name='readingListPagesDeletedIds']", '[]')
                        return ':'.join(map(str, fault.target)) in json.loads(text)

                    assert fault.responses and set(fault.responses) == {503}, fault.responses
                    deadline = time.monotonic() + 15
                    while time.monotonic() < deadline and not pending_delete():
                        time.sleep(1)
                    assert pending_delete(), 'Android pending delete missing after server commit and error'
                    report['behaviors']['deleteCommitWithPendingRetry'] = True
                    return_to_saved('fault-retry-saved')
                    swipe = wait(package + ':id/swipe_refresh_layout', 'fault-refresh-container')[0]
                    x1, y1, x2, y2 = map(int, re.findall(r'\d+', swipe.get('bounds')))
                    x = str((x1+x2)//2)
                    with fault.lock:
                        fault.release_retry = True
                    command('shell', 'input', 'swipe', x, str(y1+25), x, str(y1+(y2-y1)//2), '550')
                    deadline = time.monotonic() + 60
                    while time.monotonic() < deadline and 404 not in fault.responses:
                        time.sleep(1)
                    report['deleteFaultResponses'] = fault.responses[:]
                    assert 404 in fault.responses, 'No Android retry reached the controlled server'
                    time.sleep(3)
                    report['androidPendingAfter404'] = pending_delete()
                    # Frozen ReadingListSyncAdapter only ignores HTTP 400/405.
                    report['behaviors']['sourceCompatible404Pending'] = report['androidPendingAfter404']

            report['passed'] = all(report['behaviors'].values())
            report['status'] = 'mock_pass' if report['passed'] else ('partial' if report['behaviors']['login'] else 'fail')
            report['notes'] = [
                'mock_pass only; not dual_pass',
                f'Android reaches the controlled backend via host router :{router_port} (localhost:80 reverse)',
            ]
        except Exception as error:
            report['error'] = safe(str(error))
            report['status'] = 'fail'
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            if fault:
                report['addFaultResponses'] = fault.add_responses[:]
                report['deleteFaultResponses'] = fault.responses[:]
            if install_attempted and not preexisting:
                try:
                    if package_present():
                        try:
                            command('shell', 'am', 'force-stop', package)
                        except Exception as warning:
                            report['forceStopWarning'] = safe(str(warning))
                        report['uninstallOutput'] = command('uninstall', package)
                except Exception as warning:
                    report['cleanupWarning'] = safe(str(warning))
                try:
                    report['absenceVerified'] = not package_present()
                    report['uninstalled'] = report['absenceVerified']
                except Exception as warning:
                    report['absenceVerified'] = False
                    report['cleanupVerificationError'] = safe(str(warning))
                if not report['absenceVerified']:
                    report['passed'] = False
                    report['status'] = 'fail'
            try:
                command('reverse', '--remove', 'tcp:' + str(receipt.get('reversePort', 80)))
            except Exception:
                pass
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    print(json.dumps({'passed': report.get('passed'), 'status': report.get('status'), 'behaviors': report.get('behaviors'), 'error': report.get('error')}, ensure_ascii=False))
    if not report['passed']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
