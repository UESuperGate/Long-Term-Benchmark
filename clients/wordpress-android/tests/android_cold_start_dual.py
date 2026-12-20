"""WordPress Android cold-start & cold-restart P0 verification (`WordPress.application_root.primary.entry`).

Installs upstream `org.wordpress.android-wordpress-vanilla-debug.apk` on Android emulator,
performs cold launch, verifies primary entry / login UI renders cleanly, performs force-stop +
cold relaunch, verifies cold restore UI, then uninstalls cleanly.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wordpress.android'
    apk = ROOT / '_sources/wordpress-baseline-236-complete/WordPress/build/outputs/apk/wordpressVanilla/debug/org.wordpress.android-wordpress-vanilla-debug.apk'
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'wordpress-cold-start-and-restart-p0',
        'serial': args.serial,
        'agentResult': False,
        'fullClientParity': False,
        'taskBindingsChanged': False,
        'behaviors': {
            'coldStartVerified': False,
            'coldRestartVerified': False,
        },
        'passed': False,
        'verdict': 'FAIL',
        'counterpartOf': 'harmony-p0p1-smoke-20261216-v1',
        'artifact': {
            'sha256': digest,
            'bytes': apk.stat().st_size,
            'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
        },
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())

    def command(*values, timeout=120):
        res = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if res.returncode:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name):
        remote = '/data/local/tmp/wp-cold-' + str(os.getpid()) + '.xml'
        for attempt in range(4):
            try:
                command('shell', 'rm', '-f', remote)
                try:
                    command('shell', 'uiautomator', 'dump', remote)
                except RuntimeError:
                    time.sleep(1.5)
                    continue
                text = command('shell', 'cat', remote)
                if '<hierarchy' in text:
                    (out / (name + '.xml')).write_text(text, encoding='utf8')
                    return ET.fromstring(text)
            except Exception:
                if attempt == 3:
                    raise
            time.sleep(1.2)
        raise RuntimeError('UI dump failed: ' + name)

    def wait_for_launch(name):
        command('shell', 'am', 'force-stop', package)
        time.sleep(0.5)
        command('shell', 'monkey', '-p', package, '-c', 'android.intent.category.LAUNCHER', '1')
        deadline = time.monotonic() + 90
        while time.monotonic() < deadline:
            tree = dump(name)
            texts = [(n.get('text') or '').strip() for n in tree.iter('node') if n.get('package') == package and (n.get('text') or '').strip()]
            if texts:
                return texts
            time.sleep(1.5)
        raise AssertionError('WordPress launcher UI never rendered for ' + name)

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception:
                pass
            report['install'] = command('install', '-r', str(apk), timeout=180)
            texts1 = wait_for_launch('01-cold-start')
            report['coldStartTexts'] = texts1[:12]
            report['behaviors']['coldStartVerified'] = True

            texts2 = wait_for_launch('02-cold-restart')
            report['coldRestartTexts'] = texts2[:12]
            report['behaviors']['coldRestartVerified'] = True

            report['passed'] = True
            report['verdict'] = 'PASS'
        except Exception as error:
            report['error'] = str(error)
            raise
        finally:
            try:
                command('shell', 'am', 'force-stop', package)
            except Exception:
                pass
            try:
                command('uninstall', package)
                report['cleanupUninstalled'] = True
            except Exception as err:
                report['cleanupWarning'] = str(err)
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'behaviors': report['behaviors']}, indent=2))


if __name__ == '__main__':
    main()
