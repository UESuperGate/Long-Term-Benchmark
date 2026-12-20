"""Real background agent transfers; isolated component, no product completion claim."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shlex
import shutil
import socket
import subprocess
import sys
import time
import psutil

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from task04_hdc_mapping import create_reverse, remove_reverse

p = argparse.ArgumentParser()
p.add_argument('--project', type=Path, required=True)
p.add_argument('--evidence', type=Path, required=True)
p.add_argument('--one-rate-limit', action='store_true')
a = p.parse_args()
project = a.project.resolve()
out = a.evidence.resolve()
assert project.is_relative_to(ROOT / '_sources') and out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
shutil.copy2(__file__, out / 'test-source.py')
shutil.copy2(Path(__file__).with_name('task04_hdc_mapping.py'), out / 'reverse-mapping-source.py')
binding = json.loads((project / 'request-agent-probe-binding.json').read_text())
assert binding['componentOnly'] and not binding['productionQueueUsed']
bundle = binding['bundle']
assert re.fullmatch(r'org\.wikipedia\.harmony\.integration\.agentprobe\d+v\d+', bundle)
port = str(binding['port'])
serial = '127.0.0.1:15555'
files = '/data/app/el2/100/base/' + bundle + '/haps/entry/files/'
report = {'passed': False, 'componentOnly': True, 'productionQueueUsed': False,
          'networkMockOnly': True, 'canonicalCaseVerdict': False, 'fullClientParity': False}
report['oneRateLimit'] = a.one_rate_limit
report['rateLimitSeconds'] = 90 if a.one_rate_limit else None
installed_attempted = False
mapping_created = False
mapping = None
service = None
host_port = None

def command(*parts):
    if parts and parts[0] == 'shell':
        parts = ('shell', ' '.join(shlex.quote(part) for part in parts[1:]))
    result = subprocess.run([str(hdc_bin()), '-t', serial, *parts], capture_output=True,
        text=True, encoding='utf8', errors='replace', timeout=35)
    assert result.returncode == 0 and '[Fail]' not in result.stdout, 'HDC operation failed'
    return result.stdout

def present():
    listing = command('shell', 'bm', 'dump', '-a')
    assert 'error:' not in listing.lower()
    return bool(re.search(r'(?<![\w.])' + re.escape(bundle) + r'(?![\w.])', listing))

try:
    hap = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    receipt = json.loads((project / '.benchmark-build-receipt.json').read_text())
    report['hapSha256'] = hashlib.sha256(hap.read_bytes()).hexdigest()
    assert any(row['sha256'] == report['hapSha256'] for row in receipt['artifacts'])
    for source in receipt['sources']:
        path = project / source['path']
        assert hashlib.sha256(path.read_bytes()).hexdigest() == source['sha256'], source['path']
    shutil.copy2(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
    shutil.copy2(project / 'request-agent-probe-binding.json', out / 'component-binding.json')
    service_script = Path(__file__).with_name('request_agent_probe_service.py')
    shutil.copy2(service_script, out / 'service-source.py')
    shutil.copy2(Path(__file__).with_name('exclusive_http_server.py'), out / 'exclusive-listener-source.py')
    with (out / 'service.stdout.log').open('wb') as stdout, (out / 'service.stderr.log').open('wb') as stderr:
        service_command = [sys.executable, str(service_script),
            '--evidence', str(out / 'service'), '--port', '0']
        if a.one_rate_limit: service_command.append('--one-rate-limit')
        service = subprocess.Popen(service_command, cwd=ROOT,
            stdout=stdout, stderr=stderr, creationflags=subprocess.CREATE_NO_WINDOW)
    for _ in range(60):
        assert service.poll() is None, 'Exclusive component service failed'
        if (out / 'service/service.json').exists(): break
        time.sleep(.2)
    profile = json.loads((out / 'service/service.json').read_text(encoding='utf8'))
    host_port = str(profile['port'])
    assert profile['exclusiveBind'] and profile['sourceSha256'] == hashlib.sha256(service_script.read_bytes()).hexdigest()
    report.update(deviceOriginPort=int(port), controlledServiceHostPort=int(host_port))
    with lock_path('ltb-arkts-device-' + hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease, LOCK_EX)
        try:
            report['preInstallPresent'] = present()
            assert not report['preInstallPresent'], 'Preserving existing application data'
            report['availableMiBBeforeInstall'] = psutil.virtual_memory().available // 1048576
            assert report['availableMiBBeforeInstall'] >= 2048, 'Resource deferred before installation'
            mapping = create_reverse(command, serial, int(port), int(host_port))
            mapping_created = True
            report['reverseCreation'] = mapping
            assert mapping['creationVerified'], 'The round reverse mapping was not verified'
            installed_attempted = True
            installation = command('install', str(hap))
            (out / 'install.txt').write_text(installation, encoding='utf8')
            assert 'successfully' in installation.lower() and not re.search(r'code:\s*\d+|insufficient', installation, re.I)
            assert present()
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            state = None
            for _ in range(120):
                raw = command('shell', 'cat', files + 'agent-probe.json')
                try: state = json.loads(raw)
                except json.JSONDecodeError: state = None
                if state and state['phase'] in ['all-started', 'error']: break
                time.sleep(.5)
            (out / 'before-home.json').write_text(json.dumps(state, indent=2), encoding='utf8')
            assert state and state['phase'] == 'all-started' and len(state['rows']) == 40, 'Native agent creation/start failed'
            earlier_background_events = {event for event in state['events'] if event.startswith('background:')}
            command('shell', 'uitest', 'uiInput', 'keyEvent', 'Home')
            background_state = None
            for _ in range(20):
                # The real callback may be replacing the diagnostic file while
                # this read occurs; a partial JSON read is not a native verdict.
                try:
                    background_state = json.loads(command('shell', 'cat', files + 'agent-probe.json'))
                except json.JSONDecodeError:
                    time.sleep(.25)
                    continue
                if any(event.startswith('background:') and event not in earlier_background_events for event in background_state['events']):
                    break
                time.sleep(.25)
            (out / 'native-background-state.json').write_text(json.dumps(background_state, indent=2), encoding='utf8')
            assert background_state and any(event.startswith('background:') and event not in earlier_background_events for event in background_state['events']), 'No new real UIAbility onBackground callback after HOME'
            home = {'at': time.time(), 'actualHomeCommandReturned': True, 'nativeOnBackgroundObserved': True}
            (out / 'service/home-confirmed.json').write_text(json.dumps(home), encoding='utf8')
            completed = set()
            for _ in range(200 if a.one_rate_limit else 120):
                request_log = out / 'service/requests.jsonl'
                rows = [json.loads(line) for line in request_log.read_text().splitlines()] if request_log.exists() else []
                completed = {row['index'] for row in rows if row['phase'] == 'sent-after-home' and row['at'] >= home['at']}
                if len(completed) == 40: break
                time.sleep(1)
            report['resourcesSentAfterHome'] = len(completed)
            if a.one_rate_limit:
                limited = [row for row in rows if row['phase'] == 'one-rate-limit-after-home']
                report['rateLimitResponseCount'] = len(limited)
                attempts = [row for row in rows if limited and row['phase'] == 'requested' and row['index'] == 0
                            and row['monotonic'] >= limited[0]['monotonic']]
                report['sdkAutomaticRetryObserved'] = bool(attempts)
                report['actualRetryDelaySeconds'] = round(attempts[0]['monotonic'] - limited[0]['monotonic'], 3) if attempts else None
                report['retryAfterRespected'] = bool(attempts) and attempts[0]['monotonic'] - limited[0]['monotonic'] >= 90
            final_state = None
            for _ in range(20):
                raw = command('shell', 'cat', files + 'agent-probe.json')
                try:
                    final_state = json.loads(raw)
                    break
                except json.JSONDecodeError:
                    time.sleep(.1)
            (out / 'agent-final-state.json').write_text(json.dumps(final_state, indent=2), encoding='utf8')
            assert final_state, 'No complete native diagnostic snapshot was available'
            assert len(completed) == 40, 'System agent did not fetch all resources while backgrounded'
            # Do not return to the app before independently hashing native files.
            native_hashes = ''
            for _ in range(15):
                native_hashes = command('shell', 'sha256sum', *[files + 'agent-resource-' + str(index) for index in range(40)])
                if all(resource['sha256'] + '  ' + files + 'agent-resource-' + str(resource['index']) in native_hashes for resource in binding['resources']):
                    break
                time.sleep(1)
            (out / 'native-files.sha256').write_text(native_hashes, encoding='utf8')
            for resource in binding['resources']:
                assert resource['sha256'] + '  ' + files + 'agent-resource-' + str(resource['index']) in native_hashes
            report['allFortyNativeHashesMatchBeforeForeground'] = True
            if a.one_rate_limit:
                report['nativeHttp429CallbackRecorded'] = any(str(event).startswith('response:0:429:') for event in final_state['events'])
                assert report['rateLimitResponseCount'] == 1 and report['retryAfterRespected'], 'Actual SDK retry did not respect the real 90-second Retry-After boundary'
            report['passed'] = True
        finally:
            if installed_attempted:
                try:
                    command('shell', 'aa', 'force-stop', bundle)
                except Exception as error: report['forceStopErrorType'] = type(error).__name__
                try:
                    report['uninstallOutput'] = command('uninstall', bundle)
                except Exception as error: report['uninstallErrorType'] = type(error).__name__
                try:
                    report['absenceVerified'] = not present()
                    report['uninstalled'] = report['absenceVerified']
                except Exception as error: report['absenceCheckErrorType'] = type(error).__name__
            if mapping_created:
                report['reverseCleanup'] = remove_reverse(command, mapping)
                report['reverseAbsenceVerified'] = report['reverseCleanup']['absenceVerified']
except BaseException as error:
    report['errorType'] = type(error).__name__
    report['error'] = str(error)
finally:
    if service is not None:
        # This child was created in this invocation and cannot be another project's listener.
        try:
            if service.poll() is None:
                service.terminate()
                try: service.wait(timeout=20)
                except subprocess.TimeoutExpired:
                    service.kill()
                    service.wait(timeout=10)
        except Exception as error:
            report['ownedServiceCleanupErrorType'] = type(error).__name__
        report['ownedServiceProcessAbsent'] = service.poll() is not None
        if not report['ownedServiceProcessAbsent']: report['passed'] = False
        if host_port is not None:
            try:
                with socket.socket() as probe:
                    probe.settimeout(1)
                    report['ownedServiceListenerAbsenceVerified'] = probe.connect_ex(('127.0.0.1', int(host_port))) != 0
            except Exception as error:
                report['serviceListenerCheckErrorType'] = type(error).__name__
            if not report.get('ownedServiceListenerAbsenceVerified'): report['passed'] = False
    if installed_attempted and not report.get('absenceVerified'): report['passed'] = False
    if mapping_created and not report.get('reverseAbsenceVerified'): report['passed'] = False
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
