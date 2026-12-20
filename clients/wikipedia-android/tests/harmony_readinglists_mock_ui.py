"""WIKI-01 Harmony ReadingLists UI against loopback mock :18772 (mock_pass).

Uses first_version ProductProfile integration HAP with MediaWiki -> :18765 and
ReadingListOriginConfig -> http://127.0.0.1:18772. UI create/add/remove/list +
Enable sync; host mock readback. NOT dual_pass / NOT fullClientParity.
"""
from __future__ import annotations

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
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from serve_readinglists_mock import start_server
from readinglists_delete_retry_fixture import DeleteRetryStore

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


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', type=pathlib.Path, required=True)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.integration.rlmock')
    parser.add_argument('--delete-retry-port', type=int, help='Run an isolated local mock with a post-commit delete failure')
    parser.add_argument('--require-api-title', action='store_true', help='Require the server to store the Android API title with underscores')
    parser.add_argument('--add-auth-failure', action='store_true', help='Expire the controlled login bridge on the first article upload')
    args = parser.parse_args()
    mock_port = args.delete_retry_port or 18772
    mock = f'http://127.0.0.1:{mock_port}' if args.delete_retry_port else MOCK
    if args.add_auth_failure and not args.delete_retry_port:
        parser.error('--add-auth-failure requires --delete-retry-port')
    fault = DeleteRetryStore(add_auth_failure=args.add_auth_failure) if args.delete_retry_port else None

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    bundle = args.bundle
    binary = str(hdc_bin())
    username = (ROOT / '_sources/integration-services/private/mediawiki-batchb-username.txt').read_text(encoding='utf8').strip()
    password = (ROOT / '_sources/integration-services/private/mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()

    stamp = str(int(time.time()))
    list_name = 'RLMock ' + stamp
    article_title = 'RLMock Article ' + stamp

    report = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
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
            'listAddArticle': False,
            'listRemoveArticle': False,
            'listListUi': False,
            'syncToMock': False,
            'mockReadback': False,
        },
        'passed': False,
        'privateMediaWiki': 'http://127.0.0.1:18765',
        'mockService': {
            'name': 'readinglists-mock',
            'kind': 'http-mock',
            'endpoint': mock,
            'implements': ['readinglists/v1'],
            'script': 'scripts/serve_readinglists_mock.py',
        },
        'testAccount': username,
        'fixtures': {'listName': list_name, 'articleTitle': article_title},
    }

    def safe(text: str) -> str:
        return text.replace(password, '[redacted]')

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
            time.sleep(0.5)
        assert remote, 'No UI hierarchy'
        raw = command('shell', 'cat', remote.group())
        (out / (name + '.json')).write_text(safe(raw), encoding='utf8')
        return list(rows(json.loads(raw)))

    def dismiss_system(tree=None):
        tree = tree if tree is not None else dump('system-overlay')
        for text in ('同意', 'Allow', '允许', '确定', 'OK'):
            hit = next((r for r in tree if r.get('text') == text and r.get('visible') == 'true'), None)
            if hit:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(1)
                return True
        return False

    def wait(value, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            if dismiss_system(tree):
                continue
            found = [r for r in tree if (r.get('id') == value or r.get('text') == value) and r.get('visible') == 'true']
            if found:
                return found
            if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in tree):
                tap('onboarding-skip', 'skip-onboarding')
                continue
            scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
            target = next((r for r in tree if r.get('id') == value or r.get('text') == value), None)
            if scroll:
                bounds = list(map(int, re.findall(r'-?\d+', scroll.get('bounds', ''))))
                if len(bounds) == 4:
                    x1, y1, x2, y2 = bounds
                    if target:
                        original = list(map(int, re.findall(r'-?\d+', target.get('origBounds', '') or target.get('bounds', ''))))
                        up = len(original) == 4 and original[1] >= y1
                        command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120 if up else y1 + 120), str(x1 + 12), str(y1 + 120 if up else y2 - 120), '600')
                    else:
                        command('shell', 'uitest', 'uiInput', 'swipe', str(x1 + 12), str(y2 - 120), str(x1 + 12), str(y1 + 120), '600')
            time.sleep(0.8)
        raise AssertionError('Timed out: ' + value)

    def tap(value, name, text=None):
        found = wait(value, name + '-before')
        assert len(found) == 1, (value, len(found))
        r = found[0]
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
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
        report['steps'].append({'name': name, 'id': value, 'bounds': r['bounds'], 'realUi': True, 'input': text is not None})
        time.sleep(0.5)

    def tap_text(value, name):
        found = wait(value, name + '-before')
        r = found[0]
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': name, 'text': value, 'bounds': r['bounds'], 'realUi': True})
        time.sleep(0.5)

    def mock_reset():
        req = urllib.request.Request(mock + '/_reset', data=b'', method='POST')
        with urllib.request.urlopen(req, timeout=10) as response:
            return json.load(response)

    def mock_get(path: str):
        with urllib.request.urlopen(mock + path, timeout=10) as response:
            return json.load(response)

    def solve_simple(question: str) -> str:
        cleaned = question.strip().rstrip('=').strip()
        m = re.fullmatch(r'\s*(\d+)\s*([+\u2212\-])\s*(\d+)\s*', cleaned)
        if not m:
            raise AssertionError(f'unparseable captcha: {question!r}')
        left, op, right = int(m.group(1)), m.group(2), int(m.group(3))
        return str(left + right if op == '+' else left - right)

    def seed_article():
        jar = urllib.request.HTTPCookieProcessor()
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), jar)

        def call(params, post=False):
            query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
            url = 'http://127.0.0.1:18765/w/api.php'
            request = urllib.request.Request(
                url if post else url + '?' + query,
                data=query.encode() if post else None,
                headers={'User-Agent': 'ltb-rlmock-harmony/1.0'},
            )
            with opener.open(request, timeout=60) as response:
                return json.load(response)

        token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
        login = call({
            'action': 'clientlogin', 'username': username, 'password': password,
            'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/',
        }, True)
        assert login['clientlogin']['status'] == 'PASS', login
        csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
        params = {
            'action': 'edit', 'title': article_title, 'text': '== Lead ==\nReadingLists mock fixture.\n',
            'summary': 'seed rl mock', 'token': csrf,
        }
        edit = call(params, True)
        if edit.get('edit', {}).get('result') != 'Success' and edit.get('edit', {}).get('captcha'):
            captcha = edit['edit']['captcha']
            params = {
                **params,
                'captchaid': captcha['id'],
                'captchaword': solve_simple(captcha.get('question') or ''),
            }
            edit = call(params, True)
        assert edit.get('edit', {}).get('result') == 'Success', edit
        return edit

    def start_app():
        command('shell', 'aa', 'force-stop', bundle)
        time.sleep(1)
        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
        wait('home-search', 'home', timeout=90)

    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    if fault:
        shutil.copyfile(pathlib.Path(__file__).with_name('readinglists_delete_retry_fixture.py'), out / 'delete-retry-fixture.py')
    binding_file = project / 'integration-source-binding.json'
    assert json.loads(binding_file.read_text(encoding='utf8'))['readingListsOrigin'] == mock
    shutil.copyfile(binding_file, out / 'integration-source-binding.json')

    with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
        flock(lock, LOCK_EX)
        shutil.copyfile(project / 'entry/build/default/outputs/default/entry-default-unsigned.hap', out / 'subject.hap')
        shutil.copyfile(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
        digest = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
        receipt = json.loads((out / 'build-receipt.json').read_text(encoding='utf8'))
        assert any(x['sha256'] == digest for x in receipt['artifacts'])
        for source in receipt['sources']:
            assert hashlib.sha256((project / source['path']).read_bytes()).hexdigest() == source['sha256'], source['path']
        report['artifact'] = {
            'sha256': digest,
            'bytes': (out / 'subject.hap').stat().st_size,
            'kind': 'first_version-private-mw-rlmock-integration',
            'integrationSourceBindingSha256': hashlib.sha256((out / 'integration-source-binding.json').read_bytes()).hexdigest(),
            'readingListsOrigin': mock,
        }

    if fault:
        # Thread is process-local and ends with this one-shot device runner.
        start_server('127.0.0.1', mock_port, fault)
    mock_health = mock_get('/')
    assert mock_health.get('service') == 'readinglists-mock', mock_health
    report['mockProbe'] = mock_health
    mock_reset()
    seed = seed_article()
    report['seedEdit'] = {'title': article_title, 'newrevid': seed.get('edit', {}).get('newrevid')}

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    preexisting = True
    install_attempted = False
    def package_present():
        listing = command('shell', 'bm', 'dump', '-a')
        assert 'error:' not in listing.lower(), 'Unable to inspect installed bundles'
        return bool(re.search(r'(?<![\w.])' + re.escape(bundle) + r'(?![\w.])', listing))
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            preexisting = package_present()
            report['preInstallPresent'] = preexisting
            assert not preexisting, 'Candidate bundle already exists; preserving its data'
            mappings = command('fport', 'ls')
            if args.serial + '    tcp:18765 tcp:18765    [Reverse]' not in mappings:
                report['portMappingMw'] = command('rport', 'tcp:18765', 'tcp:18765')
            if f'{args.serial}    tcp:{mock_port} tcp:{mock_port}    [Reverse]' not in mappings:
                report['portMappingRl'] = command('rport', f'tcp:{mock_port}', f'tcp:{mock_port}')
            install_attempted = True
            report['install'] = command('install', str(out / 'subject.hap'), timeout=180)
            assert 'successfully' in report['install'].lower() and not re.search(r'code:\s*\d+|insufficient',report['install'],re.I), 'Harmony installation rejected'
            report['installed'] = package_present()
            assert report['installed'], 'Candidate bundle absent after install'
            start_app()

            tap('nav-more', 'more-login')
            tap('account', 'account-login')
            tree = dump('account-state')
            if any(r.get('text') == 'Log out' for r in tree):
                tap_text('Log out', 'logout-existing')
            tap('login-username', 'username', username)
            tap('login-password', 'password', password)
            tap('login-submit', 'login-submit')
            wait('Logged in as ' + username, 'authenticated', timeout=90)
            report['behaviors']['login'] = True

            # Pin English for private MW titles (device locale may default zh-hans)
            tap('nav-more', 'more-settings')
            tap('settings', 'open-settings')
            wait('settings-text-size-label', 'settings-ready', timeout=40)
            for attempt in range(12):
                tree = dump('reveal-language-' + str(attempt))
                if any(r.get('id') == 'settings-language' and r.get('visible') == 'true' for r in tree):
                    break
                scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
                assert scroll, 'Settings language field is outside a scrollable surface'
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                command('shell', 'uitest', 'uiInput', 'swipe', str((x1+x2)//2), str(y2-120), str((x1+x2)//2), str(y1+120), '600')
                time.sleep(0.5)
            else:
                raise AssertionError('Could not reveal the language setting')
            tap('settings-language', 'set-primary-language', 'en')
            for _ in range(20):
                tree = dump('trim-languages')
                extra = next((r for r in tree if (r.get('id') or '').startswith('language-remove-') and r.get('id') != 'language-remove-en' and r.get('visible') == 'true'), None)
                if extra is None:
                    break
                tap(extra['id'], 'remove-extra-lang')
            for attempt in range(12):
                tree = dump('settings-scroll-' + str(attempt))
                if any(r.get('id') == 'save-settings' and r.get('visible') == 'true' for r in tree):
                    tap('save-settings', 'save-settings')
                    break
                scroll = next((r for r in tree if r.get('type') == 'Scroll' and r.get('visible') == 'true'), None)
                if scroll:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scroll['bounds']))
                    command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 120), str((x1 + x2) // 2), str(y1 + 120), '600')
            time.sleep(1.0)
            after = dump('after-settings')
            if any(r.get('id') == 'nav-explore' and r.get('visible') == 'true' for r in after):
                tap('nav-explore', 'nav-explore-after-settings')
            else:
                # Settings often stays open after save; cold restart restores nav chrome.
                start_app()
                wait('home-search', 'home-after-language', timeout=90)

            # Create list
            tap('nav-saved', 'nav-saved')
            wait('new-list', 'saved-ready')
            tap('new-list', 'new-list')
            wait('list-name', 'list-form')
            tap('list-name', 'list-name', list_name)
            tap('save-list', 'save-list')
            wait('new-list', 'list-created')
            assert any(r.get('text') == list_name and r.get('visible') == 'true' for r in dump('lists-after-create'))
            report['behaviors']['listCreate'] = True
            report['behaviors']['listListUi'] = True

            # Open fixture article and save into the new list (id may be article-en-* or article-zh-hans-*)
            tap('nav-search', 'nav-search')
            wait('search-input', 'search-ready')
            tap('search-input', 'search-query', article_title)
            opened = False
            deadline = time.monotonic() + 90
            while time.monotonic() < deadline and not opened:
                tree = dump('search-results')
                for row in tree:
                    rid = row.get('id') or ''
                    if row.get('visible') != 'true':
                        continue
                    if rid.startswith('article-') and article_title in rid:
                        tap(rid, 'open-article')
                        opened = True
                        break
                    if row.get('text') == article_title and rid.startswith('article-'):
                        tap(rid, 'open-article')
                        opened = True
                        break
                if not opened and any(r.get('id') == 'search-submit' and r.get('visible') == 'true' for r in tree):
                    try:
                        tap('search-submit', 'search-submit-retry')
                    except Exception:
                        pass
                    time.sleep(1)
                elif not opened:
                    time.sleep(1)
            assert opened, 'Fixture not in search results: ' + article_title
            wait('save-article', 'reader-ready', timeout=150)
            tap('save-article', 'save-article')
            # Prefer explicit list id if present; else tap list title in sheet
            tree = dump('save-sheet')
            target = next((r for r in tree if (r.get('id') or '').startswith('save-to-list-') and r.get('visible') == 'true' and list_name in (r.get('text') or '')), None)
            if target is None:
                target = next((r for r in tree if r.get('text') == list_name and r.get('visible') == 'true'), None)
            assert target, 'save sheet missing target list'
            if target.get('id'):
                tap(target['id'], 'save-to-named-list')
            else:
                tap_text(list_name, 'save-to-named-list')
            wait('save-article', 'after-save', timeout=90)
            report['behaviors']['listAddArticle'] = True

            # Enable sync against mock
            tap('nav-saved', 'nav-saved-sync')
            wait('reading-sync', 'saved-chrome')
            tap('reading-sync', 'open-reading-sync')
            wait('reading-sync-enable', 'sync-screen', timeout=60)
            tap('reading-sync-enable', 'enable-sync')
            time.sleep(1)
            rows_ui = dump('sync-dialog')
            enable_btns = [row for row in rows_ui if row.get('text') == 'Enable' and row.get('visible') == 'true']
            if enable_btns:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', enable_btns[0]['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
            deadline = time.monotonic() + 90
            synced = False
            while time.monotonic() < deadline:
                tree = dump('sync-wait')
                if any(r.get('id') == 'reading-sync-now' and r.get('visible') == 'true' for r in tree):
                    synced = True
                    break
                err = next((r.get('text') for r in tree if r.get('id') in ('reading-sync-error', 'error-message') and r.get('visible') == 'true' and r.get('text')), None)
                if err and not (args.add_auth_failure and fault.add_responses == [401]):
                    raise AssertionError('sync error: ' + err)
                # Dialog Enable may need a second tap if first was swallowed
                enable_btns = [row for row in tree if row.get('text') == 'Enable' and row.get('visible') == 'true']
                if enable_btns:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', enable_btns[0]['bounds']))
                    command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                time.sleep(2)
            assert synced, 'Enable sync did not reach Sync now'
            report['behaviors']['syncToMock'] = True

            if args.add_auth_failure:
                deadline=time.monotonic()+60
                while not fault.add_responses and time.monotonic()<deadline:
                    dump('await-auth-failure');time.sleep(.5)
                time.sleep(3)
                assert fault.add_responses == [401], fault.add_responses
                report['behaviors']['sourceCompatibleAuthFailurePending']=True
                tap('reading-sync-now','manual-auth-retry')
                deadline=time.monotonic()+60
                while 200 not in fault.add_responses[1:] and time.monotonic()<deadline:
                    dump('await-auth-recovery');time.sleep(.5)
                report['authenticationRetry']='Explicit Sync now after frozen automatic retry was suppressed'

            # Mock readback: custom list should exist after push
            lists = mock_get('/api/rest_v1/data/lists/')
            report['mockListsAfterSync'] = lists
            names = [item.get('name') for item in lists.get('lists') or []]
            assert list_name in names, names
            custom = next(item for item in lists['lists'] if item.get('name') == list_name)
            entries = mock_get(f"/api/rest_v1/data/lists/{custom['id']}/entries/")
            report['mockEntriesAfterSync'] = entries
            titles = [e['title'].replace('_', ' ') for e in entries.get('entries') or []]
            assert article_title in titles, titles
            if args.add_auth_failure:
                assert fault.add_responses[0] == 401 and 200 in fault.add_responses[1:], fault.add_responses
                report['behaviors']['syncAuthenticationRecovery'] = True
                report['addFaultResponses'] = fault.add_responses[:]
            report['behaviors']['mockReadback'] = True
            if args.require_api_title:
                assert any(e['title'] == article_title.replace(' ', '_') for e in entries['entries']), entries
                report['behaviors']['apiTitleStored'] = True
            if fault:
                entry = next(e for e in entries['entries'] if e['title'].replace('_', ' ') == article_title)
                with fault.lock:
                    fault.target = (custom['id'], entry['id'])

            # Remove from list via UI then sync again
            tap('nav-saved', 'nav-saved-remove')
            wait('new-list', 'saved-lists')
            tap_text(list_name, 'open-custom-list')
            time.sleep(1)
            tree = dump('list-detail')
            # This newly-created fixture list contains exactly one article.
            # Use the real removal control instead of reopening the save sheet,
            # which can add the article again on the first-version profile.
            assert any(r.get('text') == article_title and r.get('visible') == 'true' for r in tree), 'saved article missing before removal'
            tap_text('Remove', 'remove-fixture-article')
            tree = dump('list-after-remove')
            removed = not any(r.get('text') == article_title and r.get('visible') == 'true' for r in tree)
            assert removed, 'article still present in local list after removal'

            if any(r.get('id') == 'reading-sync' and r.get('visible') == 'true' for r in dump('after-remove-chrome')):
                tap('reading-sync', 'reopen-sync')
            elif any(r.get('id') == 'nav-saved' and r.get('visible') == 'true' for r in dump('nav-after-remove')):
                tap('nav-saved', 'nav-saved-resync')
                if any(r.get('id') == 'reading-sync' and r.get('visible') == 'true' for r in dump('saved-resync')):
                    tap('reading-sync', 'open-sync-resync')
            if any(r.get('id') == 'reading-sync-now' and r.get('visible') == 'true' for r in dump('sync-now-scan')) and (not fault or not fault.responses):
                tap('reading-sync-now', 'sync-after-remove')
                time.sleep(5)

            if fault:
                path = f'/data/app/el2/100/base/{bundle}/haps/entry/files/library.json'

                def pending_delete():
                    state = json.loads(command('shell', 'cat', path))
                    return any((e['listId'], e['entryId']) == fault.target
                               for e in state['readingSync']['deletedEntries'])

                deadline = time.monotonic() + 30
                while time.monotonic() < deadline and not fault.responses:
                    time.sleep(1)
                assert fault.responses and set(fault.responses) == {503} and pending_delete(), fault.responses
                assert not mock_get(f"/api/rest_v1/data/lists/{custom['id']}/entries/")['entries']
                report['behaviors']['deleteCommitWithPendingRetry'] = True
                with fault.lock:
                    fault.release_retry = True
                tap('reading-sync-now', 'retry-after-commit')
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline and 404 not in fault.responses:
                    time.sleep(1)
                report['deleteFaultResponses'] = fault.responses[:]
                assert fault.responses[-1] == 404 and 503 in fault.responses and pending_delete(), fault.responses
                start_app()
                assert pending_delete(), 'First-version Android retains a 404 delete after cold restart'
                report['behaviors']['sourceCompatible404PendingAfterRestart'] = True

            entries_after = mock_get(f"/api/rest_v1/data/lists/{custom['id']}/entries/")
            report['mockEntriesAfterRemove'] = entries_after
            titles_after = [e['title'].replace('_', ' ') for e in entries_after.get('entries') or [] if not e.get('deleted')]
            report['behaviors']['listRemoveArticle'] = removed and isinstance(entries_after.get('entries'), list) and article_title not in titles_after

            report['passed'] = all([
                report['behaviors']['login'],
                report['behaviors']['listCreate'],
                report['behaviors']['listAddArticle'],
                report['behaviors']['listRemoveArticle'],
                report['behaviors']['listListUi'],
                report['behaviors']['syncToMock'],
                report['behaviors']['mockReadback'],
            ])
            if fault:
                report['passed'] = report['passed'] and report['behaviors']['sourceCompatible404PendingAfterRestart']
            report['status'] = 'mock_pass' if report['passed'] else 'fail'
            report['notes'] = [
                'ReadingLists traffic used the controlled mock service',
                f'Harmony client wired via ReadingListOriginConfig -> {mock}',
                'Not dual_pass / not fullClientParity',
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
            if fault and report.get('portMappingRl'):
                try:
                    command('fport', 'rm', f'tcp:{mock_port}', f'tcp:{mock_port}')
                except RuntimeError as warning:
                    report['portCleanupWarning'] = safe(str(warning))
            if install_attempted and not preexisting:
                try:
                    if package_present():
                        try:
                            command('shell', 'aa', 'force-stop', bundle)
                        except Exception as warning:
                            report['forceStopWarning'] = safe(str(warning))
                        report['uninstallOutput'] = command('uninstall', bundle)
                except Exception as warning:
                    report['finalUninstallWarning'] = safe(str(warning))
                try:
                    report['absenceVerified'] = not package_present()
                    report['uninstalled'] = report['absenceVerified']
                except Exception as warning:
                    report['absenceVerified'] = False
                    report['cleanupVerificationError'] = safe(str(warning))
                if not report['absenceVerified']:
                    report['passed'] = False
                    report['status'] = 'fail'
            # HARD CLEANUP: no subject.hap retained in audit pack
            hap = out / 'subject.hap'
            if hap.exists():
                hap.unlink()
                report['hapCleanup'] = 'deleted subject.hap; sha256 retained in artifact'
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    print(json.dumps({'passed': report['passed'], 'status': report['status'], 'behaviors': report['behaviors'], 'artifact': report.get('artifact')}, ensure_ascii=False))
    if not report['passed']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
