"""Verify completed WordPress rounds have no package/process/owned ANR dialog.

No application is installed or launched. Only a stale ANR dialog positively
identified as one of the already-uninstalled reference rounds may be dismissed.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shlex
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--serial', required=True)
parser.add_argument('--evidence', type=Path, required=True)
parser.add_argument('--report', type=Path, action='append', required=True)
args = parser.parse_args()
out = args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
checks = []
for previous in args.report:
    prior = json.loads(previous.read_text())
    assert prior['uninstalled'] and prior['absenceVerified'], 'Reference round has not finished its package cleanup'
    package = prior.get('package')
    if not package:
        package = json.loads(previous.with_name('build-receipt.json').read_text())['applicationId']
    assert package in ('com.jetpack.android.beta', 'org.wordpress.domaintiming.reference237')
    label = 'Jetpack Beta'
    if package != 'com.jetpack.android.beta':
        project = Path(prior['sourceBinding']['resourceIsolation']['projectOutput'])
        manifest = ET.fromstring((ROOT / project / 'app/src/main/AndroidManifest.xml').read_text())
        label = manifest.find('application').get('{http://schemas.android.com/apk/res/android}label', package)
    checks.append({'package': package, 'label': label, 'reference': str(previous),
                   'referenceSha256': hashlib.sha256(previous.read_bytes()).hexdigest(),
                   'originalRunPassed': prior['passed']})
report = {'passed': False, 'agentResult': False, 'nativeProductRegression': False,
          'kind': 'post-run-owned-cleanup-verification', 'checks': checks,
          'installedOrLaunchedApp': False, 'temporaryDumpRemoved': False}
binary = str(android_sdk() / 'platform-tools/adb.exe')


def command(*values):
    parts = ('shell', shlex.join(values[1:])) if values[0] == 'shell' else values
    result = subprocess.run([binary, '-s', args.serial, *parts], capture_output=True,
                            text=True, encoding='utf-8', errors='replace', timeout=45)
    if result.returncode:
        raise RuntimeError('Read-only cleanup check command failed: ' + values[0])
    return result.stdout


remote = '/data/local/tmp/wordpress-cleanup-check-' + str(time.time_ns()) + '.xml'
expected_dump_hash = None
dump_attempted = False


def digest():
    value = command('shell', 'sh', '-c', 'if [ -f ' + remote + ' ]; then sha256sum ' + remote + '; else echo absent; fi').strip()
    if value == 'absent':
        return None
    match = re.match(r'^([0-9a-fA-F]{64})\s', value)
    assert match, 'Cannot verify the temporary UI dump hash'
    return match[1].lower()


def tree():
    global expected_dump_hash, dump_attempted
    if expected_dump_hash is not None:
        assert digest() == expected_dump_hash, 'Owned UI dump changed unexpectedly'
    dump_attempted = True
    command('shell', 'uiautomator', 'dump', remote)
    expected_dump_hash = digest()
    assert expected_dump_hash is not None
    return ET.fromstring(command('shell', 'cat', remote))


def anr_for(root, label):
    texts = [node.get('text', '') for node in root.iter('node') if node.get('package') == 'android']
    joined = '\n'.join(texts)
    return label in joined and any(marker in joined for marker in ("isn't responding", 'not responding', 'keeps stopping'))


with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lease:
    flock(lease, LOCK_EX)
    try:
        assert digest() is None, 'Temporary cleanup-check path already exists'
        root = tree()
        for item in checks:
            package = item['package']
            item['packageAbsenceVerified'] = 'package:' + package not in command('shell', 'pm', 'list', 'packages', package).splitlines()
            processes = command('shell', 'ps', '-A', '-o', 'PID,NAME').splitlines()
            item['ownedProcessAbsenceVerified'] = not any(line.split() and
                (line.split()[-1] == package or line.split()[-1].startswith(package + ':')) for line in processes)
            assert item['packageAbsenceVerified'], 'A package has appeared since the completed round; preserve it'
            item['ownedAnrDialogDetected'] = anr_for(root, item['label'])
            item['ownedAnrDialogDismissed'] = False
            if item['ownedAnrDialogDetected']:
                close = next((node for node in root.iter('node') if node.get('package') == 'android' and
                              (node.get('resource-id', '').endswith('/aerr_close') or node.get('text') == 'Close app')), None)
                assert close is not None, 'Owned stale ANR dialog has no close control'
                bounds = [int(value) for value in re.findall(r'\d+', close.get('bounds', ''))]
                assert len(bounds) == 4
                command('shell', 'input', 'tap', str((bounds[0] + bounds[2]) // 2), str((bounds[1] + bounds[3]) // 2))
                item['ownedAnrDialogDismissed'] = True
                root = tree()
            item['ownedAnrAbsenceVerified'] = not anr_for(root, item['label'])
            assert item['ownedProcessAbsenceVerified'] and item['ownedAnrAbsenceVerified']
        report['passed'] = True
    except BaseException as error:
        report['error'] = str(error)
        raise
    finally:
        try:
            if dump_attempted:
                current = digest()
                if current is not None:
                    assert expected_dump_hash is not None and current == expected_dump_hash
                    command('shell', 'rm', remote)
                report['temporaryDumpRemoved'] = digest() is None
                assert report['temporaryDumpRemoved']
        except Exception as error:
            report['passed'] = False
            report['cleanupError'] = str(error)
        (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
assert report['passed'] and report['temporaryDumpRemoved']
