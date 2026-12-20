"""WIKI-01 Android cross-language search fallback dual counterpart (`language.search.cross-lang-fallback`).

Public Wikipedia prodDebug APK on Android emulator. Adds Kikuyu (ki) alongside English (en),
selects KI in Search, searches "History of the New York Jets", verifies zero-result fallback
counts for EN, taps EN fallback row to surface the English article result, then uninstalls cleanly.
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
    out.mkdir(parents=True, exist_ok=False)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'language-search-cross-lang-fallback-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'kikuyuLanguageAdded': False,
            'crossLangFallbackCountsVisible': False,
            'englishFallbackResultsLoaded': False,
        },
        'fallbackTextsObserved': [],
        'query': 'History of the New York Jets',
        'passed': False,
        'publicWikipedia': True,
        'counterpartOf': 'harmony-search-language-v4',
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
        remote = '/data/local/tmp/wiki-langfb-' + str(os.getpid()) + '.xml'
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
                time.sleep(1.5)

    def matches(tree, value, field='resource-id'):
        return [n for n in tree.iter('node') if n.get(field) == value and n.get('enabled') == 'true']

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
        time.sleep(0.8)

    def wait(value, name, field='resource-id', timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            found = matches(tree, value, field)
            if found:
                return found
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap(value, name, field='resource-id'):
        found = wait(value, name + '-before', field)
        tap_node(found[0], name)

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception as warning:
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(apk), timeout=180)
            command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
            time.sleep(3)

            tree = dump('01-launch')
            if matches(tree, package + ':id/fragment_onboarding_skip_button'):
                tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding')
                time.sleep(1.5)

            # Open More -> Settings -> Wikipedia languages -> Add Kikuyu (ki)
            tap(package + ':id/nav_tab_more', 'more')
            for attempt in range(6):
                tree = dump('more-' + str(attempt))
                settings = matches(tree, package + ':id/main_drawer_settings_container')
                if settings:
                    tap_node(settings[0], 'settings')
                    break
                nodes = [n for n in tree.iter('node') if (n.get('text') or '') == 'Settings' and n.get('clickable') == 'true']
                if nodes:
                    tap_node(nodes[0], 'settings-text')
                    break
                time.sleep(0.5)
            else:
                raise AssertionError('Settings entry missing')

            for attempt in range(10):
                tree = dump('prefs-' + str(attempt))
                nodes = [n for n in tree.iter('node') if (n.get('text') or '') == 'Wikipedia languages' and n.get('enabled') == 'true']
                if nodes:
                    tap_node(nodes[0], 'open-wiki-languages')
                    break
                command('shell', 'input', 'swipe', '540', '1600', '540', '600', '400')
                time.sleep(0.5)
            else:
                raise AssertionError('Wikipedia languages missing')

            wait(package + ':id/wikipedia_languages_recycler', 'languages-list')
            for attempt in range(8):
                tree = dump('add-footer-' + str(attempt))
                add = [n for n in matches(tree, package + ':id/wiki_language_title') if 'Add' in (n.get('text') or '')]
                if add:
                    tap_node(add[0], 'add-language')
                    break
                command('shell', 'input', 'swipe', '540', '1600', '540', '800', '400')
                time.sleep(0.4)
            else:
                raise AssertionError('Add language footer missing')

            search = None
            for attempt in range(10):
                tree = dump('add-search-' + str(attempt))
                search = (
                    matches(tree, package + ':id/search_src_text')
                    or matches(tree, 'android:id/search_src_text')
                    or [n for n in tree.iter('node') if n.get('class') == 'android.widget.EditText']
                )
                if search:
                    break
                icons = [n for n in tree.iter('node') if 'Search' in ((n.get('content-desc') or '') + (n.get('text') or ''))]
                if icons:
                    tap_node(icons[0], 'open-add-search')
                time.sleep(0.5)
            assert search, 'Add language search missing'
            tap_node(search[0], 'focus-add-search')
            command('shell', 'input', 'text', 'Kikuyu')
            time.sleep(1.2)
            tree = dump('kikuyu-results')
            pick = next(
                (
                    n for n in tree.iter('node')
                    if n.get('enabled') == 'true'
                    and n.get('class') != 'android.widget.EditText'
                    and any(tok in (n.get('text') or '') for tok in ('Kikuyu', 'Gĩkũyũ', 'Gikuyu'))
                ),
                None,
            )
            assert pick is not None, 'Kikuyu language row missing'
            tap_node(pick, 'select-kikuyu')
            time.sleep(1.0)

            deadline = time.monotonic() + 30
            while time.monotonic() < deadline:
                tree = dump('languages-after-ki')
                if matches(tree, package + ':id/wikipedia_languages_recycler'):
                    break
                command('shell', 'input', 'keyevent', '4')
                time.sleep(0.7)
            report['behaviors']['kikuyuLanguageAdded'] = True

            # Return to MainActivity and open Search tab
            for _ in range(5):
                tree = dump('return-main')
                if matches(tree, package + ':id/nav_tab_search'):
                    break
                command('shell', 'input', 'keyevent', '4')
                time.sleep(0.8)

            tap(package + ':id/nav_tab_search', 'tab-search')
            search_bar = wait(package + ':id/search_card', 'search-card', timeout=30)
            tap_node(search_bar[0], 'open-search-fragment')

            # Select KI language tab in search_language_scroll_view
            ki_nodes = wait('KI', 'search-lang-tabs', field='text', timeout=30)
            tap_node(ki_nodes[0], 'select-ki-tab')

            src = wait(package + ':id/search_src_text', 'search-input', timeout=20)
            tap_node(src[0], 'focus-search-input')
            command('shell', 'input', 'text', 'History%sof%sthe%sNew%sYork%sJets')
            time.sleep(1.0)

            # Wait for NoSearchResults with non-zero English count ("<N> result" where N > 0)
            fallback_row = None
            deadline = time.monotonic() + 45
            while time.monotonic() < deadline:
                tree = dump('search-ki-fallback')
                texts = [(n.get('text') or '').strip() for n in tree.iter('node') if (n.get('text') or '').strip()]
                hits = [t for t in texts if re.match(r'^[1-9]\d*\s+result', t, re.I)]
                if hits:
                    report['fallbackTextsObserved'] = hits
                    # Find clickable parent/row containing the non-zero result count
                    for n in tree.iter('node'):
                        if n.get('clickable') == 'true':
                            sub_texts = [(c.get('text') or '').strip() for c in n.iter('node')]
                            if any(re.match(r'^[1-9]\d*\s+result', t, re.I) for t in sub_texts):
                                fallback_row = n
                                break
                    if fallback_row is not None:
                        break
                time.sleep(1.0)
            assert fallback_row is not None, 'Cross-language non-zero fallback count row not shown'
            report['behaviors']['crossLangFallbackCountsVisible'] = True

            # Tap the English fallback count row -> surfaces English article results
            tap_node(fallback_row, 'tap-en-fallback-row')
            deadline = time.monotonic() + 30
            found_jets = False
            while time.monotonic() < deadline:
                tree = dump('search-en-results')
                if any('History of the New York Jets' in (n.get('text') or '') for n in tree.iter('node')):
                    found_jets = True
                    break
                time.sleep(1.0)
            assert found_jets, 'Expected English fallback article "History of the New York Jets"'
            report['behaviors']['englishFallbackResultsLoaded'] = True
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
    print(json.dumps({'verdict': report['verdict'], 'passed': report['passed'], 'behaviors': report['behaviors'], 'fallbackTextsObserved': report['fallbackTextsObserved']}, indent=2))


if __name__ == '__main__':
    main()
