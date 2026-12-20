"""WIKI Batch 4C Android verification (`main.intent.external-article`):
Launches `android.intent.action.VIEW` with `https://en.wikipedia.org/wiki/Earth` against
upstream `prodDebug` APK (`org.wikipedia`), skips onboarding if present, verifies the Earth
article loads cleanly, then uninstalls cleanly.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'external-article-intent-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'externalArticleIntentOpensEarth': False,
        },
        'passed': False,
        'verdict': 'FAIL',
        'publicWikipedia': True,
        'counterpartOf': 'harmony-external-article-p1-smoke-20261216-v1',
        'subjectApkCopiedToEvidence': False,
        'artifact': {
            'sha256': digest,
            'bytes': apk.stat().st_size,
            'kind': 'upstream-prodDebug-r50566',
            'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
            'reuseMatchedBaseline': digest.startswith('c286ec73a08b'),
        },
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())

    def command(*values, timeout=60):
        result = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-extart-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                try:
                    command('shell', 'uiautomator', 'dump', remote)
                except RuntimeError:
                    if attempt == 2:
                        raise
                    time.sleep(1.5)
                    continue
                payload = command('shell', 'cat', remote)
                if '<hierarchy' in payload:
                    (out / (name + '.xml')).write_text(payload, encoding='utf8')
                    return ET.fromstring(payload)
            except Exception:
                if attempt == 2:
                    raise
            time.sleep(1.2)
        raise RuntimeError('Android UI dump failed for ' + name)

    def matches(tree, value, field='resource-id'):
        return [n for n in tree.iter('node') if n.get(field) == value]

    def tap_node(node, name):
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', node.get('bounds')))
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': name, 'bounds': node.get('bounds'), 'realUi': True})
        time.sleep(0.8)

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(apk), timeout=180)

            # Initialize onboarding skip once so external link lands straight into reader
            command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
            time.sleep(2.5)
            overlay_ids = [
                package + ':id/fragment_onboarding_skip_button',
                package + ':id/view_announcement_action_negative',
                package + ':id/closeButton',
                'com.android.permissioncontroller:id/permission_allow_button',
            ]
            for idx in range(4):
                tree = dump('01-launch-' + str(idx))
                hit = next((matches(tree, oid)[0] for oid in overlay_ids if matches(tree, oid)), None)
                if hit is None:
                    break
                tap_node(hit, 'dismiss-launch-' + str(idx))
                time.sleep(1.2)

            command('shell', 'am', 'force-stop', package)
            time.sleep(0.5)
            command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', 'https://en.wikipedia.org/wiki/Earth', '-p', package)

            deadline = time.monotonic() + 60
            found_earth = False
            while time.monotonic() < deadline:
                tree = dump('02-external-earth')
                hit = next((matches(tree, oid)[0] for oid in overlay_ids if matches(tree, oid)), None)
                if hit is not None:
                    tap_node(hit, 'dismiss-reader-overlay')
                    time.sleep(1.0)
                    continue
                has_toolbar = bool(matches(tree, package + ':id/page_toolbar')) or bool(matches(tree, package + ':id/page_contents_container'))
                has_earth = any('Earth' in (n.get('text') or '') for n in tree.iter('node'))
                if has_toolbar and has_earth:
                    found_earth = True
                    break
                time.sleep(1.5)
            assert found_earth, 'Expected PageActivity toolbar + Earth article text from external VIEW intent'
            report['behaviors']['externalArticleIntentOpensEarth'] = True
            report['passed'] = True
            report['verdict'] = 'PASS'
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            try:
                command('shell', 'am', 'force-stop', package)
            except Exception:
                pass
            try:
                command('uninstall', package)
                report['cleanupUninstalled'] = True
            except Exception as cleanup_error:
                report['cleanupUninstallWarning'] = str(cleanup_error)
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'behaviors': report['behaviors']}, indent=2))


if __name__ == '__main__':
    main()
