"""Harmony watch/unwatch against the private MediaWiki loopback service."""
import argparse, hashlib, json, pathlib, re, shlex, shutil, subprocess, sys, time, urllib.parse, urllib.request
ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX, flock, lock_path

p = argparse.ArgumentParser()
p.add_argument('--project', type=pathlib.Path, required=True)
p.add_argument('--evidence', type=pathlib.Path, required=True)
p.add_argument('--serial', default='127.0.0.1:15555')
a = p.parse_args()
out = a.evidence.resolve(); out.mkdir(parents=True, exist_ok=False)
project = a.project.resolve(); bundle = 'org.wikipedia.harmony.integration.watch'
binary = str(hdc_bin())
password = (ROOT / '_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()
report = {'passed': False, 'agentResult': False, 'platform': 'harmony', 'kind': 'real-vendor-service-native-ui', 'feature': 'watch-unwatch', 'steps': []}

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

def start():
    command('shell', 'aa', 'force-stop', bundle)
    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
    deadline = time.monotonic() + 90
    while time.monotonic() < deadline:
        tree = dump('startup')
        if any(r.get('id') == 'home-search' and r.get('visible') == 'true' for r in tree):
            return
        if any(r.get('id') == 'onboarding-skip' and r.get('visible') == 'true' for r in tree):
            tap('onboarding-skip', 'skip-onboarding')
            continue
        time.sleep(0.7)
    raise AssertionError('Timed out: home-search')

def api(params, post=False, opener=None):
    query = urllib.parse.urlencode({'format': 'json', 'formatversion': '2', **params})
    url = 'http://127.0.0.1:18765/w/api.php'
    request = urllib.request.Request(url if post else url + '?' + query, data=query.encode() if post else None)
    open_fn = opener.open if opener else urllib.request.urlopen
    with open_fn(request, timeout=30) as response:
        return json.load(response)

def ensure_fixture(title):
    jar = urllib.request.HTTPCookieProcessor()
    opener = urllib.request.build_opener(jar)
    token = api({'action': 'query', 'meta': 'tokens', 'type': 'login'}, opener=opener)['query']['tokens']['logintoken']
    result = api({'action': 'clientlogin', 'username': 'MigrationAdmin', 'password': password, 'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/'}, True, opener)
    assert result['clientlogin']['status'] == 'PASS'
    csrf = api({'action': 'query', 'meta': 'tokens', 'type': 'csrf'}, opener=opener)['query']['tokens']['csrftoken']
    edited = api({'action': 'edit', 'title': title, 'text': 'Private watch native fixture.\n', 'summary': 'Private watch fixture', 'token': csrf, 'watchlist': 'unwatch'}, True, opener)
    assert edited.get('edit', {}).get('result') == 'Success'
    return {'title': title, 'revision': edited['edit']['newrevid']}

def watched(title):
    jar = urllib.request.HTTPCookieProcessor()
    opener = urllib.request.build_opener(jar)
    token = api({'action': 'query', 'meta': 'tokens', 'type': 'login'}, opener=opener)['query']['tokens']['logintoken']
    assert api({'action': 'clientlogin', 'username': 'MigrationAdmin', 'password': password, 'logintoken': token, 'loginreturnurl': 'http://127.0.0.1:18765/w/'}, True, opener)['clientlogin']['status'] == 'PASS'
    page = api({'action': 'query', 'titles': title, 'prop': 'info', 'inprop': 'watched'}, opener=opener)['query']['pages'][0]
    return bool(page.get('watched'))

(out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
shutil.copyfile(project / 'integration-source-binding.json', out / 'integration-source-binding.json')
with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock, LOCK_EX)
    shutil.copyfile(project / 'entry/build/default/outputs/default/entry-default-unsigned.hap', out / 'subject.hap')
    shutil.copyfile(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
    digest = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
    assert any(x['sha256'] == digest for x in json.loads((out / 'build-receipt.json').read_text())['artifacts'])
    report['artifactSha256'] = digest

fixture_title = 'Watch native ' + str(int(time.time()))
fixture = ensure_fixture(fixture_title)
(out / 'fixture.json').write_text(json.dumps(fixture, indent=2), encoding='utf8')
report['fixture'] = fixture
assert watched(fixture_title) is False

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
        tap('nav-more', 'more-settings'); tap('settings', 'open-settings')
        for _ in range(20):
            tree = dump('trim-languages')
            extra = next((r for r in tree if r.get('id', '').startswith('language-remove-') and r.get('id') != 'language-remove-en' and r.get('visible') == 'true'), None)
            if extra is None:
                break
            tap(extra['id'], 'remove-extra-language')
        wait('save-settings', 'find-save'); tap('save-settings', 'save-settings'); wait('Settings saved', 'settings-saved')
        tap('nav-more', 'more'); tap('account', 'account')
        if any(r.get('text') == 'Log out' for r in dump('initial-account')):
            tap('Log out', 'initial-logout')
        tap('login-username', 'username', 'MigrationAdmin')
        tap('login-password', 'password', password)
        tap('login-submit', 'login-submit')
        wait('Logged in as MigrationAdmin', 'authenticated')
        tap('nav-explore', 'back-explore') if any(r.get('id') == 'nav-explore' for r in dump('after-login')) else None
        tap('home-search', 'open-search')
        tap('search-input', 'search-title', fixture_title)
        dismiss_system()
        if any(r.get('id') == 'search-submit' and r.get('visible') == 'true' for r in dump('search-ready')):
            tap('search-submit', 'search-submit')
        preferred = 'article-en-' + fixture_title
        hit = None
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline and hit is None:
            tree = dump('search-results'); dismiss_system(tree)
            hit = next((r for r in tree if r.get('id') == preferred and r.get('visible') == 'true'), None)
            if hit is None:
                hit = next((r for r in tree if fixture_title in (r.get('text') or '') and r.get('visible') == 'true'), None)
            time.sleep(0.7)
        assert hit, 'Fixture missing in search'
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', hit['bounds']))
        command('shell', 'uitest', 'uiInput', 'click', str((x1 + x2) // 2), str((y1 + y2) // 2))
        wait('reader-watch', 'reader-ready', timeout=120)
        tap('reader-watch', 'open-watch')
        wait('Not on your watchlist', 'unwatched')
        tap('watch-add', 'add-watch')
        wait('On your watchlist', 'watched-ui')
        assert watched(fixture_title) is True
        report['serverWatched'] = True
        tap('watch-remove', 'remove-watch')
        wait('Not on your watchlist', 'unwatched-again')
        assert watched(fixture_title) is False
        report['serverUnwatched'] = True
        report['passed'] = True
    except Exception as error:
        report['error'] = safe(str(error))
        try:
            dump('failure')
        except Exception:
            pass
        raise
    finally:
        command('shell', 'aa', 'force-stop', bundle)
        (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
print(json.dumps({k: report[k] for k in ['passed', 'error', 'serverWatched', 'serverUnwatched', 'artifactSha256'] if k in report}, ensure_ascii=False))
