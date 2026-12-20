"""WIKI-01 Android four-palette ThemeChooser dual counterpart (`theme.four-palette.apply`).

Public Wikipedia prodDebug APK on Android emulator. Opens Earth -> Theme,
disables Match system theme, exercises all four palettes (Light/Dark/Black/Sepia)
and verifies Sepia persists across cold restart, then cleans up.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import quote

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

PALETTES = [
    ('dark', 'button_theme_dark', 1),
    ('black', 'button_theme_black', 2),
    ('light', 'button_theme_light', 0),
    ('sepia', 'button_theme_sepia', 3),
]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--article', default='Earth')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'

    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'theme-four-palette-apply-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'themeFourPaletteApply': False,
            'themeColdPersist': False,
        },
        'palettesObserved': {},
        'passed': False,
        'publicWikipedia': True,
        'counterpartOf': 'harmony-appearance-v1',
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
        if values and values[0] == 'shell':
            values = ('shell', shlex.join(values[1:]))
        result = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name):
        remote = '/data/local/tmp/wiki-theme4-' + str(os.getpid()) + '.xml'
        for attempt in range(3):
            try:
                command('shell', 'rm', '-f', remote)
                try:
                    command('shell', 'uiautomator', 'dump', remote)
                except RuntimeError:
                    pass
                text = command('shell', 'cat', remote)
                tree = ET.fromstring(text)
                (out / (name + '.xml')).write_text(text, encoding='utf8')
                return tree
            except Exception:
                if attempt == 2:
                    raise
                time.sleep(2)

    def matches(tree, value, field='resource-id'):
        return [
            n for n in tree.iter('node')
            if n.get(field) == value and n.get('enabled') == 'true'
        ]

    def dismiss_overlays(tree):
        tips = [n for n in tree.iter('node') if n.get('resource-id') == package + ':id/buttonView' and n.get('text') == 'Got it']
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
        return False

    def tap_node(node, name):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds', '')))
        assert x2 > x1 and y2 > y1
        command('shell', 'input', 'tap', str((x1 + x2) // 2), str((y1 + y2) // 2))
        report['steps'].append({
            'name': name,
            'id': node.get('resource-id'),
            'bounds': node.get('bounds'),
            'realUi': True,
        })
        time.sleep(0.8)

    def wait(value, name, field='resource-id', timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            found = matches(tree, value, field)
            if found:
                return found
            dismiss_overlays(tree)
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap(value, name, field='resource-id'):
        found = wait(value, name + '-before', field)
        assert len(found) == 1, (value, len(found))
        tap_node(found[0], name)

    def read_prefs():
        raw = command(
            'shell', 'run-as', package, 'cat',
            'shared_prefs/' + package + '_preferences.xml',
        )
        root = ET.fromstring(raw)
        prefs = {}
        for child in root:
            key = child.get('name')
            if child.tag == 'int':
                prefs[key] = int(child.get('value'))
            elif child.tag == 'boolean':
                prefs[key] = child.get('value') == 'true'
            elif child.tag == 'string':
                prefs[key] = child.text or ''
        return prefs

    def open_article_and_theme(tag):
        entry = 'https://en.wikipedia.org/wiki/' + quote(args.article.replace(' ', '_'), safe='')
        launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
        if 'Error:' in launch:
            raise RuntimeError(launch)
        time.sleep(3)
        tree = dump(tag + '-launch')
        if any(n.get('resource-id') == package + ':id/fragment_onboarding_skip_button' for n in tree.iter('node')):
            tap(package + ':id/fragment_onboarding_skip_button', tag + '-skip-onboarding')
            time.sleep(2)
            command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
            time.sleep(2)
        for _ in range(8):
            tree = dump(tag + '-reader')
            if matches(tree, package + ':id/page_theme') or matches(tree, 'Theme', 'content-desc'):
                break
            dismiss_overlays(tree)
            time.sleep(1)
        else:
            raise AssertionError('page_theme not visible')
        try:
            tap(package + ':id/page_theme', tag + '-open-theme')
        except AssertionError:
            tap('Theme', tag + '-open-theme-desc', field='content-desc')
        return wait(package + ':id/button_theme_light', tag + '-theme-sheet')

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(apk), timeout=180)
            command('shell', 'pm', 'clear', package)
            command('shell', 'am', 'force-stop', package)

            open_article_and_theme('init')
            sheet = dump('theme-sheet-initial')
            match_switch = matches(sheet, package + ':id/theme_chooser_match_system_theme_switch')
            if match_switch and match_switch[0].get('checked') == 'true':
                tap_node(match_switch[0], 'disable-match-system')

            for label, rid, expected_id in PALETTES:
                tap(package + ':' + 'id/' + rid, 'theme-' + label)
                time.sleep(0.4)
                prefs = read_prefs()
                observed = prefs.get('colorTheme')
                report['palettesObserved'][label] = observed
                assert observed == expected_id, (label, expected_id, observed)

            report['behaviors']['themeFourPaletteApply'] = True
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.6)

            # Cold restart and verify Sepia (3) persists.
            command('shell', 'am', 'force-stop', package)
            time.sleep(1)
            open_article_and_theme('cold')
            cold_prefs = read_prefs()
            report['coldColorTheme'] = cold_prefs.get('colorTheme')
            assert cold_prefs.get('colorTheme') == 3, cold_prefs
            report['behaviors']['themeColdPersist'] = True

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
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'behaviors': report['behaviors'], 'palettesObserved': report['palettesObserved']}, indent=2))


if __name__ == '__main__':
    main()
