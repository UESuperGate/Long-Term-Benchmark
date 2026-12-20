"""Native Harmony short-description publish against the private MediaWiki loopback service."""
import argparse, hashlib, json, pathlib, re, shlex, shutil, subprocess, sys, time, urllib.parse, urllib.request
ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX, flock, lock_path

p = argparse.ArgumentParser()
p.add_argument('--project', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--serial', default='127.0.0.1:5555')
a = p.parse_args()
out = a.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
project = a.project.resolve(); bundle = 'org.wikipedia.harmony.integration.desc'; binary = str(hdc_bin())
password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()
report = {'passed': False, 'agentResult': False, 'platform': 'harmony', 'kind': 'real-vendor-service-native-ui', 'feature': 'english-short-description', 'steps': []}

def safe(text):
    return text.replace(password, '[redacted]')

def command(*values, timeout=90):
    args = [binary, '-t', a.serial, *values] if values[0] != 'shell' else [binary, '-t', a.serial, 'shell', shlex.join(values[1:])]
    r = subprocess.run(args, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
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

def dismiss_system(tree=None):
    tree = tree if tree is not None else dump('system-overlay')
    for text in ('同意', 'Allow', '允许', 'OK', '确定'):
        hit = next((r for r in tree if r.get('text') == text and r.get('visible') == 'true'), None)
        if hit:
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
            report['steps'].append({'name': 'dismiss-system', 'text': text, 'realUi': True})
            time.sleep(1)
            return True
    for item in tree:
        if item.get('id') in ('Paf.Permission.button_confirm', 'permission_dialog_vertical_button_1') and item.get('visible') == 'true':
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', item['bounds']))
            command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
            report['steps'].append({'name': 'dismiss-system', 'id': item.get('id'), 'realUi': True})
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
        time.sleep(0.7)
    raise AssertionError('Timed out: ' + value)

def tap(value, name, text=None):
    found = wait(value, name + '-before'); assert len(found) == 1, (value, len(found))
    r = found[0]; x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', r['bounds'])); assert x2 > x1 and y2 > y1
    command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
    if text is not None:
        command('shell', 'uitest', 'uiInput', 'keyEvent', '2072', '2017')
        command('shell', 'uitest', 'uiInput', 'keyEvent', '2055')
        command('shell', 'uitest', 'uiInput', 'text', text)
        time.sleep(0.5)
        tree = dump(name + '-keyboard')
        dismiss_system(tree)
        for item in tree:
            if item.get('type') == 'Scroll':
                bounds = list(map(int, re.findall(r'-?\d+', item.get('bounds', ''))))
                original = list(map(int, re.findall(r'-?\d+', item.get('origBounds', ''))))
                if len(bounds) == 4 and len(original) == 4 and original[3] - bounds[3] > 300:
                    command('shell', 'uitest', 'uiInput', 'keyEvent', '2'); time.sleep(1.5); break
    report['steps'].append({'name': name, 'id': value, 'bounds': r['bounds'], 'realUi': True, 'input': text is not None})
    time.sleep(0.5)

def capture(name):
    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wiki-desc.png')
    command('file', 'recv', '/data/local/tmp/wiki-desc.png', str(out / (name + '.png')))

def start():
    command('shell', 'aa', 'force-stop', bundle)
    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
    deadline = time.monotonic() + 90
    while time.monotonic() < deadline:
        tree = dump('startup')
        if any(r.get('id') == 'home-search' and r.get('visible') == 'true' for r in tree):
            report['steps'].append({'name': 'home', 'id': 'home-search', 'realUi': True})
            return
        if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in tree):
            tap('onboarding-skip', 'skip-onboarding')
            continue
        time.sleep(0.7)
    raise AssertionError('Timed out: home-search')

def api(params, post=False):
    query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
    url = 'http://127.0.0.1:18765/w/api.php'
    request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None)
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)

def ensure_fixture(title):
    jar = urllib.request.HTTPCookieProcessor()
    opener = urllib.request.build_opener(jar)
    def call(params, post=False):
        query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
        url = 'http://127.0.0.1:18765/w/api.php'
        request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None)
        with opener.open(request, timeout=30) as response:
            return json.load(response)
    token = call({'action': 'query', 'meta': 'tokens', 'type': 'login'})['query']['tokens']['logintoken']
    result = call({'action': 'clientlogin', 'username': 'MigrationAdmin', 'password': password, 'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/'}, True)
    assert result['clientlogin']['status'] == 'PASS'
    csrf = call({'action': 'query', 'meta': 'tokens', 'type': 'csrf'})['query']['tokens']['csrftoken']
    text = '{{Short description|Old planet}}\nPrivate description native fixture lead.\n'
    edited = call({'action': 'edit', 'title': title, 'text': text, 'summary': 'Private description native fixture', 'token': csrf}, True)
    assert edited.get('edit', {}).get('result') == 'Success'
    return {'title': title, 'revision': edited['edit']['newrevid']}

(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
shutil.copyfile(project / 'integration-source-binding.json', out / 'integration-source-binding.json')
with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock, LOCK_EX)
    shutil.copyfile(project / 'entry/build/default/outputs/default/entry-default-unsigned.hap', out / 'subject.hap')
    shutil.copyfile(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
    digest = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
    assert any(x['sha256'] == digest for x in json.loads((out / 'build-receipt.json').read_text())['artifacts'])
    report['artifactSha256'] = digest

fixture_title = 'Description native ' + str(int(time.time()))
fixture = ensure_fixture(fixture_title)
(out / 'fixture.json').write_text(json.dumps(fixture, indent=2), encoding='utf8')
report['fixture'] = fixture

with lock_path('ltb-arkts-device-' + hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock, LOCK_EX)
    try:
        mappings = command('fport', 'ls')
        report['portMapping'] = mappings if a.serial + '    tcp:18765 tcp:18765    [Reverse]' in mappings else command('rport', 'tcp:18765', 'tcp:18765')
        try:
            command('uninstall', bundle)
        except Exception as warning:
            report['uninstallWarning'] = safe(str(warning))
        report['install'] = command('install', '-r', str(out / 'subject.hap'))
        start()
        # English short descriptions require language=en on the private MediaWiki path.
        tap('nav-more', 'more-settings')
        tap('settings', 'open-settings')
        for _ in range(20):
            tree = dump('trim-languages')
            extra = next((r for r in tree if r.get('id', '').startswith('language-remove-') and r.get('id') != 'language-remove-en' and r.get('visible') == 'true'), None)
            if extra is None:
                break
            tap(extra['id'], 'remove-extra-language')
        # English is left as the sole Wikipedia language after the trim above.
        wait('save-settings', 'find-save-settings')
        tap('save-settings', 'save-settings')
        wait('Settings saved', 'settings-saved')
        tap('nav-more', 'more'); tap('account', 'account')
        if any(r.get('text') == 'Log out' for r in dump('initial-account')):
            tap('Log out', 'initial-logout')
        tap('login-username', 'username', 'MigrationAdmin')
        tap('login-password', 'password', password)
        tap('login-submit', 'login-submit')
        wait('Logged in as MigrationAdmin', 'authenticated'); capture('authenticated')
        # Return to Explore/Search without wiping the authenticated session.
        if any(r.get('id') == 'nav-explore' and r.get('visible') == 'true' for r in dump('after-login')):
            tap('nav-explore', 'back-explore')
        else:
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait('home-search', 'home-after-login')
        tap('home-search', 'open-search')
        tap('search-input', 'search-title', fixture_title)
        dismiss_system()
        if any(r.get('id') == 'search-submit' and r.get('visible') == 'true' for r in dump('search-ready')):
            tap('search-submit', 'search-submit')
        hit = None
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline and hit is None:
            tree = dump('search-results')
            dismiss_system(tree)
            preferred = 'article-en-' + fixture_title
            hit = next((r for r in tree if r.get('id') == preferred and r.get('visible') == 'true'), None)
            if hit is None:
                hit = next((r for r in tree if fixture_title in (r.get('text') or '') and r.get('visible') == 'true'), None)
            if hit is None:
                time.sleep(0.7)
        assert hit, 'Fixture title not visible in search'
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': 'open-fixture', 'text': hit.get('text'), 'id': hit.get('id'), 'realUi': True})
        wait('reader-more', 'reader-ready', timeout=120); capture('reader')
        tap('reader-more', 'open-reader-menu')
        wait('reader-description-edit', 'description-edit-visible', timeout=60)
        tap('reader-description-edit', 'edit-description')
        wait('description-text', 'description-screen')
        tap('description-text', 'description-input', 'Third planet from the Sun')
        wait('description-publish', 'publish-ready')
        tap('description-publish', 'publish-click')
        # Confirm AlertDialog Publish
        deadline = time.monotonic() + 20
        while time.monotonic() < deadline:
            tree = dump('publish-confirm')
            button = next((r for r in tree if r.get('text') == 'Publish' and r.get('visible') == 'true'), None)
            if button:
                x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', button['bounds']))
                command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
                report['steps'].append({'name': 'confirm-publish', 'realUi': True}); break
            time.sleep(0.5)
        else:
            raise AssertionError('Publish confirmation missing')
        # Server-side verification
        time.sleep(2)
        source = api({'action': 'query', 'titles': fixture_title, 'prop': 'revisions', 'rvslots': 'main', 'rvprop': 'content|comment|ids', 'rvsection': '0'})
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
        command('shell', 'aa', 'force-stop', bundle)
        (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
print(json.dumps({k: report[k] for k in ['passed', 'error', 'serverConfirmed', 'artifactSha256'] if k in report}, ensure_ascii=False))

if __name__ == '__main__':
    pass
