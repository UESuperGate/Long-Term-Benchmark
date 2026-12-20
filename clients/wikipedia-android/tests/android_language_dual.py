"""WIKI-01 accelerated dual: app/language add/remove + content switch + cold persist (Android).

Public Wikipedia on emulator. first_version. Reuses pinned prodDebug APK (c286ec73a08b…).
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
    for stale in list(out.glob('*.xml')) + list(out.glob('*.png')) + list(out.glob('*.apk')) + list(out.glob('*.json')):
        if stale.name in {'report.json', 'test-source.py', 'README.md', 'prefs.json', 'prefs-cold.json', 'prefs-restored.json'}:
            continue
        try:
            stale.unlink()
        except Exception:
            pass

    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'

    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'language-add-remove-content-cold-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'behaviors': {
            'languageAddPreferred': False,
            'contentLanguageSwitch': False,
            'coldPersistPreferred': False,
            'languageRemovePreferred': False,
            'articleLanguageLinkSwitch': False,
        },
        'passed': False,
        'publicWikipedia': True,
        'readingListsClaimed': False,
        'wikibaseClaimed': False,
        'subjectApkCopiedToEvidence': False,
        'counterpartOf': 'harmony-language-dual-v1',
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
        remote = '/data/local/tmp/wikipedia-lang-dual-' + str(os.getpid()) + '.xml'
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
        if matches(tree, package + ':id/fragment_onboarding_skip_button'):
            tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding')
            return True
        if matches(tree, package + ':id/closeButton'):
            tap_node(matches(tree, package + ':id/closeButton')[0], 'dismiss-promo-close')
            return True
        tips = [n for n in tree.iter('node') if n.get('resource-id') == package + ':id/buttonView' and n.get('text') == 'Got it']
        if tips:
            tap_node(tips[0], 'dismiss-tip')
            return True
        closes = [n for n in tree.iter('node') if (n.get('content-desc') or '') == 'Close' and n.get('clickable') == 'true']
        if closes:
            tap_node(closes[0], 'dismiss-promo-desc')
            return True
        allow = [
            n for n in tree.iter('node')
            if (n.get('text') or '') in ('Allow', 'While using the app', 'ONLY THIS TIME') and n.get('clickable') == 'true'
        ]
        if allow:
            tap_node(allow[0], 'permission-allow')
            return True
        return False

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

    def tap_text(label, name, *, exact=True, contains=False):
        tree = dump(name + '-scan')
        nodes = []
        for n in tree.iter('node'):
            text = n.get('text') or ''
            ok = text == label if exact and not contains else (label in text if contains or not exact else text == label)
            if ok and n.get('enabled') == 'true':
                nodes.append(n)
        clickable = [n for n in nodes if n.get('clickable') == 'true']
        use = clickable or nodes
        assert use, f'text not found: {label}'
        tap_node(use[0], name)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wikipedia-lang-dual.png')
        command('pull', '/sdcard/wikipedia-lang-dual.png', str(out / (name + '.png')))

    def read_prefs(tag='prefs'):
        raw = command('shell', 'run-as', package, 'cat', 'shared_prefs/' + package + '_preferences.xml')
        (out / (tag + '-raw.xml')).write_text(raw, encoding='utf8')
        root = ET.fromstring(raw)
        prefs = {}
        for child in root:
            key = child.get('name')
            if child.tag == 'string':
                prefs[key] = child.text or ''
            elif child.tag == 'int':
                prefs[key] = int(child.get('value'))
            elif child.tag == 'boolean':
                prefs[key] = child.get('value') == 'true'
            elif child.tag == 'long':
                prefs[key] = int(child.get('value'))
        (out / (tag + '.json')).write_text(json.dumps(prefs, indent=2), encoding='utf8')
        return prefs

    def language_list(prefs):
        raw = prefs.get('languageApp') or ''
        return [p for p in raw.split(',') if p]

    def open_wikipedia_languages(tag):
        wait(package + ':id/nav_tab_more', 'more-ready-' + tag)
        tap(package + ':id/nav_tab_more', 'more-' + tag)
        # Settings row in More drawer
        for attempt in range(8):
            tree = dump('more-drawer-' + tag + '-' + str(attempt))
            dismiss_overlays(tree)
            settings = matches(tree, package + ':id/main_drawer_settings_container')
            if settings:
                tap_node(settings[0], 'settings-' + tag)
                break
            # Fallback: text Settings
            nodes = [n for n in tree.iter('node') if (n.get('text') or '') == 'Settings' and n.get('clickable') == 'true']
            if nodes:
                tap_node(nodes[0], 'settings-text-' + tag)
                break
            time.sleep(0.5)
        else:
            raise AssertionError('Settings entry missing in More drawer')
        # Preference "Wikipedia languages"
        for attempt in range(12):
            tree = dump('prefs-' + tag + '-' + str(attempt))
            nodes = [
                n for n in tree.iter('node')
                if (n.get('text') or '') == 'Wikipedia languages' and n.get('enabled') == 'true'
            ]
            if nodes:
                tap_node(nodes[0], 'open-wiki-languages-' + tag)
                break
            # Scroll preference list
            command('shell', 'input', 'swipe', '540', '1600', '540', '600', '400')
            time.sleep(0.5)
        else:
            raise AssertionError('Wikipedia languages preference missing')
        wait(package + ':id/wikipedia_languages_recycler', 'languages-list-' + tag)

    def add_german(tag):
        # Footer "Add language"
        for attempt in range(8):
            tree = dump('add-footer-' + tag + '-' + str(attempt))
            nodes = matches(tree, package + ':id/wiki_language_title')
            add = [n for n in nodes if 'Add' in (n.get('text') or '')]
            if add:
                tap_node(add[0], 'add-language-' + tag)
                break
            command('shell', 'input', 'swipe', '540', '1600', '540', '800', '400')
            time.sleep(0.4)
        else:
            raise AssertionError('Add language footer missing')
        # Search box in AddLanguagesListActivity
        search = None
        for attempt in range(10):
            tree = dump('add-search-' + tag + '-' + str(attempt))
            search = (
                matches(tree, package + ':id/search_src_text')
                or matches(tree, 'android:id/search_src_text')
                or [n for n in tree.iter('node') if n.get('class') == 'android.widget.EditText' and n.get('focused') == 'true']
                or [n for n in tree.iter('node') if n.get('class') == 'android.widget.EditText']
            )
            if search:
                break
            # Tap search icon / menu
            icons = [n for n in tree.iter('node') if 'Search' in ((n.get('content-desc') or '') + (n.get('text') or ''))]
            if icons:
                tap_node(icons[0], 'open-search-' + tag)
            time.sleep(0.5)
        assert search, 'language search field missing'
        tap_node(search[0], 'focus-search-' + tag)
        command('shell', 'input', 'text', 'German')
        time.sleep(1.2)
        tree = dump('german-results-' + tag)
        # Row TextViews are often non-clickable; avoid the focused search EditText.
        candidates = [
            n for n in tree.iter('node')
            if n.get('enabled') == 'true'
            and n.get('class') != 'android.widget.EditText'
            and (n.get('text') or '') in ('Deutsch', 'German')
        ]
        named = [n for n in candidates if n.get('resource-id') == package + ':id/localized_language_name']
        deutsch = [n for n in candidates if (n.get('text') or '') == 'Deutsch']
        pick = named[0] if named else (deutsch[0] if deutsch else (candidates[0] if candidates else None))
        assert pick is not None, 'German language row missing'
        tap_node(pick, 'select-german-' + tag)
        time.sleep(1.2)
        # Back to languages list (may need one Back if still on add screen)
        deadline = time.monotonic() + 40
        while time.monotonic() < deadline:
            tree = dump('languages-after-add-' + tag)
            if matches(tree, package + ':id/wikipedia_languages_recycler') and any(
                (n.get('text') or '').upper() == 'DE' for n in matches(tree, package + ':id/langCodeText')
            ):
                break
            if matches(tree, package + ':id/wikipedia_languages_recycler'):
                # Recycler visible but DE not yet — still ok if later assert handles; try back once.
                break
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.8)
        else:
            raise AssertionError('Timed out returning to wikipedia languages after add')

    def codes_on_screen():
        tree = dump('codes-on-screen')
        # r/50566 renders the code in langCodeText; wiki_language_code is often empty.
        nodes = matches(tree, package + ':id/langCodeText') or matches(tree, package + ':id/wiki_language_code')
        return [
            (n.get('text') or '').strip().lower()
            for n in nodes
            if (n.get('text') or '').strip()
        ]

    def remove_language_code(code, tag):
        code = code.lower()
        # Long-press language row to enter remove mode
        tree = dump('before-remove-' + tag)
        rows = [
            n for n in tree.iter('node')
            if n.get('resource-id') in (package + ':id/langCodeText', package + ':id/wiki_language_code')
            and (n.get('text') or '').strip().lower() == code
        ]
        if not rows:
            # Fallback: language title (English / Deutsch)
            title = 'english' if code == 'en' else ('deutsch' if code == 'de' else code)
            rows = [
                n for n in tree.iter('node')
                if n.get('resource-id') == package + ':id/wiki_language_title'
                and title in (n.get('text') or '').strip().lower()
            ]
        assert rows, f'language code {code} not on screen'
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', rows[0].get('bounds', '')))
        command('shell', 'input', 'swipe', str((x1 + x2) // 2), str((y1 + y2) // 2), str((x1 + x2) // 2), str((y1 + y2) // 2), '1200')
        time.sleep(1.0)
        tree = dump('remove-mode-' + tag)
        # Ensure the target language checkbox is checked (long-press may select it already).
        codes = [
            n for n in tree.iter('node')
            if n.get('resource-id') == package + ':id/langCodeText'
            and (n.get('text') or '').strip().lower() == code
        ]
        checks = matches(tree, package + ':id/wiki_language_checkbox')
        target_code = codes[0] if codes else rows[0]
        # Pair checkbox by vertical proximity to code.
        tx1, ty1, tx2, ty2 = map(int, re.findall(r'\d+', target_code.get('bounds', '')))
        tcy = (ty1 + ty2) // 2
        paired = None
        for box in checks:
            bx1, by1, bx2, by2 = map(int, re.findall(r'\d+', box.get('bounds', '')))
            if abs(((by1 + by2) // 2) - tcy) < 80:
                paired = box
                break
        if paired is not None and paired.get('checked') != 'true':
            tap_node(paired, 'check-remove-' + tag)
            time.sleep(0.4)
        elif paired is None:
            command('shell', 'input', 'tap', str(max(80, tx1 - 120)), str(tcy))
            report['steps'].append({'name': 'check-remove-fallback-' + tag, 'code': code, 'realUi': True})
            time.sleep(0.4)
        tree = dump('remove-action-' + tag)
        remove_btns = (
            matches(tree, package + ':id/menu_delete_selected')
            or [
                n for n in tree.iter('node')
                if n.get('enabled') == 'true'
                and (
                    'Delete selected' in ((n.get('content-desc') or '') + (n.get('text') or ''))
                    or (n.get('text') or '') in ('Remove', 'Delete')
                )
            ]
        )
        assert remove_btns, 'delete/remove action missing'
        tap_node(remove_btns[0], 'confirm-remove-' + tag)
        time.sleep(0.7)
        tree = dump('remove-dialog-' + tag)
        oks = [
            n for n in tree.iter('node')
            if (n.get('text') or '') in ('OK', 'Remove', 'DELETE', 'Delete') and n.get('clickable') == 'true'
        ]
        if oks:
            tap_node(oks[0], 'dialog-remove-' + tag)
            time.sleep(0.6)
        # Exit action mode if still open.
        for _ in range(3):
            tree = dump('after-remove-mode-' + tag)
            if matches(tree, package + ':id/action_bar_title') and 'Remove' in (
                matches(tree, package + ':id/action_bar_title')[0].get('text') or ''
            ):
                command('shell', 'input', 'keyevent', '4')
                time.sleep(0.5)
            else:
                break

    def back_to_main(tag):
        for _ in range(5):
            tree = dump('back-' + tag)
            if matches(tree, package + ':id/nav_tab_more') or matches(tree, package + ':id/nav_tab_explore'):
                return
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.6)
        wait(package + ':id/nav_tab_more', 'main-' + tag, timeout=30)

    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', package)
            except Exception:
                pass
            install = command('install', '-r', str(apk), timeout=180)
            report['install'] = install
            assert 'Success' in install
            command('shell', 'am', 'force-stop', package)
            command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
            time.sleep(3)
            tree = dump('01-launch')
            if matches(tree, package + ':id/fragment_onboarding_skip_button'):
                tap(package + ':id/fragment_onboarding_skip_button', 'skip-onboarding')
                time.sleep(1.5)
            wait(package + ':id/nav_tab_more', 'home-ready')

            open_wikipedia_languages('add')
            before = codes_on_screen()
            report['languagesBefore'] = before
            add_german('add')
            after_add = codes_on_screen()
            report['languagesAfterAdd'] = after_add
            assert 'de' in after_add, after_add
            report['behaviors']['languageAddPreferred'] = True
            prefs = read_prefs('prefs-after-add')
            report['languageAppAfterAdd'] = language_list(prefs)
            capture('languages-after-add')

            # Content language switch: remove English so de becomes sole/primary.
            if 'en' in after_add and 'de' in after_add:
                remove_language_code('en', 'make-de-primary')
            codes = codes_on_screen()
            report['languagesAfterContentSwitch'] = codes
            prefs = read_prefs('prefs-content-switch')
            langs = language_list(prefs)
            report['languageAppContentSwitch'] = langs
            assert langs and langs[0] == 'de', langs
            report['behaviors']['contentLanguageSwitch'] = True
            capture('languages-de-primary')
            back_to_main('after-switch')

            # Cold persist
            command('shell', 'am', 'force-stop', package)
            command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
            time.sleep(2)
            wait(package + ':id/nav_tab_more', 'cold-home')
            cold = read_prefs('prefs-cold')
            cold_langs = language_list(cold)
            report['languageAppCold'] = cold_langs
            assert cold_langs and cold_langs[0] == 'de', cold_langs
            report['behaviors']['coldPersistPreferred'] = True
            open_wikipedia_languages('cold')
            cold_codes = codes_on_screen()
            report['languagesColdScreen'] = cold_codes
            assert 'de' in cold_codes, cold_codes
            capture('languages-cold')

            # Restore: add English back, remove German
            if 'en' not in cold_codes:
                # Add English similarly
                for attempt in range(8):
                    tree = dump('add-en-footer-' + str(attempt))
                    nodes = matches(tree, package + ':id/wiki_language_title')
                    add = [n for n in nodes if 'Add' in (n.get('text') or '')]
                    if add:
                        tap_node(add[0], 'add-language-en')
                        break
                    command('shell', 'input', 'swipe', '540', '1600', '540', '800', '400')
                    time.sleep(0.4)
                else:
                    raise AssertionError('Add language footer missing for English restore')
                search = None
                for attempt in range(10):
                    tree = dump('add-en-search-' + str(attempt))
                    search = (
                        matches(tree, package + ':id/search_src_text')
                        or matches(tree, 'android:id/search_src_text')
                        or [n for n in tree.iter('node') if n.get('class') == 'android.widget.EditText']
                    )
                    if search:
                        break
                    icons = [n for n in tree.iter('node') if 'Search' in ((n.get('content-desc') or '') + (n.get('text') or ''))]
                    if icons:
                        tap_node(icons[0], 'open-search-en')
                    time.sleep(0.4)
                assert search
                tap_node(search[0], 'focus-search-en')
                command('shell', 'input', 'text', 'English')
                time.sleep(1.0)
                tree = dump('english-results')
                candidates = [
                    n for n in tree.iter('node')
                    if n.get('enabled') == 'true'
                    and n.get('class') != 'android.widget.EditText'
                    and (n.get('text') or '') == 'English'
                ]
                named = [n for n in candidates if n.get('resource-id') == package + ':id/localized_language_name']
                pick = named[0] if named else (candidates[0] if candidates else None)
                assert pick is not None, 'English row missing'
                tap_node(pick, 'select-english')
                deadline = time.monotonic() + 40
                while time.monotonic() < deadline:
                    tree = dump('languages-after-en')
                    if matches(tree, package + ':id/wikipedia_languages_recycler'):
                        break
                    command('shell', 'input', 'keyevent', '4')
                    time.sleep(0.7)
                else:
                    raise AssertionError('Timed out returning after English add')

            remove_language_code('de', 'remove-de')
            final_codes = codes_on_screen()
            report['languagesAfterRemove'] = final_codes
            assert 'de' not in final_codes, final_codes
            assert 'en' in final_codes, final_codes
            report['behaviors']['languageRemovePreferred'] = True
            restored = read_prefs('prefs-restored')
            report['languageAppRestored'] = language_list(restored)
            capture('languages-restored')
            back_to_main('restored')

            # Optional: article language links (Earth → Deutsch)
            try:
                entry = 'https://en.wikipedia.org/wiki/Earth'
                command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
                wait(package + ':id/page_save', 'earth-reader', timeout=90)
                # Overflow → Language / page_language
                if matches(dump('reader-chrome'), package + ':id/page_language') or matches(dump('reader-chrome2'), 'Language', 'content-desc'):
                    try:
                        tap(package + ':id/page_language', 'page-language')
                    except AssertionError:
                        tap('Language', 'page-language-desc', field='content-desc')
                else:
                    tap(package + ':id/page_toolbar_button_show_overflow_menu', 'reader-overflow')
                    tap_text('Language', 'overflow-language', exact=False)
                # LangLinks activity
                deadline = time.monotonic() + 45
                while time.monotonic() < deadline:
                    tree = dump('langlinks')
                    de = [
                        n for n in tree.iter('node')
                        if n.get('enabled') == 'true'
                        and (
                            (n.get('text') or '') in ('Deutsch', 'German')
                            or 'Deutsch' in (n.get('text') or '')
                        )
                    ]
                    if de:
                        tap_node(de[0], 'open-deutsch-article')
                        time.sleep(2)
                        report['behaviors']['articleLanguageLinkSwitch'] = True
                        capture('de-article')
                        break
                    time.sleep(1)
            except Exception as link_error:
                report['articleLanguageLinkNote'] = str(link_error)

            report['passed'] = all([
                report['behaviors']['languageAddPreferred'],
                report['behaviors']['contentLanguageSwitch'],
                report['behaviors']['coldPersistPreferred'],
                report['behaviors']['languageRemovePreferred'],
            ])
            report['closedBehaviorIds'] = []
            if report['passed']:
                report['closedBehaviorIds'].append('language.preferred.persist-order')
            report['openBehaviorIds'] = [
                'language.system-suggestions',
                'language.ui-l10n-matrix',
                'language.search.cross-lang-fallback',  # still harmony-leaning prior evidence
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
        'behaviors': report['behaviors'],
        'artifact': report.get('artifact', {}).get('sha256', '')[:12],
        'uninstalled': report.get('uninstalled'),
        'error': report.get('error'),
        'closed': report.get('closedBehaviorIds'),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
