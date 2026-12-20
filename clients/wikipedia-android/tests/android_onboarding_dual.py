"""WIKI-01 accelerated dual: app/onboarding skip + complete first-run (Android).

Prefer uninstall+fresh install. first_version APK (c286ec73a08b…).
Honest PARTIAL if already-seen state blocks intro.
HARD CLEANUP — uninstall + no APK copy in evidence.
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
    for stale in list(out.glob('*.xml')) + list(out.glob('*.png')) + list(out.glob('*.apk')):
        if stale.name in {'report.json', 'test-source.py', 'README.md'}:
            continue
        try:
            stale.unlink()
        except Exception:
            pass

    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    prefix = package + ':id/'

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'onboarding-skip-complete-first-run-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'freshInstallShowedOnboarding': False,
            'skipFirstRunToHome': False,
            'skipColdNoOnboarding': False,
            'completeFirstRunToHome': False,
            'completeColdNoOnboarding': False,
        },
        'passed': False,
        'partial': False,
        'publicWikipedia': True,
        'subjectApkCopiedToEvidence': False,
        'counterpartOf': 'harmony-onboarding-dual-v1',
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    report['artifact'] = {
        'sha256': hashlib.sha256(apk.read_bytes()).hexdigest(),
        'bytes': apk.stat().st_size,
        'kind': 'upstream-prodDebug-r50566',
        'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
        'reuseMatchedBaseline': hashlib.sha256(apk.read_bytes()).hexdigest().startswith('c286ec73a08b'),
    }

    def command(*values, timeout=60):
        result = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wikipedia-onboard-dual-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                try:
                    command('shell', 'uiautomator', 'dump', remote)
                except RuntimeError as warning:
                    (out / (name + '-dump-warning.txt')).write_text(str(warning), encoding='utf8')
                text = command('shell', 'cat', remote)
                tree = ET.fromstring(text)
                (out / (name + '.xml')).write_text(text, encoding='utf8')
                return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(2)

    def matches(tree, value, field='resource-id'):
        return [n for n in tree.iter('node') if n.get(field) == value and n.get('enabled') == 'true']

    def dismiss_overlays(tree):
        allow = [
            n for n in tree.iter('node')
            if (n.get('text') or '') in ('Allow', 'While using the app', 'ONLY THIS TIME') and n.get('clickable') == 'true'
        ]
        if allow:
            tap_node(allow[0], 'permission-allow')
            return True
        if matches(tree, package + ':id/closeButton'):
            tap_node(matches(tree, package + ':id/closeButton')[0], 'dismiss-promo-close')
            return True
        return False

    def tap_node(node, name):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds', '')))
        assert x2 > x1 and y2 > y1
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({
            'name': name,
            'id': node.get('resource-id'),
            'text': node.get('text'),
            'contentDesc': node.get('content-desc'),
            'bounds': node.get('bounds'),
            'realUi': True,
        })
        time.sleep(0.7)

    def tap(value, name, field='resource-id'):
        found = wait(value, name + '-before', field)
        assert len(found) >= 1, (value, len(found))
        tap_node(found[0], name)

    def wait(value, name, field='resource-id', timeout=70):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            found = matches(tree, value, field)
            if found:
                return found
            dismiss_overlays(tree)
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wikipedia-onboard-dual.png')
        command('pull', '/sdcard/wikipedia-onboard-dual.png', str(out / (name + '.png')))

    def has_onboarding(tree=None):
        tree = tree or dump('onboarding-probe')
        return bool(
            matches(tree, prefix + 'fragment_onboarding_skip_button')
            or matches(tree, prefix + 'fragment_onboarding_forward_button')
            or matches(tree, prefix + 'fragment_onboarding_done_button')
        )

    def has_home(tree=None):
        tree = tree or dump('home-probe')
        return bool(
            matches(tree, prefix + 'nav_tab_more')
            or matches(tree, prefix + 'nav_tab_explore')
            or matches(tree, prefix + 'nav_tab_search')
        )

    def fresh_install_and_start(tag):
        try:
            command('uninstall', package)
        except Exception:
            pass
        install = command('install', '-r', str(apk), timeout=180)
        report['install_' + tag] = install
        assert 'Success' in install
        command('shell', 'am', 'force-stop', package)
        command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        time.sleep(3)
        tree = dump(tag + '-first-screen')
        dismiss_overlays(tree)
        tree = dump(tag + '-first-screen-b')
        return tree

    def wait_home(name, timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            dismiss_overlays(tree)
            if has_home(tree) and not has_onboarding(tree):
                return tree
            if has_home(tree):
                return tree
            time.sleep(1)
        raise AssertionError('Home not reached: ' + name)

    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            # --- Path A: Skip ---
            tree = fresh_install_and_start('skip')
            showed = has_onboarding(tree)
            report['behaviors']['freshInstallShowedOnboarding'] = showed
            if not showed:
                report['partial'] = True
                report['alreadySeenNote'] = (
                    'Fresh install did not surface onboarding chrome; treating as already-seen / PARTIAL.'
                )
                capture('skip-already-seen')
            else:
                capture('skip-onboarding-shown')
                tap(prefix + 'fragment_onboarding_skip_button', 'skip-first-run')
                wait_home('skip-home')
                report['behaviors']['skipFirstRunToHome'] = True
                capture('skip-home')
                command('shell', 'am', 'force-stop', package)
                command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
                time.sleep(2)
                cold = dump('skip-cold')
                dismiss_overlays(cold)
                cold = dump('skip-cold-b')
                report['behaviors']['skipColdNoOnboarding'] = has_home(cold) and not has_onboarding(cold)
                capture('skip-cold')

            # --- Path B: Complete ---
            tree = fresh_install_and_start('complete')
            showed_b = has_onboarding(tree)
            if not showed_b:
                report['partial'] = True
                report['completeAlreadySeenNote'] = 'Complete-path fresh install lacked onboarding chrome.'
                capture('complete-already-seen')
            else:
                report['behaviors']['freshInstallShowedOnboarding'] = True
                capture('complete-onboarding-shown')
                for i in range(3):
                    if matches(dump('before-next-' + str(i)), prefix + 'fragment_onboarding_forward_button'):
                        tap(prefix + 'fragment_onboarding_forward_button', 'next-page-' + str(i))
                    time.sleep(0.6)
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline:
                    tree = dump('before-done')
                    if matches(tree, prefix + 'fragment_onboarding_done_button'):
                        tap(prefix + 'fragment_onboarding_done_button', 'complete-get-started')
                        break
                    if matches(tree, prefix + 'fragment_onboarding_forward_button'):
                        tap(prefix + 'fragment_onboarding_forward_button', 'next-toward-done')
                        continue
                    time.sleep(0.5)
                else:
                    raise AssertionError('onboarding done button not reached')
                wait_home('complete-home')
                report['behaviors']['completeFirstRunToHome'] = True
                capture('complete-home')
                command('shell', 'am', 'force-stop', package)
                command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
                time.sleep(2)
                cold = dump('complete-cold')
                dismiss_overlays(cold)
                cold = dump('complete-cold-b')
                report['behaviors']['completeColdNoOnboarding'] = has_home(cold) and not has_onboarding(cold)
                capture('complete-cold')

            skip_ok = report['behaviors']['skipFirstRunToHome'] and report['behaviors']['skipColdNoOnboarding']
            complete_ok = report['behaviors']['completeFirstRunToHome'] and report['behaviors']['completeColdNoOnboarding']
            if skip_ok and complete_ok:
                report['passed'] = True
            elif skip_ok or complete_ok:
                report['passed'] = False
                report['partial'] = True
            elif report['partial']:
                report['passed'] = False
            else:
                report['passed'] = False

            report['closedBehaviorIds'] = []
            if complete_ok:
                report['closedBehaviorIds'].append('onboarding.pages.four-and-complete-persist')
            if skip_ok:
                report['closedBehaviorIds'].append('onboarding.skip-first-run-persist')
            report['openBehaviorIds'] = ['onboarding.l10n-a11y-matrix']
            report['notReprovenHere'] = [
                'onboarding.incomplete.cold-resume',
                'onboarding.language-and-policy',
            ]
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
                capture('failure')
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
                report['uninstalled'] = True
            except Exception as cleanup_error:
                report['uninstallError'] = str(cleanup_error)
            for stale in list(out.glob('*.apk')):
                stale.unlink()
                report['deletedStaleApkCopy'] = True
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')

    print(json.dumps({
        'passed': report['passed'],
        'partial': report.get('partial'),
        'behaviors': report['behaviors'],
        'artifact': report.get('artifact', {}).get('sha256', '')[:12],
        'uninstalled': report.get('uninstalled'),
        'error': report.get('error'),
        'closed': report.get('closedBehaviorIds'),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
