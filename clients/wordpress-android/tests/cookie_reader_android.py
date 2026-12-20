"""Collect original Android Cookie/Html references, then independently verify cleanup."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
import psutil

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--build-report', type=Path, required=True)
parser.add_argument('--serial', required=True)
parser.add_argument('--evidence', type=Path, required=True)
parser.add_argument('--wait-for-memory', action='store_true', help='Wait for2048MiB before taking the device lease; recheck under lease without waiting')
args = parser.parse_args()
out = args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
build_bytes = args.build_report.read_bytes()
build = json.loads(build_bytes)
assert build['passed'] and not build['deviceOperationsStarted']
binding = build['sourceBinding']
package = binding['package']
assert package == 'org.wordpress.reference.cookiehtml237'
project = ROOT / binding['resourceIsolation']['projectOutput']
artifact = Path(build['artifact']['path'])
report = {'passed': False, 'agentResult': False, 'formalFourWayPassed': False,
          'evidenceLevel': 'original-source-and-real-Android-library-reference-component',
          'nativeProductUiPassed': False, 'fullCookieParityPassed': False,
          'package': package, 'installedConfirmed': False, 'uninstalled': False,
          'absenceVerified': False, 'cleanupErrors': [], 'sourceBinding': binding,
          'phase': 'freezing-inputs'}
(out / 'runner-source.py').write_bytes(Path(__file__).read_bytes())
slug_module=None;slug_bytes=None
if binding.get('readerSlug'):
    slug_module=ROOT/'clients/wordpress-android/harmony/entry/src/main/ets/core/vendor/WordPressReaderSlug.js'
    slug_bytes=slug_module.read_bytes()
    assert hashlib.sha256(slug_bytes).hexdigest()==binding['readerSlug']['generatedModuleSha256']
    (out/'WordPressReaderSlug.mjs').write_bytes(slug_bytes)
    shutil.copyfile(Path(__file__).with_name('reader_slug_native_compare.mjs'),out/'reader_slug_native_compare.mjs')

def save():
    (out / 'report.json').write_text(json.dumps(report, ensure_ascii=True, indent=2) + '\n', encoding='utf-8')

def verify():
    if slug_module is not None:assert slug_module.read_bytes()==slug_bytes,'Reader slug module changed during native reference'
    actual = [{'path': p.relative_to(project).as_posix(), 'sha256': hashlib.sha256(p.read_bytes()).hexdigest()}
              for p in sorted(project.rglob('*')) if p.is_file() and p.name != 'source-binding.json']
    assert actual == binding['harnessInputManifest']
    assert hashlib.sha256((project / 'source-binding.json').read_bytes()).hexdigest() == build['sourceBindingSha256']
    assert args.build_report.read_bytes() == build_bytes
    assert hashlib.sha256(artifact.read_bytes()).hexdigest() == build['artifact']['sha256']

verify()
shutil.copyfile(artifact, out / 'subject.apk')
assert hashlib.sha256((out / 'subject.apk').read_bytes()).hexdigest() == build['artifact']['sha256']
(out / 'build-report.json').write_bytes(build_bytes)
verify()
adb = str(android_sdk() / 'platform-tools/adb.exe')
remote = '/data/local/tmp/wordpress-cookie-reference-' + str(time.time_ns()) + '.xml'
temporary_created = False
temporary_hash = None
install_attempted = False
preexisting = None

def command(*values, check=True):
    result = subprocess.run([adb, '-s', args.serial, *values], capture_output=True, text=True,
                            encoding='utf-8', errors='replace', timeout=45)
    if check and result.returncode:
        report.setdefault('commandErrors', []).append({'operation': values[0], 'stdout': result.stdout, 'stderr': result.stderr, 'exitCode': result.returncode})
        raise RuntimeError('Android reference command failed: ' + values[0])
    return result.stdout + result.stderr

def absent():
    return 'package:' + package not in command('shell', 'pm', 'list', 'packages', package).splitlines()

def tree():
    global temporary_created, temporary_hash
    if temporary_hash is not None:
        assert command('shell', 'sha256sum', remote).split()[0] == temporary_hash
    temporary_created = True
    command('shell', 'uiautomator', 'dump', remote)
    temporary_hash = command('shell', 'sha256sum', remote).split()[0]
    return ET.fromstring(command('shell', 'cat', remote))

def own_anr(root):
    texts = '\n'.join(node.get('text', '') for node in root.iter('node') if node.get('package') == 'android')
    return 'WordPress original references' in texts and any(value in texts for value in ("isn't responding", 'not responding', 'keeps stopping'))

if args.wait_for_memory:
    report['phase'] = 'waiting-memory-outside-device-lease'
    report['deviceOperationsStarted'] = False
    save()
    try:
        while psutil.virtual_memory().available // 1048576 < 2048:
            time.sleep(3)
    except BaseException as error:
        report.update(phase='cancelled-before-device-lease', errorClass=type(error).__name__)
        save()
        raise
report['phase'] = 'waiting-device-lease'
save()
with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lease:
    flock(lease, LOCK_EX)
    try:
        verify()
        preexisting = not absent()
        report['preexistingPackagePreserved'] = preexisting
        assert not preexisting, 'Preserve the preexisting reference package'
        assert 'absent' in command('shell', 'sh', '-c', '"if [ -e ' + remote + ' ]; then echo exists; else echo absent; fi"')
        report['availableMiBBeforeInstall'] = psutil.virtual_memory().available // 1048576
        assert report['availableMiBBeforeInstall'] >= 2048, 'Defer native startup until memory recovers'
        report['deviceOperationsStarted'] = True
        install_attempted = True
        output = command('install', str(out / 'subject.apk'))
        report['installedConfirmed'] = not absent()
        assert 'Success' in output and report['installedConfirmed'], 'Android component install failed'
        report['phase'] = 'running-native-references'
        save()
        command('shell', 'am', 'start', '-W', '-n', package + '/.MainActivity')
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            try:
                native = json.loads(command('shell', 'run-as', package, 'cat', 'files/reference.json'))
                break
            except (RuntimeError, json.JSONDecodeError):
                time.sleep(.5)
        else:
            raise RuntimeError('Original Android reference did not complete')
        (out / 'native-reference.json').write_text(json.dumps(native, ensure_ascii=True, indent=2) + '\n', encoding='utf-8')
        assert native['completed']
        scenarios = json.loads((project / 'assets/cookie-cases.json').read_text(encoding='utf-8'))
        titles = json.loads((project / 'assets/title-cases.json').read_text(encoding='utf-8'))
        assert len(native['cookieVectors']) == sum(len(row[3]) for row in scenarios)
        assert [row['input'] for row in native['readerTitleVectors']] == titles
        jvm = json.loads((ROOT / 'audits/wordpress_parallel_20261216/cookie-manager-source-oracle-v2/vectors.json').read_text(encoding='utf-8'))
        baseline={ (row['case'],row['url']):row for row in jvm }
        report['cookieJvmAndroidDifferences'] = [{'jvm': baseline[(right['case'],right['url'])], 'android': right} for right in native['cookieVectors'] if (right['case'],right['url']) in baseline and baseline[(right['case'],right['url'])]!=right]
        report['cookieQueriesWithoutJvmBaseline'] = len([row for row in native['cookieVectors'] if (row['case'],row['url']) not in baseline])
        if binding.get('extendedReader'):
            assert len(native['cookieStages'])==len(scenarios)
            assert all(isinstance(row.get('excerpt'),str) for row in native['readerTitleVectors'])
            report['readerExcerptQueries']=len(titles)
            report['cookieIntermediateStageQueries']=len(native['cookieStages'])
        if binding.get('readerSlug'):
            expected=(project/'assets/reader-slug-inputs.txt').read_text(encoding='ascii').splitlines()
            # Android Base64.DEFAULT accepts the CRLF asset line endings. The
            # primitive input is the decoded UTF16 byte sequence, not its
            # transport whitespace spelling. Keep exact byte/order validation.
            assert [base64.b64decode(row['inputBase64']) for row in native['readerSlugVectors']]==[base64.b64decode(row) for row in expected]
            result=subprocess.run(['node','--max-old-space-size=128',str(out/'reader_slug_native_compare.mjs'),str(out/'WordPressReaderSlug.mjs'),str(out/'native-reference.json'),str(out/'reader-slug-parity.json')],capture_output=True,text=True,encoding='utf8',timeout=20)
            (out/'reader-slug-compare.log').write_text(result.stdout+result.stderr,encoding='utf8')
            parity=json.loads((out/'reader-slug-parity.json').read_text(encoding='utf8'));report['readerSlugCases']=parity['cases'];report['readerSlugDifferences']=parity['differences']
            report['originalAndroidReaderSlugPassed']=parity['passed']
            assert result.returncode==0 and parity['passed'],'Actual Android URI/regex differs from the retained product module; differences preserved'
        report['cookieQueries'] = len(native['cookieVectors'])
        report['readerTitleQueries'] = len(titles)
        report['readerTitleExceptions'] = [row for row in native['readerTitleVectors'] if 'errorClass' in row]
        image_file = project / 'assets/private-image-cases.json'
        if image_file.exists():
            inputs = json.loads(image_file.read_text(encoding='utf-8'))
            vectors = native['privateImageVectors']
            assert len(vectors) == len(inputs)
            for source, vector in zip(inputs, vectors):
                assert all(vector.get(key) == value for key, value in source.items())
                assert isinstance(vector['attachBearer'], bool) and isinstance(vector['eligible'], bool)
                if not all(source[key] for key in ('privateSite', 'blogHttps', 'tokenPresent')):
                    assert vector['attachBearer'] is False
                if 'attacker' in source['url'] or 'i0.wp.com' in source['url']:
                    assert vector['attachBearer'] is False
            report['privateImageQueries'] = len(vectors)
            report['privateImageBoundary'] = binding['privateImageBoundary']
        if 'hourVectors' in native:
            assert len(native['weekdayVectors']) == 35 and len(native['hourVectors']) == 30
            formatter = ROOT / 'clients/wordpress-android/harmony/entry/src/main/ets/core/StatsFormatting.ts'
            snapshot = out / 'StatsFormatting.ts'
            snapshot.write_bytes(formatter.read_bytes())
            script = r"""const fs=require('fs'),ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');const out={};new Function('exports',ts.transpileModule(fs.readFileSync(process.argv[1],'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out);const native=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));console.log(JSON.stringify({weekdays:native.weekdayVectors.map(value=>({...value,weekday:out.statsPopularDay(value.day,value.locale)})),hours:native.hourVectors.map(value=>({...value,text:out.statsPopularHour(value.hour,value.locale,value.use24Hours)}))}));"""
            result = subprocess.run(['node', '--max-old-space-size=128', '-e', script, str(snapshot), str(out / 'native-reference.json')], capture_output=True, text=True, encoding='utf-8', timeout=20)
            assert result.returncode == 0
            actual = json.loads(result.stdout)
            report['dateFormattingReference'] = {
                'boundary': binding['dateFormattingBoundary'] + ' Comparison here executes the production formatter on host Intl only; native Harmony Intl and full UI/source parity remain separate.',
                'productionSourceSha256': hashlib.sha256(snapshot.read_bytes()).hexdigest(),
                'weekdayDifferences': [{'android': left, 'hostProduction': right} for left, right in zip(native['weekdayVectors'], actual['weekdays']) if left != right],
                'hourDifferences': [{'android': left, 'hostProduction': right} for left, right in zip(native['hourVectors'], actual['hours']) if left != right],
                'nativeHarmonyDateParityPassed': False,
            }
            assert formatter.read_bytes() == snapshot.read_bytes(), 'Production formatter changed during reference comparison'
        report['passed'] = True
    except BaseException as error:
        report['error'] = str(error)
        raise
    finally:
        # Cleanup actions are independent: a failed UI/ANR check never prevents
        # uninstall and a failed uninstall never prevents absence verification.
        if preexisting is False and install_attempted:
            if not report['installedConfirmed']:
                try:
                    report['installedConfirmed'] = not absent()
                except Exception as error:
                    report['cleanupErrors'].append('installation confirmation: ' + str(error))
            if report['installedConfirmed']:
                try:
                    command('shell', 'am', 'force-stop', package, check=False)
                except Exception as error:
                    report['forceStopError'] = str(error)
                try:
                    command('uninstall', package)
                except Exception as error:
                    report['cleanupErrors'].append('uninstall: ' + str(error))
        for name, work in [('absenceVerified', absent), ('processAbsenceVerified', lambda: not any(line.split() and (line.split()[-1] == package or line.split()[-1].startswith(package + ':')) for line in command('shell', 'ps', '-A', '-o', 'PID,NAME').splitlines()))]:
            try:
                report[name] = bool(work()) if not preexisting else False
                if not preexisting:
                    assert report[name], name
            except Exception as error:
                report['cleanupErrors'].append(name + ': ' + str(error))
        report['uninstalled'] = report['installedConfirmed'] and report['absenceVerified']
        try:
            if preexisting is False:
                root = tree()
                if own_anr(root):
                    close = next((node for node in root.iter('node') if node.get('package') == 'android' and node.get('resource-id', '').endswith('/aerr_close')), None)
                    assert close is not None
                    bounds = list(map(int, re.findall(r'\d+', close.get('bounds', ''))))
                    assert len(bounds) == 4
                    command('shell', 'input', 'tap', str((bounds[0] + bounds[2]) // 2), str((bounds[1] + bounds[3]) // 2))
                    root = tree()
                report['ownedAnrAbsenceVerified'] = not own_anr(root)
                assert report['ownedAnrAbsenceVerified']
        except Exception as error:
            report['cleanupErrors'].append('owned ANR: ' + str(error))
        try:
            if temporary_created:
                assert temporary_hash is not None and command('shell', 'sha256sum', remote).split()[0] == temporary_hash
                command('shell', 'rm', remote)
                report['temporaryDumpRemoved'] = 'absent' in command('shell', 'sh', '-c', '"if [ -e ' + remote + ' ]; then echo exists; else echo absent; fi"')
                assert report['temporaryDumpRemoved']
        except Exception as error:
            report['cleanupErrors'].append('temporary dump: ' + str(error))
        try:
            verify()
            report['sourceInputsUnchanged'] = True
        except Exception as error:
            report['cleanupErrors'].append('input verification: ' + str(error))
        report['credentialStorageCleanup'] = {'testCredentialsUsed': False, 'ownedAppStorageRemovedByVerifiedUninstall': report['uninstalled']}
        if report['cleanupErrors']:
            report['passed'] = False
        report['phase'] = 'finished'
        save()
assert report['passed'] and report['uninstalled'] and report['absenceVerified']
