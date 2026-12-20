"""WIKI-01 Android dual smoke: application_root start + bg/fg lifecycle.

Reuses local-service-v7 first_version APK (62178bde…; org.wikipedia.integration).
Dedicated asserts (not adjacency):
  1) Cold independent start → interactive Main chrome (nav_tab_more)
  2) Background (HOME) → foreground resume → interactive chrome restored
Optional: process-death relaunch. DownloadLease is Harmony-side; Android asserts
ActivityLifecycleHandler pause/resume via UI restore (no invent FileProvider).

Promote start-independent-client only when dedicatedColdStart passes on BOTH ends.
HARD CLEANUP: no APK/subject.* copied into evidence; uninstall on exit.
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

EXPECTED_APK_PREFIX = '62178bde2ebe'
DEFAULT_APK = (
    ROOT / '_sources/wikipedia-android-local-service-v7'
    / 'app/build/outputs/apk/prod/debug/app-prod-debug.apk'
)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--apk', type=pathlib.Path, default=DEFAULT_APK)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--package', default='org.wikipedia.integration')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = args.package
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    apk = args.apk.resolve()
    assert apk.is_file(), apk
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    assert digest.startswith(EXPECTED_APK_PREFIX), digest

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'approot-lifecycle-dual-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'dedicatedColdStartIndependentClient': False,
            'backgroundForegroundRestore': False,
            'downloadLeaseObservable': False,
            'processDeathRelaunch': False,
        },
        'passed': False,
        'computerUse': False,
        'counterpartOf': 'harmony-approot-lifecycle-dual-v1',
        'inventedDualPass': False,
        'subjectApkCopiedToEvidence': False,
        'fileProviderTouched': False,
        'servicesFlagsAsserted': False,
        'androidLifecycleSurface': (
            '_sources/wikipedia-baseline-50566/app/src/main/java/org/wikipedia/ActivityLifecycleHandler.kt'
        ),
        'leaseNote': 'DownloadLease is Harmony filesDir lock; Android asserts ActivityLifecycleHandler pause/resume via UI',
        'prepRef': 'audits/wikipedia_full_migration_20261210/approot-lifecycle-prep-20261214/report.json',
    }
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    report['artifact'] = {
        'sha256': digest,
        'bytes': apk.stat().st_size,
        'kind': 'first_version-private-mw-integration',
        'path': str(apk),
        'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
        'reuseMatchedExpected': digest.startswith(EXPECTED_APK_PREFIX),
        'productionRebuildReason': 'reuse local-service-v7 APK (62178bde…)',
    }
    (out / 'build-receipt.json').write_text(
        json.dumps({'artifact': report['artifact']}, indent=2),
        encoding='utf8',
    )

    def command(*values, timeout=90):
        if values and values[0] == 'shell':
            values = ('shell', shlex.join(values[1:]))
        result = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def soft(*values, timeout=45):
        if values and values[0] == 'shell':
            values = ('shell', shlex.join(values[1:]))
        result = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        return result.stdout + result.stderr

    def dump(name):
        remote = '/data/local/tmp/wikipedia-approot-lc-' + str(os.getpid()) + '.xml'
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
        tips = [
            n for n in tree.iter('node')
            if n.get('resource-id') == package + ':id/buttonView' and n.get('text') == 'Got it'
        ]
        if len(tips) == 1:
            tap_node(tips[0], 'dismiss-tip')
            return True
        games = [
            n for n in tree.iter('node')
            if n.get('resource-id') == package + ':id/closeButton'
            and any(x.get('text') == 'Wikipedia games' for x in tree.iter('node'))
        ]
        if games:
            tap_node(games[0], 'dismiss-games')
            return True
        if matches(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding')
            return True
        for text in ('Allow', 'While using the app', 'OK', 'Got it', 'Not now'):
            hits = [n for n in tree.iter('node') if n.get('text') == text and n.get('clickable') == 'true']
            if hits:
                tap_node(hits[0], 'dismiss-' + re.sub(r'\W+', '-', text))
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
            'bounds': node.get('bounds'),
            'realUi': True,
        })
        time.sleep(0.6)

    def tap(value, name, field='resource-id'):
        found = wait(value, name + '-before', field)
        assert len(found) >= 1, (value, len(found))
        tap_node(found[0], name)

    def wait(value, name, field='resource-id', timeout=90):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            found = matches(tree, value, field)
            if found:
                return found
            dismiss_overlays(tree)
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def pid_of():
        out_txt = soft('shell', 'pidof', package)
        parts = out_txt.strip().split()
        return parts[0] if parts and parts[0].isdigit() else ''

    def start_main():
        # Integration package id ≠ Java package; MainActivity stays org.wikipedia.main.*
        launch = command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        (out / 'launch-main.txt').write_text(launch, encoding='utf8')
        if 'Error:' in launch:
            raise RuntimeError(launch)
        time.sleep(2)
        return launch

    def wait_home_chrome(tag, timeout=100):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(tag)
            if matches(tree, package + ':id/nav_tab_more'):
                return tree
            if dismiss_overlays(tree):
                continue
            # Article host may hide bottom tabs; Back toward Main.
            if matches(tree, package + ':id/page_actions_tab_layout') or matches(tree, package + ':id/page_toolbar'):
                command('shell', 'input', 'keyevent', '4')
                time.sleep(0.8)
                continue
            time.sleep(1)
        raise AssertionError('nav_tab_more never appeared')

    device_lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with device_lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)

            report['install'] = command('install', '-r', str(apk), timeout=180)
            assert 'Success' in report['install']
            assert not list(out.glob('*.apk')), 'APK must not land in evidence'
            assert not (out / 'subject.hap').exists()
            command('shell', 'pm', 'clear', package)
            report['freshTestData'] = True
            command('shell', 'am', 'force-stop', package)

            # --- 1) Dedicated cold independent start ---
            start_main()
            wait_home_chrome('cold-start-home')
            cold_pid = pid_of()
            assert cold_pid, 'pid missing after cold start'
            report['coldStart'] = {
                'pid': cold_pid,
                'interactiveControl': package + ':id/nav_tab_more',
                'kind': 'am-start-MainActivity-no-evaluator',
            }
            report['behaviors']['dedicatedColdStartIndependentClient'] = True
            report['steps'].append({
                'name': 'dedicated-cold-start',
                'realUi': True,
                'pid': cold_pid,
                'observable': 'nav_tab_more',
            })

            # --- 2) Background → foreground ---
            command('shell', 'input', 'keyevent', '3')  # HOME
            time.sleep(1.5)
            dump('after-home')
            bg_pid = pid_of()
            report['backgroundPid'] = bg_pid
            # Resume via MainActivity (ActivityLifecycleHandler onResume path)
            start_main()
            wait_home_chrome('after-resume')
            resume_pid = pid_of()
            report['resume'] = {
                'pid': resume_pid,
                'sameProcess': bool(resume_pid) and resume_pid == cold_pid,
                'interactiveControl': package + ':id/nav_tab_more',
            }
            assert resume_pid, 'pid missing after resume'
            report['behaviors']['backgroundForegroundRestore'] = True
            report['steps'].append({
                'name': 'bg-fg-restore',
                'realUi': True,
                'pid': resume_pid,
                'sameProcess': report['resume']['sameProcess'],
            })
            # Honest: no Harmony-style downloads.lock on Android
            report['behaviors']['downloadLeaseObservable'] = False

            # --- 3) Optional process-death relaunch ---
            command('shell', 'am', 'force-stop', package)
            time.sleep(1)
            assert not pid_of(), 'process still alive after force-stop'
            start_main()
            wait_home_chrome('after-process-death')
            death_pid = pid_of()
            report['processDeath'] = {
                'pid': death_pid,
                'interactiveControl': package + ':id/nav_tab_more',
            }
            assert death_pid, 'pid missing after process-death relaunch'
            report['behaviors']['processDeathRelaunch'] = True

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'dedicatedColdStartIndependentClient', 'backgroundForegroundRestore'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            else:
                report['passed'] = bool(core & set(closed))
                report['verdict'] = 'PARTIAL' if report['passed'] else 'FAIL'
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
            for junk in list(out.glob('subject.hap')) + list(out.glob('*.apk')) + list(out.glob('subject.*')):
                try:
                    junk.unlink()
                    report['subjectArtifactDeleted'] = True
                except Exception:
                    pass
            report['subjectHapPresent'] = (out / 'subject.hap').exists()
            report['subjectApkPresent'] = bool(list(out.glob('*.apk')))

    (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'sha256': report.get('artifact', {}).get('sha256', '')[:12],
        'subjectHapPresent': report.get('subjectHapPresent'),
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'agentResult': False,
    }, indent=2, ensure_ascii=False))
    if not report.get('passed') and report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
