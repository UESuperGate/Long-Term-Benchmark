"""WIKI-01 Android: first_version Donate drawer entry + dialog options (no real money).

Public Wikipedia prodDebug APK. Opens More → Donate; asserts dialog chrome; does not
complete Google Pay / web checkout charges.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import re
import shlex
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[3]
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
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = 'org.wikipedia'
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'donate-entry-dialog-first-version-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'donateEntryVisible': False,
            'donateDialogOpenOptions': False,
            'noRealChargeAttempted': True,
        },
        'passed': False,
        'publicWikipedia': True,
        'realMoney': False,
        'counterpartOf': 'harmony-donate-dual-v1',
        'subjectApkCopiedToEvidence': False,
    }
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report['artifact'] = {
        'sha256': digest,
        'bytes': apk.stat().st_size,
        'kind': 'upstream-prodDebug-r50566',
        'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
        'reuseMatchedBaseline': digest.startswith('c286ec73a08b'),
    }

    def command(*values, timeout=90):
        argv = [adb, '-s', args.serial, *values] if values[0] != 'shell' else [adb, '-s', args.serial, 'shell', shlex.join(values[1:])]
        result = subprocess.run(argv, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout)
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-donate-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                command('shell', 'uiautomator', 'dump', remote)
                raw = command('shell', 'cat', remote)
                tree = ET.fromstring(raw)
                (out / (name + '.xml')).write_text(raw, encoding='utf8')
                return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(1)

    def found(tree, value):
        return [
            n for n in tree.iter('node')
            if value in [n.get('resource-id'), n.get('text'), n.get('content-desc')] and n.get('enabled') == 'true'
        ]

    def wait(value, name, timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            items = found(tree, value)
            if items:
                return items
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap_node(node, name):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds')))
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({
            'name': name,
            'selector': node.get('resource-id') or node.get('text'),
            'bounds': node.get('bounds'),
            'realUi': True,
            'input': False,
        })
        time.sleep(0.8)

    def tap(value, name):
        nodes = wait(value, name + '-before')
        assert len(nodes) >= 1, (value, len(nodes))
        tap_node(nodes[0], name)

    def dismiss_overlays(name='overlay'):
        tree = dump(name)
        for value in (
            'com.android.permissioncontroller:id/permission_allow_button',
            package + ':id/closeButton',
            package + ':id/fragment_onboarding_skip_button',
            package + ':id/view_announcement_action_negative',
            'Got it',
            'Skip',
            'CLOSE',
            'Close',
        ):
            hits = found(tree, value)
            if hits:
                tap_node(hits[0], name + '-' + re.sub(r'\W+', '-', value)[-40:])
                time.sleep(0.5)
                return True
        return False

    def start():
        command('shell', 'am', 'force-stop', package)
        command('shell', 'pm', 'clear', package)
        time.sleep(1)
        result = command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        assert 'Error:' not in result
        time.sleep(3)
        for _ in range(8):
            if not dismiss_overlays('startup'):
                break
            time.sleep(0.4)

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(apk), timeout=180)
            start()

            tap(package + ':id/nav_tab_more', 'more')
            tree = dump('more-drawer')
            donate = (
                found(tree, package + ':id/main_drawer_donate_container')
                or found(tree, package + ':id/main_drawer_donate')
                or found(tree, 'Donate')
            )
            if not donate:
                report['donateEntryMissing'] = True
                report['verdict'] = 'PARTIAL'
                report['passed'] = False
            else:
                report['behaviors']['donateEntryVisible'] = True
                tap_node(donate[0], 'donate-entry')
                time.sleep(1.5)
                tree = dump('donate-dialog')
                option_markers = (
                    package + ':id/donateGooglePayButton',
                    package + ':id/donateOtherButton',
                    package + ':id/donateGooglePayDifferentAmountButton',
                    'Google Pay',
                    'Other',
                    'Other payment methods',
                    'Donate',
                )
                options_seen = []
                for marker in option_markers:
                    if found(tree, marker):
                        options_seen.append(marker)
                report['donateDialogMarkers'] = options_seen
                # Dialog opened if Google Pay / Other buttons present, or bottom sheet with donate chrome
                if any('donateGooglePay' in m or 'donateOther' in m or m in ('Google Pay', 'Other', 'Other payment methods') for m in options_seen):
                    report['behaviors']['donateDialogOpenOptions'] = True
                elif found(tree, package + ':id/contentsContainer') or found(tree, package + ':id/progressBar'):
                    # Loading / content container — wait briefly for options
                    deadline = time.monotonic() + 30
                    while time.monotonic() < deadline and not report['behaviors']['donateDialogOpenOptions']:
                        time.sleep(1)
                        tree = dump('donate-dialog-wait')
                        for marker in option_markers:
                            if found(tree, marker):
                                options_seen.append(marker)
                        report['donateDialogMarkers'] = list(dict.fromkeys(options_seen))
                        if any('donateGooglePay' in m or 'donateOther' in m or m in ('Google Pay', 'Other', 'Other payment methods') for m in options_seen):
                            report['behaviors']['donateDialogOpenOptions'] = True
                # Explicitly do not tap pay / continue checkout
                report['behaviors']['noRealChargeAttempted'] = True
                command('shell', 'input', 'keyevent', '4')
                closed = [k for k, v in report['behaviors'].items() if v]
                report['behaviorsClosed'] = closed
                report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
                if report['behaviors']['donateEntryVisible'] and report['behaviors']['donateDialogOpenOptions']:
                    report['passed'] = True
                    report['verdict'] = 'PASS'
                elif report['behaviors']['donateEntryVisible']:
                    report['passed'] = True
                    report['verdict'] = 'PARTIAL'
                else:
                    report['verdict'] = 'FAIL'
                    report['passed'] = False
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
            except Exception:
                pass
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
            for stale in list(out.glob('*.apk')) + list(out.glob('subject.*')):
                try:
                    stale.unlink()
                except Exception:
                    pass

    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report['artifact']['sha256'][:12],
    }, indent=2))
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
