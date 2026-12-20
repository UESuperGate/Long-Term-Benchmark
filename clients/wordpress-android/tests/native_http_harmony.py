"""Observe OS redirect failure/header data and actual product transport on Harmony."""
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

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from build_runtime_arkts import source_manifest
from build_resource_limited_hap import available_mib
from native_http_fixture import native_http_fixture

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--project', required=True, type=Path)
parser.add_argument('--evidence', required=True, type=Path)
parser.add_argument('--serial', default='127.0.0.1:15555')
parser.add_argument('--rcp',action='store_true',help='Require independent single-request RCP status observations')
parser.add_argument('--rcp-product',action='store_true',help='Require actual first-dispatch production transport and streaming limits')
args = parser.parse_args()
if args.rcp_product:args.rcp=True
project, out = args.project.resolve(), args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
bundle = 'org.wordpress.harmony.integration.httpnativev1'
report = {'passed': False, 'agentResult': False, 'formalFourWayPassed': False,
          'nativeProductUiPassed': False, 'productFallbackFixed': False,
          'evidenceLevel': 'native-network-library-and-production-transport-observation',
          'package': bundle, 'installedConfirmed': False, 'uninstalled': False,
          'absenceVerified': False, 'cleanupErrors': [], 'service': {},
          'reverseMapping': {'createdByRun': False, 'preexisting': False},
          'phase': 'freezing-before-device-lease'}
for filename in ('native_http_harmony.py', 'native_http_fixture.py', 'cloud_account_fixture.py'):
    shutil.copyfile(Path(__file__).with_name(filename), out / filename)
receipt_file = project / '.benchmark-build-receipt.json'
receipt_bytes = receipt_file.read_bytes()
receipt = json.loads(receipt_bytes)
assert receipt['passed']
manifest = source_manifest(project)
assert manifest == receipt['sources']
assert bundle in (project / 'AppScope/app.json5').read_text(encoding='utf-8')
artifact = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
artifact_hash = hashlib.sha256(artifact.read_bytes()).hexdigest()
assert any(row['sha256'] == artifact_hash for row in receipt['artifacts'])
shutil.copyfile(artifact, out / 'subject.hap')
assert hashlib.sha256((out / 'subject.hap').read_bytes()).hexdigest() == artifact_hash
(out / 'build-receipt.json').write_bytes(receipt_bytes)
report['frozenArtifactSha256'] = artifact_hash
report['frozenSourceCount'] = len(manifest)
installed_attempted = False
initially_absent = None
mapping_attempted = False
dump_path = '/data/local/tmp/wp-http-probe-' + hashlib.sha256(str(out).encode()).hexdigest()[:12] + '.json'
dump_digest = None
dump_attempted = False

def save():
    (out / 'report.json').write_text(json.dumps(report, ensure_ascii=True, indent=2) + '\n', encoding='utf-8')

def command(*values):
    tail = ['shell', shlex.join(values[1:])] if values[0] == 'shell' else list(values)
    result = subprocess.run([str(hdc_bin()), '-t', args.serial, *tail], capture_output=True,
                            text=True, encoding='utf-8', errors='replace', timeout=45)
    assert result.returncode == 0 and '[Fail]' not in result.stdout, 'Harmony probe command failed: ' + values[0]
    return result.stdout

def absent():
    return re.search(r'(?<![\w.])' + re.escape(bundle) + r'(?![\w.])', command('shell', 'bm', 'dump', '-a')) is None

def flatten(node):
    yield node.get('attributes', {})
    for child in node.get('children', []):
        yield from flatten(child)

def dump(name):
    global dump_digest, dump_attempted
    if dump_digest is not None:
        assert command('shell', 'sha256sum', dump_path).split()[0] == dump_digest
    dump_attempted = True
    command('shell', 'uitest', 'dumpLayout', '-p', dump_path)
    target = out / (name + '.json')
    command('file', 'recv', dump_path, str(target))
    dump_digest = hashlib.sha256(target.read_bytes()).hexdigest()
    return list(flatten(json.loads(target.read_text(encoding='utf-8'))))

report['phase'] = 'waiting-device-lease'
save()
with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lease:
    flock(lease, LOCK_EX)
    try:
        assert receipt_file.read_bytes() == receipt_bytes and source_manifest(project) == manifest
        assert hashlib.sha256(artifact.read_bytes()).hexdigest() == artifact_hash
        initially_absent = absent()
        assert initially_absent, 'Preserve preexisting probe package'
        report['availableMiBBeforeInstall'] = available_mib()
        assert report['availableMiBBeforeInstall'] >= 2048, 'Native startup resource gate unavailable'
        assert command('shell', 'sh', '-c', 'if [ -e ' + dump_path + ' ]; then echo exists; else echo absent; fi').strip() == 'absent'
        with native_http_fixture(report['service'], port=18788, extended=args.rcp_product):
            pattern = r'^' + re.escape(args.serial) + r'\s+tcp:18788\s+tcp:18788\s+\[Reverse\]'
            mappings = command('fport', 'ls')
            report['reverseMapping']['preexisting'] = bool(re.search(pattern, mappings, re.M))
            if not report['reverseMapping']['preexisting']:
                assert not re.search(r'tcp:18788\s+tcp:18788\b', mappings), 'Preserve incompatible existing mapping'
                mapping_attempted = True
                command('rport', 'tcp:18788', 'tcp:18788')
                assert re.search(pattern, command('fport', 'ls'), re.M)
                report['reverseMapping']['createdByRun'] = True
            installed_attempted = True
            output = command('install', str(out / 'subject.hap'))
            report['installedConfirmed'] = 'install bundle successfully' in output.lower()
            assert report['installedConfirmed'], 'Native HTTP probe installation failed'
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            deadline = time.monotonic() + 45
            while time.monotonic() < deadline:
                rows = dump('ready')
                button = next((row for row in rows if row.get('id') == 'http-reference-run' and row.get('visible') == 'true'), None)
                if button:
                    break
                time.sleep(.5)
            else:
                raise AssertionError('Native HTTP probe UI did not appear')
            bounds = list(map(int, re.findall(r'-?\d+', button['bounds'])))
            assert len(bounds) == 4
            command('shell', 'uitest', 'uiInput', 'click', str((bounds[0] + bounds[2]) // 2), str((bounds[1] + bounds[3]) // 2))
            report['phase'] = 'running-native-network-observations'
            save()
            deadline = time.monotonic() + 180
            while time.monotonic() < deadline:
                try:
                    native = json.loads(command('shell', 'cat', '/data/app/el2/100/base/' + bundle + '/haps/entry/files/http-probe.json'))
                    break
                except (AssertionError, json.JSONDecodeError):
                    time.sleep(.5)
            else:
                raise AssertionError('Native HTTP observations did not finish')
            (out / 'native-report.json').write_text(json.dumps(native, indent=2) + '\n', encoding='utf-8')
            assert native['completed'] and len(native['cases']) == (29 if args.rcp_product else 20 if args.rcp else 16)
            report['observedNativeCases'] = len(native['cases'])
            if args.rcp:
                rows=[row for row in native['cases'] if row['mode']=='rcp']
                assert len(rows)==4
                for row in rows:
                    assert row['errorCode']==0 and row['responseCode']==row['status']
                    assert row['body']=='public-redirect-response'
                    headers={key.lower():value for key,value in json.loads(row['headers'][0]).items()}
                    assert headers.get('location')=='/probe/final/rcp/'+str(row['status'])
                    cookies=headers.get('set-cookie')
                    assert 'public-probe-cookie=one; Path=/probe/final; HttpOnly' in (cookies if isinstance(cookies,list) else [cookies])
                    initial=[request for request in report['service']['requests'] if request['mode']=='rcp' and request['status']==row['status']]
                    assert len(initial)==1 and initial[0]['phase']=='start' and initial[0]['method']=='POST'
                report['nativeRcpSingleRequestStatusPassed']=True
                report['rcpBoundary']='Actual SDK autoRedirect:false; exactly one initial POST and no final follow. Product transport remains unchanged.'
            report['initialProductPostCounts'] = {str(status): len([row for row in report['service']['requests'] if row['mode'] == 'product' and row['status'] == status and row['phase'] == 'start' and row['method'] == 'POST']) for status in (302, 303, 307, 308)}
            if args.rcp_product:
                for status in (302,303,307,308):
                    product=next(row for row in native['cases'] if row['mode']=='product' and row['status']==status)
                    assert product['errorCode']==0 and product['responseCode']==200 and product['body']=='public-final-response'
                    requests=[row for row in report['service']['requests'] if row['mode']=='product' and row['status']==status]
                    assert len(requests)==2 and requests[0]['phase']=='start' and requests[0]['method']=='POST'
                    final=requests[1]
                    assert final['phase']=='final' and final['method']==('GET' if status in (302,303) else 'POST')
                    assert final['bodyLength']==(0 if status in (302,303) else 17)
                    assert final['contentType']==('' if status in (302,303) else 'text/plain')
                    assert 'public-probe-cookie=one' in final['cookie'] and 'public-second-cookie=two' in final['cookie']
                    streaming=next(row for row in native['cases'] if row['mode']=='rcpstream' and row['status']==status)
                    assert streaming['errorCode']==0 and streaming['responseCode']==status and streaming['body']=='public-redirect-response'
                    limited=next(row for row in native['cases'] if row['mode']=='rcplimit' and row['status']==status)
                    assert limited['errorCode']!=0 and 'exceeds its size limit' in limited['callbackResponse']
                    assert len([row for row in report['service']['requests'] if row['mode']=='rcplimit' and row['status']==status])==1
                unicode=next(row for row in native['cases'] if row['mode']=='rcputf8')
                assert unicode['responseCode']==200 and unicode['errorCode']==0 and unicode['body']=='public 汉 😀 body'
                report.update(nativeProductTransportPassed=True,productFallbackFixed=True,opaquePostReplayFixed=True,
                    nativeStreamingAndResponseLimitPassed=True,nativeUtf8BodyPassed=True,fullCookieParityPassed=False,
                    rcpBoundary='Actual SDK raw no-follow responses and production first-dispatch redirect chain; no opaque-error write replay.')
            report['observationBoundary'] = ('Actual production first-dispatch redirect/method/body/cookie/stream-limit/UTF8 component acceptance; no complete product UI or full cookie-jar claim.' if args.rcp_product else 'Collection PASS records actual OS behavior and source transport POST counts. It does not mark the fallback fixed or broader product acceptance.')
            report['passed'] = True
    except BaseException as error:
        report['error'] = str(error)
        raise
    finally:
        # Every cleanup is independently attempted even after business/UI failure.
        if initially_absent and installed_attempted:
            try:
                if not absent():
                    report['installedConfirmed'] = True
            except Exception as error:
                report['cleanupErrors'].append('installation confirmation: ' + str(error))
            if report['installedConfirmed']:
                try:
                    command('shell', 'aa', 'force-stop', bundle)
                except Exception as error:
                    report['forceStopError'] = str(error)
                try:
                    command('uninstall', bundle)
                except Exception as error:
                    report['cleanupErrors'].append('uninstall: ' + str(error))
        for key, work in [('absenceVerified', absent),
                          ('processAbsenceVerified', lambda: not re.search(r'(?<![\w.])' + re.escape(bundle) + r'(?![\w.])', command('shell', 'ps', '-A')))]:
            try:
                report[key] = bool(work()) if initially_absent else False
                if initially_absent:
                    assert report[key]
            except Exception as error:
                report['cleanupErrors'].append(key + ': ' + str(error))
        report['uninstalled'] = report['installedConfirmed'] and report['absenceVerified']
        try:
            if mapping_attempted:
                current = command('fport', 'ls')
                if re.search(pattern, current, re.M):
                    command('fport', 'rm', 'tcp:18788', 'tcp:18788')
                report['reverseMapping']['removedAndAbsenceVerified'] = not re.search(pattern, command('fport', 'ls'), re.M)
                assert report['reverseMapping']['removedAndAbsenceVerified']
            elif report['reverseMapping']['preexisting']:
                report['reverseMapping']['preexistingPreservedVerified'] = bool(re.search(pattern, command('fport', 'ls'), re.M))
                assert report['reverseMapping']['preexistingPreservedVerified']
        except Exception as error:
            report['cleanupErrors'].append('reverse mapping: ' + str(error))
        try:
            if initially_absent:
                rows = dump('cleanup-dialogs')
                text = ' '.join(str(row.get('text', '')) + ' ' + str(row.get('bundleName', '')) for row in rows)
                anr = any(value in text.lower() for value in ('not responding', 'isn\u2019t responding', "isn't responding", '\u65e0\u54cd\u5e94'))
                report['ownedAnrAbsenceVerified'] = not (anr and (bundle in text or 'WordPress HTTP reference' in text))
                # A generic WordPress dialog cannot be attributed safely; retain
                # it and fail this check instead of claiming owned absence.
                assert not (anr and 'WordPress' in text and bundle not in text and 'WordPress HTTP reference' not in text), 'Ambiguous WordPress ANR ownership'
                assert report['ownedAnrAbsenceVerified']
        except Exception as error:
            report['cleanupErrors'].append('owned ANR: ' + str(error))
        try:
            if dump_attempted:
                assert dump_digest is not None and command('shell', 'sha256sum', dump_path).split()[0] == dump_digest
                command('shell', 'rm', dump_path)
                report['temporaryDumpRemoved'] = command('shell', 'sh', '-c', 'if [ -e ' + dump_path + ' ]; then echo exists; else echo absent; fi').strip() == 'absent'
                assert report['temporaryDumpRemoved']
        except Exception as error:
            report['cleanupErrors'].append('temporary dump: ' + str(error))
        try:
            assert receipt_file.read_bytes() == receipt_bytes and source_manifest(project) == manifest
            assert hashlib.sha256(artifact.read_bytes()).hexdigest() == artifact_hash
            report['sourceInputsUnchanged'] = True
        except Exception as error:
            report['cleanupErrors'].append('source inputs: ' + str(error))
        report['credentialStorageCleanup'] = {'testCredentialsUsed': False, 'ownedAppStorageRemovedByVerifiedUninstall': report['uninstalled']}
        if report['cleanupErrors']:
            report['passed'] = False
        report['phase'] = 'finished'
        save()
assert report['passed'] and report['uninstalled'] and report['absenceVerified']
