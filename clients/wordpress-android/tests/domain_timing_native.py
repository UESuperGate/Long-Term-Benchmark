"""Run the exact production DomainSearch with the native injected-clock probe."""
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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', required=True, type=Path)
    parser.add_argument('--evidence', required=True, type=Path)
    parser.add_argument('--serial', required=True)
    args = parser.parse_args()
    project, out = args.project.resolve(), args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = 'org.wordpress.harmony.integration.domaintiming237'
    report = {'passed': False, 'agentResult': False, 'formalFourWayPassed': False,
              'platform': 'harmony', 'evidenceLevel': 'native-product-core-with-injected-test-clock',
              'package': package, 'uninstalled': False, 'absenceVerified': False}
    # Freeze the built input before waiting for the device, preserving lock order.
    shutil.copyfile(__file__, out / 'test-source.py')
    try:
        with lock_path('long-term-benchmark-full-build.lock').open('a+') as handle:
            flock(handle, LOCK_EX)
            receipt = json.loads((project / '.benchmark-build-receipt.json').read_text())
            assert receipt['passed']
            artifact = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
            digest = hashlib.sha256(artifact.read_bytes()).hexdigest()
            assert any(item['sha256'] == digest for item in receipt['artifacts'])
            shutil.copyfile(artifact, out / 'subject.hap')
            shutil.copyfile(project / '.benchmark-build-receipt.json', out / 'build-receipt.json')
            shutil.copyfile(project / 'contract-binding.json', out / 'contract-binding.json')
            report['artifactSha256'] = digest
            production = ROOT / 'clients/wordpress-android/harmony/entry/src/main/ets/core/DomainSearch.ts'
            assert production.read_bytes() == (project / 'entry/src/main/ets/core/DomainSearch.ts').read_bytes()
            report.update(json.loads((project / 'contract-binding.json').read_text()))
    except BaseException as error:
        report['preflightError'] = str(error)
        report['deviceOperationsStarted'] = False
        (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
        raise
    binary = str(hdc_bin())

    def command(*values):
        tail = ['shell', shlex.join(values[1:])] if values[0] == 'shell' else list(values)
        result = subprocess.run([binary, '-t', args.serial, *tail], capture_output=True,
                                text=True, encoding='utf8', errors='replace', timeout=60)
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def absent():
        return re.search(r'(?<![A-Za-z0-9_.])' + re.escape(package) + r'(?![A-Za-z0-9_.])',
                         command('shell', 'bm', 'dump', '-a')) is None

    installed = False
    with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as handle:
        flock(handle, LOCK_EX)
        try:
            assert absent(), 'Probe requires an unused test package; pre-existing packages are preserved'
            report['install'] = command('install', '-r', str(out / 'subject.hap'))
            assert 'install bundle successfully' in report['install'], 'Probe installation failed'
            installed = True
            report['launch'] = command('shell', 'aa', 'start', '-b', package, '-a', 'EntryAbility')
            deadline = time.monotonic() + 60
            last_error = ''
            while time.monotonic() < deadline:
                try:
                    raw = command('shell', 'cat', '/data/app/el2/100/base/' + package +
                                  '/haps/entry/files/domain-timing-report.json')
                    native = json.loads(raw)
                    (out / 'native-report.json').write_text(json.dumps(native, indent=2) + '\n')
                    report['native'] = native
                    assert native['passed'] and len(native['cases']) == 3, native
                    report['passed'] = True
                    break
                except (RuntimeError, json.JSONDecodeError) as error:
                    last_error = str(error)
                    time.sleep(.5)
            assert report['passed'], 'Native timing probe did not complete: ' + last_error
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
                    report['cleanupError'] = 'Test package remains installed'
            except Exception as error:
                report['passed'] = False
                report['cleanupError'] = str(error)
            (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
        assert report['passed'] and report['absenceVerified'], report


if __name__ == '__main__':
    main()
