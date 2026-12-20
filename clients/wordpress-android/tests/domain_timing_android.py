"""Run locked upstream WordPress VM timing cases on Android, then verify uninstall."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-report', required=True, type=Path)
    parser.add_argument('--evidence', required=True, type=Path)
    parser.add_argument('--serial', required=True)
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    build = json.loads(args.build_report.read_text())
    assert build['passed']
    package = 'org.wordpress.domaintiming.reference237'
    report = {'passed': False, 'agentResult': False, 'formalFourWayPassed': False,
              'platform': 'android', 'evidenceLevel': build['sourceBinding'].get('nativeEvidenceLevel', 'native-original-viewmodel-with-injected-test-clock'),
              'package': package, 'uninstalled': False, 'absenceVerified': False,
              'sourceBinding': build['sourceBinding']}
    project = Path(build['sourceBinding']['resourceIsolation']['projectOutput'])
    if not project.is_absolute():
        project = ROOT / project

    def verify_inputs():
        expected = build['sourceBinding']['harnessInputManifest']
        actual = []
        for source in sorted(project.rglob('*')):
            relative = source.relative_to(project)
            if (source.is_file() and source.name not in ('source-binding.json', 'local.properties')
                    and not any(part in ('.gradle', '.kotlin', 'build') for part in relative.parts)):
                actual.append({'path': relative.as_posix(),
                               'sha256': hashlib.sha256(source.read_bytes()).hexdigest()})
        assert actual == expected, 'Native VM harness inputs changed after their frozen manifest'

    # This is the independently built component project only. Its fixed digest
    # lets freezing share the approved component slot instead of waiting on a
    # different product's full build again.
    shutil.copyfile(__file__, out / 'test-source.py')
    try:
        with lock_path('long-term-benchmark-android-component-build.lock').open('a+') as handle:
            flock(handle, LOCK_EX)
            verify_inputs()
            receipt_before = args.build_report.read_bytes()
            artifact = Path(build['artifact']['path'])
            assert hashlib.sha256(artifact.read_bytes()).hexdigest() == build['artifact']['sha256']
            shutil.copyfile(artifact, out / 'subject.apk')
            assert hashlib.sha256((out / 'subject.apk').read_bytes()).hexdigest() == build['artifact']['sha256']
            report['artifactSha256'] = build['artifact']['sha256']
            shutil.copyfile(args.build_report, out / 'build-report.json')
            badging = subprocess.run([str(android_sdk() / 'build-tools/36.0.0/aapt2.exe'),
                                      'dump', 'badging', str(out / 'subject.apk')],
                                     capture_output=True, text=True, check=True).stdout
            assert "package: name='" + package + "'" in badging, 'Unexpected component APK package'
            verify_inputs()
            assert args.build_report.read_bytes() == receipt_before, 'Component receipt changed during freeze'
    except BaseException as error:
        report['preflightError'] = str(error)
        report['deviceOperationsStarted'] = False
        (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
        raise
    binary = str(android_sdk() / 'platform-tools/adb.exe')

    def command(*values):
        result = subprocess.run([binary, '-s', args.serial, *values], capture_output=True,
                                text=True, encoding='utf8', errors='replace', timeout=60)
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def absent():
        return 'package:' + package not in command('shell', 'pm', 'list', 'packages', package).splitlines()

    installed = False
    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as handle:
        flock(handle, LOCK_EX)
        try:
            assert absent(), 'Timing probe requires an unused test package'
            report['install'] = command('install', str(out / 'subject.apk'))
            assert 'Success' in report['install'], 'Timing probe installation failed'
            installed = True
            report['launch'] = command('shell', 'am', 'start', '-W', '-n', package + '/.MainActivity')
            deadline = time.monotonic() + 60
            last_error = ''
            while time.monotonic() < deadline:
                try:
                    raw = command('shell', 'run-as', package, 'cat', 'files/domain-timing-report.json')
                    native = json.loads(raw)
                    (out / 'native-report.json').write_text(json.dumps(native, indent=2) + '\n')
                    report['native'] = native
                    assert native['passed'] and len(native['cases']) == 3, native
                    if 'purchaseBoundary' in build['sourceBinding']:
                        expected = {'dm_state_006_purchase_mode_entry', 'dm_state_007_cart_failure_retry',
                                    'dm_state_008_checkout_cancel', 'dm_state_009_checkout_success'}
                        purchase = native.get('purchaseViewModelCases', [])
                        assert len(purchase) == 4 and {case['caseId'] for case in purchase} == expected
                        assert all(case['passed'] for case in purchase)
                        report['purchaseInputBoundary'] = build['sourceBinding']['purchaseBoundary']
                    report['passed'] = True
                    break
                except (RuntimeError, json.JSONDecodeError) as error:
                    last_error = str(error)
                    time.sleep(.5)
            assert report['passed'], 'Original VM timing probe did not complete: ' + last_error
        except BaseException as error:
            report['error'] = str(error)
            raise
        finally:
            try:
                if installed:
                    report['uninstallOutput'] = command('uninstall', package)
                report['absenceVerified'] = absent()
                report['uninstalled'] = installed and report['absenceVerified']
                if not report['absenceVerified']:
                    report['passed'] = False
                    report['cleanupError'] = 'Installed timing test package remains present'
            except Exception as error:
                report['passed'] = False
                report['cleanupError'] = str(error)
            (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
        assert report['passed'] and report['absenceVerified'], report


if __name__ == '__main__':
    main()
