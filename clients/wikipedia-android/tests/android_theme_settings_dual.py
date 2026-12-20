"""WIKI-01 batch C: Android ThemeChooser dual for theme / font / text-size / reading-focus.

Upstream prodDebug on emulator. Does not claim Match-system-theme transitions or full a11y matrix.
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
    report = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'theme-settings-font-textsize-focus-dual',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'passed': False,
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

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
        remote = '/data/local/tmp/wikipedia-theme-dual-' + str(os.getpid()) + '.xml'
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
        assert len(found) == 1, (value, len(found))
        tap_node(found[0], name)

    def capture(name):
        command('shell', 'screencap', '-p', '/sdcard/wikipedia-theme-dual.png')
        command('pull', '/sdcard/wikipedia-theme-dual.png', str(out / (name + '.png')))

    def read_prefs():
        # prodDebug is debuggable; PreferenceManager default file.
        raw = command(
            'shell',
            'run-as', package,
            'cat',
            'shared_prefs/' + package + '_preferences.xml',
        )
        (out / 'prefs-raw.xml').write_text(raw, encoding='utf8')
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
        (out / 'prefs.json').write_text(json.dumps(prefs, indent=2), encoding='utf8')
        return prefs

    def text_size_percent(tree):
        nodes = matches(tree, package + ':id/text_size_percent')
        texts = [(n.get('text') or '').strip() for n in nodes if (n.get('text') or '').strip()]
        assert texts, 'text_size_percent missing'
        match = re.search(r'(\d+)%', texts[0])
        assert match, texts[0]
        return int(match.group(1)), texts[0]

    def open_theme_chooser(tag):
        # Article action bar Theme control.
        try:
            tap(package + ':id/page_theme', 'open-theme-' + tag)
        except AssertionError:
            # Fallback: content-desc Theme
            tap('Theme', 'open-theme-desc-' + tag, field='content-desc')
        wait(package + ':id/button_theme_light', 'theme-sheet-' + tag)

    apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    report['artifact'] = {
        'path': str(apk),
        'sha256': hashlib.sha256(apk.read_bytes()).hexdigest(),
        'bytes': apk.stat().st_size,
    }

    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            install = command('install', '-r', str(apk), timeout=180)
            report['install'] = install
            assert 'Success' in install
            command('shell', 'pm', 'clear', package)
            report['freshTestData'] = True
            command('shell', 'am', 'force-stop', package)

            entry = 'https://en.wikipedia.org/wiki/' + quote(args.article.replace(' ', '_'), safe='')
            launch = command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
            (out / 'launch.txt').write_text(launch, encoding='utf8')
            if 'Error:' in launch:
                raise RuntimeError(launch)
            report['entry'] = {'kind': 'public-article-deep-link', 'url': entry, 'readOnly': True, 'article': args.article}
            time.sleep(3)

            tree = dump('01-launch')
            if any(n.get('resource-id') == package + ':id/fragment_onboarding_skip_button' for n in tree.iter('node')):
                tap(package + ':id/fragment_onboarding_skip_button', '02-skip-onboarding')
                time.sleep(2)
                # Re-open article after onboarding.
                command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
                time.sleep(2)
            for _ in range(6):
                tree = dump('reader-wait')
                if matches(tree, package + ':id/page_theme') or matches(tree, 'Theme', 'content-desc'):
                    break
                dismiss_overlays(tree)
                time.sleep(1)
            else:
                raise AssertionError('Article theme control not available')

            open_theme_chooser('apply')
            sheet = dump('theme-before-apply')
            before_pct, before_label = text_size_percent(sheet)
            report['textSizeBefore'] = {'percent': before_pct, 'label': before_label}

            # Disable match-system so theme buttons stay enabled.
            match_switch = matches(sheet, package + ':id/theme_chooser_match_system_theme_switch')
            if match_switch and match_switch[0].get('checked') == 'true':
                tap_node(match_switch[0], 'disable-match-system')
                sheet = dump('theme-after-match-off')

            tap(package + ':id/button_theme_black', 'theme-black')
            tap(package + ':id/button_font_family_serif', 'font-serif')
            for i in range(2):
                tap(package + ':id/buttonIncreaseTextSize', 'text-size-increase-' + str(i))
            mid = dump('theme-after-size')
            after_pct, after_label = text_size_percent(mid)
            assert after_pct > before_pct, (before_pct, after_pct)
            report['textSizeAfter'] = {'percent': after_pct, 'label': after_label}

            focus = matches(mid, package + ':id/theme_chooser_reading_focus_mode_switch')
            assert focus, 'reading focus switch missing'
            if focus[0].get('checked') != 'true':
                tap_node(focus[0], 'focus-on')
            capture('theme-sheet-applied')
            # Dismiss sheet via Back.
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)
            dump('reader-after-apply')

            prefs = read_prefs()
            report['prefsApplied'] = {
                'colorTheme': prefs.get('colorTheme'),
                'fontFamily': prefs.get('fontFamily'),
                'textSizeMultiplier': prefs.get('textSizeMultiplier'),
                'readingFocusMode': prefs.get('readingFocusMode'),
            }
            assert prefs.get('colorTheme') == 2, prefs  # Theme.BLACK marshallingId
            assert prefs.get('fontFamily') == 'serif', prefs
            assert int(prefs.get('textSizeMultiplier', 0)) > 0, prefs
            assert prefs.get('readingFocusMode') is True, prefs

            # Cold restart article; prefs prove persistence even if focus mode hides chrome.
            command('shell', 'am', 'force-stop', package)
            command('shell', 'am', 'start', '-W', '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package)
            time.sleep(3)
            for _ in range(6):
                tree = dump('cold-reader')
                dismiss_overlays(tree)
                if matches(tree, package + ':id/page_web_view') or matches(tree, package + ':id/page_theme') or matches(tree, 'Theme', 'content-desc'):
                    break
                time.sleep(1)
            cold_prefs = read_prefs()
            (out / 'prefs-cold.json').write_text(json.dumps(cold_prefs, indent=2), encoding='utf8')
            assert cold_prefs.get('colorTheme') == 2
            assert cold_prefs.get('fontFamily') == 'serif'
            assert int(cold_prefs.get('textSizeMultiplier', 0)) == int(prefs.get('textSizeMultiplier', -1))
            assert cold_prefs.get('readingFocusMode') is True
            report['prefsCold'] = {
                'colorTheme': cold_prefs.get('colorTheme'),
                'fontFamily': cold_prefs.get('fontFamily'),
                'textSizeMultiplier': cold_prefs.get('textSizeMultiplier'),
                'readingFocusMode': cold_prefs.get('readingFocusMode'),
            }

            def reveal_page_theme(tag):
                # Reading focus hides the article action bar; nudge scroll/tap to restore chrome.
                for attempt in range(10):
                    tree = dump('reveal-theme-' + tag + '-' + str(attempt))
                    if matches(tree, package + ':id/page_theme') or matches(tree, 'Theme', 'content-desc'):
                        return
                    dismiss_overlays(tree)
                    # Swipe down near top / tap center to show chrome.
                    command('shell', 'input', 'swipe', '540', '900', '540', '1600', '400')
                    time.sleep(0.6)
                    command('shell', 'input', 'tap', '540', '200')
                    time.sleep(0.6)
                raise AssertionError('page_theme still hidden under reading focus')

            reveal_page_theme('cold')
            open_theme_chooser('cold')
            cold_sheet = dump('theme-cold')
            cold_pct, cold_label = text_size_percent(cold_sheet)
            assert cold_pct == after_pct, (cold_pct, after_pct)
            report['textSizeCold'] = {'percent': cold_pct, 'label': cold_label}
            capture('theme-sheet-cold')

            # Restore light / sans / decrease size / focus off.
            tap(package + ':id/button_theme_light', 'theme-light-restore')
            tap(package + ':id/button_font_family_sans_serif', 'font-sans-restore')
            for i in range(2):
                tap(package + ':id/buttonDecreaseTextSize', 'text-size-decrease-' + str(i))
            restore_sheet = dump('theme-restore')
            restore_pct, restore_label = text_size_percent(restore_sheet)
            assert restore_pct == before_pct, (restore_pct, before_pct)
            focus2 = matches(restore_sheet, package + ':id/theme_chooser_reading_focus_mode_switch')
            if focus2 and focus2[0].get('checked') == 'true':
                tap_node(focus2[0], 'focus-off')
            command('shell', 'input', 'keyevent', '4')
            time.sleep(1)
            restored = read_prefs()
            (out / 'prefs-restored.json').write_text(json.dumps(restored, indent=2), encoding='utf8')
            assert restored.get('colorTheme') == 0, restored  # LIGHT
            assert restored.get('fontFamily') in ('sans-serif', ''), restored
            assert int(restored.get('textSizeMultiplier', 0)) == 0, restored
            assert restored.get('readingFocusMode') is not True, restored
            report['prefsRestored'] = {
                'colorTheme': restored.get('colorTheme'),
                'fontFamily': restored.get('fontFamily'),
                'textSizeMultiplier': restored.get('textSizeMultiplier'),
                'readingFocusMode': restored.get('readingFocusMode'),
            }
            report['textSizeRestored'] = {'percent': restore_pct, 'label': restore_label}

            report.update(
                passed=True,
                themeFontTextSizeFocusPersisted=True,
                systemConfigurationChangeVerified=False,
                fullAccessibilityMatrix=False,
                readingListsSyncClaimed=False,
                wikibaseClaimed=False,
            )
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
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({k: report[k] for k in report if k != 'steps'}, ensure_ascii=False))


if __name__ == '__main__':
    main()
