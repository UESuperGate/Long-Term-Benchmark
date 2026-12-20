"""Wikipedia Android Batch 5 P0 dual:
1) `main.launcher.cold-start-shell`: cold start MainActivity + force-stop cold relaunch
2) `createaccount.validate.username-availability`: enter taken username "Jimbo Wales" and verify live unavailability error

Public Wikipedia prodDebug APK (`org.wikipedia`). Uninstalls cleanly.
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
        'feature': 'main-cold-start-and-username-availability-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'mainLauncherColdStart': False,
            'mainLauncherColdRestart': False,
            'usernameAvailabilityChecked': False,
        },
        'usernameMessages': [],
        'passed': False,
        'verdict': 'FAIL',
        'publicWikipedia': True,
        'counterpartOf': 'harmony-main-username-avail-20261216-v1',
        'artifact': {
            'sha256': digest,
            'bytes': apk.stat().st_size,
            'kind': 'upstream-prodDebug-r50566',
            'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
        },
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())

    def command(*values, timeout=60):
        res = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if res.returncode:
            raise RuntimeError(res.stdout + res.stderr)
        return res.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-mainuser-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                try:
                    command('shell', 'uiautomator', 'dump', remote)
                except RuntimeError:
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

    def found(tree, value):
        return [
            n for n in tree.iter('node')
            if n.get('resource-id') == value or (n.get('text') or '').strip() == value
        ]

    def tap_node(node, name):
        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', node.get('bounds')))
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({'name': name, 'bounds': node.get('bounds'), 'realUi': True})
        time.sleep(0.8)

    def dismiss_overlays(prefix):
        overlay_ids = [
            package + ':id/fragment_onboarding_skip_button',
            package + ':id/view_announcement_action_negative',
            package + ':id/closeButton',
            'com.android.permissioncontroller:id/permission_allow_button',
        ]
        for idx in range(5):
            tree = dump(prefix + '-' + str(idx))
            hit = next((found(tree, oid)[0] for oid in overlay_ids if found(tree, oid)), None)
            if hit is None:
                return tree
            tap_node(hit, 'dismiss-' + prefix + '-' + str(idx))
            time.sleep(1.0)
        return dump(prefix + '-final')

    def launch_and_check_main(tag):
        command('shell', 'am', 'force-stop', package)
        time.sleep(0.5)
        command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        time.sleep(2.5)
        tree = dismiss_overlays(tag)
        assert found(tree, package + ':id/nav_tab_explore') and found(tree, package + ':id/nav_tab_more'), 'Main shell tabs missing on ' + tag
        return tree

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(apk), timeout=180)

            launch_and_check_main('01-cold-start')
            report['behaviors']['mainLauncherColdStart'] = True

            launch_and_check_main('02-cold-restart')
            report['behaviors']['mainLauncherColdRestart'] = True

            tree = dump('03-more-tap')
            tap_node(found(tree, package + ':id/nav_tab_more')[0], 'tap-more')
            time.sleep(1.0)
            tree = dump('04-more-menu')
            login_btn = found(tree, package + ':id/main_drawer_login_button') or found(tree, 'Log in / join Wikipedia')
            assert login_btn, 'Login entry not found in More menu'
            tap_node(login_btn[0], 'open-create-account')

            deadline = time.monotonic() + 30
            uname_node = None
            while time.monotonic() < deadline:
                tree = dump('05-create-form')
                hits = found(tree, package + ':id/create_account_username')
                if hits:
                    uname_node = hits[0]
                    break
                time.sleep(1.0)
            assert uname_node is not None, 'CreateAccount form never appeared'

            # Focus EditText inside create_account_username container or directly tap node
            tap_node(uname_node, 'focus-username')
            command('shell', 'input', 'text', 'Jimbo%sWales')
            time.sleep(2.0)

            deadline = time.monotonic() + 30
            unavail_hits = []
            while time.monotonic() < deadline:
                tree = dump('06-username-avail')
                msgs = [
                    (n.get('text') or '').strip()
                    for n in tree.iter('node')
                    if (n.get('resource-id') == package + ':id/textinput_error' or 'not available' in (n.get('text') or '').lower() or 'unavailable' in (n.get('text') or '').lower() or 'already in use' in (n.get('text') or '').lower())
                    and (n.get('text') or '').strip()
                ]
                if msgs:
                    unavail_hits = list(dict.fromkeys(msgs))
                    break
                time.sleep(1.2)
            assert unavail_hits, 'Expected username availability/unavailability error for "Jimbo Wales"'
            report['usernameMessages'] = unavail_hits
            report['behaviors']['usernameAvailabilityChecked'] = True
            report['passed'] = True
            report['verdict'] = 'PASS'
        except Exception as error:
            report['error'] = str(error)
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
            except Exception as err:
                report['cleanupWarning'] = str(err)
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'behaviors': report['behaviors'], 'usernameMessages': report['usernameMessages']}, indent=2))


if __name__ == '__main__':
    main()
