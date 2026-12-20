"""Full client UI under declared metadata transport faults; never seed its state."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import time
import psutil

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
from task04_gateway_host import GatewaySession
from task04_hdc_mapping import create_reverse, remove_reverse

p = argparse.ArgumentParser()
p.add_argument('--project', type=Path, required=True)
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--mode', choices=['http503', 'dismiss-delayed', 'offline-fallback'], required=True)
p.add_argument('--article-fixture', type=Path)
p.add_argument('--canonical-fixture', type=Path)
a = p.parse_args()
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
shutil.copy2(__file__, out / 'test-source.py')
shutil.copy2(Path(__file__).with_name('task04_hdc_mapping.py'), out / 'reverse-mapping-source.py')
shutil.copy2(Path(__file__).with_name('task04_gateway_host.py'), out / 'gateway-host-source.py')
project = a.project.resolve()
assert project.is_relative_to(ROOT / '_sources')
binding = json.loads((project / 'integration-source-binding.json').read_text(encoding='utf8'))
assert binding['origin'] == 'http://127.0.0.1:52216' and binding['productProfile'] == 'task04_final'
if a.mode == 'offline-fallback':
    assert a.canonical_fixture is not None
    parent = json.loads(a.canonical_fixture.read_text(encoding='utf8'))
    fixture = next(page for page in parent['pages'] if page['title'] == 'Original_Title')
    shutil.copy2(a.canonical_fixture, out / 'fixture-reference.json')
else:
    assert a.article_fixture is not None
    fixture = json.loads(a.article_fixture.read_text(encoding='utf8'))
    assert re.fullmatch(r'Task04Smoke\d+', fixture['title'])
    shutil.copy2(a.article_fixture, out / 'fixture-reference.json')
assert fixture['independentReadback'] and not fixture['clientStateInjected']
title = fixture['title']
display_title = fixture.get('normalizedTitle', title.replace('_', ' '))
bundle = 'org.wikipedia.harmony.integration.task04final'
serial = '127.0.0.1:15555'
binary = str(hdc_bin())
files = '/data/app/el2/100/base/' + bundle + '/haps/entry/files/'
report = {'passed': False, 'kind': 'complete-client-native-save-sheet-initialization',
          'mode': a.mode, 'networkMockOnly': True, 'clientStateInjected': False,
          'canonicalCaseVerdict': False, 'fullClientParity': False,
          'historicalAcceptanceChanged': False, 'steps': []}
attempted = False
preexisting = True
mapping_created = False
mapping = None
gateway = None
dump_paths = set()

def command(*parts):
    if parts and parts[0] == 'shell': parts = ('shell', ' '.join(shlex.quote(value) for value in parts[1:]))
    result = subprocess.run([binary, '-t', serial, *parts], capture_output=True,
        text=True, encoding='utf8', errors='replace', timeout=45)
    assert result.returncode == 0 and '[Fail]' not in result.stdout, 'HDC command failed'
    if parts and parts[0] == 'install':
        assert 'successfully' in result.stdout.lower() and not re.search(r'code:\s*\d+|insufficient', result.stdout, re.I), 'HAP installation was rejected'
    return result.stdout

def present():
    listing = command('shell', 'bm', 'dump', '-a')
    assert 'error:' not in listing.lower()
    return bool(re.search(r'(?<![\w.])' + re.escape(bundle) + r'(?![\w.])', listing))

def dump(name):
    raw = command('shell', 'uitest', 'dumpLayout')
    match = re.search(r'/data/\S+\.json', raw)
    assert match, 'Native layout dump failed'
    dump_paths.add(match.group())
    body = command('shell', 'cat', match.group())
    (out / (name + '.json')).write_text(body, encoding='utf8')
    return json.loads(body)

def rows(node):
    yield node.get('attributes', {})
    for child in node.get('children', []): yield from rows(child)

def tap(control, name, text=None):
    for attempt in range(15):
        result = tap_control(binary, serial, control, name, out / (name + '-' + str(attempt) + '.json'),
            action_type='inputText' if text is not None else 'click', text_value=text or '',
            replace_text=text is not None, hide_keyboard=text is not None)
        report['steps'].append(result)
        if result.get('performed'): return
        state = list(rows(dump(name + '-retry-' + str(attempt))))
        if any(row.get('id') == 'onboarding-skip' and row.get('visible') == 'true' for row in state):
            skipped = tap_control(binary, serial, 'onboarding-skip', 'skip-onboarding', out / ('skip-' + str(attempt) + '.json'))
            report['steps'].append(skipped)
        time.sleep(.3)
    raise AssertionError('Actual UI control unavailable: ' + control)

def library(name):
    payload = json.loads(command('shell', 'cat', files + 'library.json'))
    (out / (name + '-library.json')).write_text(json.dumps(payload, indent=2), encoding='utf8')
    return payload

def service_rows():
    path = gateway.directory / 'requests.jsonl'
    return [json.loads(line) for line in path.read_text(encoding='utf8').splitlines()] if path.exists() else []

try:
    # Freeze before taking the device lease; never wait for the SDK while holding it.
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as lease:
        flock(lease, LOCK_EX)
        receipt = json.loads((project / '.benchmark-build-receipt.json').read_text(encoding='utf8'))
        for source in receipt['sources']:
            path = (project / source['path']).resolve()
            assert path.is_relative_to(project) and hashlib.sha256(path.read_bytes()).hexdigest() == source['sha256'], source['path']
        shutil.copy2(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
        shutil.copy2(project / 'entry/build/default/outputs/default/entry-default-unsigned.hap', out / 'subject.hap')
        report['hapSha256'] = hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest()
        assert any(artifact['sha256'] == report['hapSha256'] for artifact in receipt['artifacts'])
    with lock_path('ltb-arkts-device-' + hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease, LOCK_EX)
        try:
            preexisting = present()
            report['preInstallPresent'] = preexisting
            assert not preexisting, 'Preserving existing package/data'
            assert psutil.virtual_memory().available // 1048576 >= 2048, 'Resource deferred before installation'
            fault = {'http503': 'http503', 'dismiss-delayed': 'delay', 'offline-fallback': 'disconnect'}[a.mode]
            gateway = GatewaySession(out / 'gateway', title, fault, delay_seconds=10).start()
            report['gatewayHostPort'] = gateway.port
            mapping = create_reverse(command, serial, 52216, gateway.port)
            mapping_created = True
            report['reverseCreation'] = mapping
            assert mapping['creationVerified'], 'The round reverse mapping was not verified'
            report['availableMiBBeforeInstall'] = psutil.virtual_memory().available // 1048576
            report['requiredAvailableMiB'] = 2048
            assert report['availableMiBBeforeInstall'] >= 2048, 'Resource deferred before installation'
            attempted = True
            report['installation'] = command('install', str(out / 'subject.hap'))
            assert present()
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            if a.mode == 'offline-fallback':
                tap('nav-saved', 'initial-open-saved')
                tap('saved-all-articles', 'initial-all-articles')
                assert any(row.get('id') == 'saved-content-empty' for row in rows(dump('initial-empty-saved')))
            tap('nav-search', 'open-search')
            tap('search-input', 'query-fixture', display_title)
            tap('search-submit', 'submit-search')
            deadline = time.monotonic() + 30
            while True:
                state = list(rows(dump('search-results')))
                controls = [row['id'] for row in state if row.get('visible') == 'true' and row.get('id', '').startswith('search-save-en-')
                    and row['id'].removeprefix('search-save-en-').replace('_', ' ') == display_title.replace('_', ' ')]
                if controls: break
                assert time.monotonic() < deadline, 'Actual search result save entry unavailable'
                time.sleep(.4)
            assert len(controls) == 1
            tap(controls[0], 'open-save-sheet')
            state = list(rows(dump('initial-sheet')))
            assert any(row.get('id') == 'save-sheet-title' and row.get('text') == display_title and row.get('visible') == 'true' for row in state)
            report['initialSheetVisible'] = True
            if a.mode == 'dismiss-delayed':
                before = library('before-dismiss')
                assert not before['saved']
                command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
                report['dismissCommandReturnedAt'] = time.time()
                state = list(rows(dump('dismissed-sheet')))
                assert not any(row.get('id') == 'save-sheet-title' and row.get('visible') == 'true' for row in state)
                deadline = time.monotonic() + 25
                while not any(row.get('route') == 'controlled-metadata-delay' and row.get('phase') == 'reply' for row in service_rows()):
                    assert time.monotonic() < deadline, 'Real delayed metadata response did not finish'
                    time.sleep(.5)
                reply = next(row for row in service_rows() if row.get('route') == 'controlled-metadata-delay' and row.get('phase') == 'reply')
                assert reply['at'] > report['dismissCommandReturnedAt'], 'Dismissal precondition was not established before the actual response'
                time.sleep(1)
                assert not library('after-delayed-reply')['saved']
                report['lateMetadataDidNotSaveAfterDismiss'] = True
            elif a.mode == 'http503':
                assert any(row.get('fault') == 'http503' and row.get('status') == 503 for row in service_rows())
                time.sleep(.5)
                state = list(rows(dump('after-http503')))
                assert any(row.get('id') == 'save-sheet-status' and row.get('text') == 'Not saved' for row in state)
                assert not library('after-http503')['saved']
                report['nonIoErrorKeepsInitialSheetWithoutSaving'] = True
            else:
                deadline = time.monotonic() + 30
                while True:
                    saved = library('offline-fallback')['saved']
                    if saved: break
                    assert time.monotonic() < deadline, 'Transport fallback never saved the original identity'
                    time.sleep(.5)
                assert len(saved) == 1 and saved[0]['listId'] == 0 and saved[0]['page']['language'] == 'en'
                assert saved[0]['page']['title'].replace(' ', '_') == 'Original_Title'
                assert any(row.get('fault') == 'disconnect' and row.get('httpResponseSent') is False for row in service_rows())
                report['actualIoFailureSavesOriginalIdentity'] = True
                command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
                tap('nav-saved', 'observe-propagated-saved')
                tap('saved-all-articles', 'observe-propagated-all-articles')
                state = list(rows(dump('original-propagated-to-all')))
                entries = [row for row in state if row.get('id', '').startswith('saved-en-') and
                    row['id'].removeprefix('saved-en-').replace('_', ' ') == 'Original Title']
                assert len(entries) == 1 and entries[0].get('visible') == 'true'
                report['actualIoFallbackPropagatesToVisibleAllArticles'] = True
            report['passed'] = True
        finally:
            if attempted and not preexisting:
                try: command('shell', 'aa', 'force-stop', bundle)
                except Exception as error: report['forceStopErrorType'] = type(error).__name__
                try: report['uninstallOutput'] = command('uninstall', bundle)
                except Exception as error: report['uninstallErrorType'] = type(error).__name__
                try:
                    report['absenceVerified'] = not present()
                    report['uninstalled'] = report['absenceVerified']
                except Exception as error: report['absenceCheckErrorType'] = type(error).__name__
                if not report.get('absenceVerified'): report['passed'] = False
            if mapping_created:
                report['reverseCleanup'] = remove_reverse(command, mapping)
                report['createdReverseAbsenceVerified'] = report['reverseCleanup']['absenceVerified']
                if not report.get('createdReverseAbsenceVerified'): report['passed'] = False
            for path in dump_paths:
                try: command('shell', 'rm', '-f', path)
                except Exception as error: report['ownDumpCleanupErrorType'] = type(error).__name__
except BaseException as error:
    report.update(passed=False, errorType=type(error).__name__, error=str(error))
finally:
    if gateway is not None:
        report['gatewayCleanup'] = gateway.stop()
        if not report['gatewayCleanup']['passed']: report['passed'] = False
    report['verdict'] = 'mock_pass' if report['passed'] else 'mock_fail'
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps({'passed': report['passed'], 'mode': a.mode, 'verdict': report['verdict'],
                  'absenceVerified': report.get('absenceVerified')}))
raise SystemExit(0 if report['passed'] else 1)
