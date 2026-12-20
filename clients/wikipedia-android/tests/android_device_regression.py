"""Exercise the unmodified, full upstream Android app using visible UI controls."""
from __future__ import annotations
import argparse
import hashlib
import json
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

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--probe', action='store_true')
    parser.add_argument('--resume', action='store_true')
    parser.add_argument('--article', default='Earth')
    parser.add_argument('--fresh-test-data', action='store_true', help='Clear only this task-installed app test data before regression')
    args = parser.parse_args()
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    package = 'org.wikipedia'
    report = {'schemaVersion': 1, 'kind': 'full-upstream-client-real-ui-regression', 'platform': 'android', 'serial': args.serial,
              'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07', 'variant': 'prodDebug', 'agentResult': False, 'steps': [], 'passed': False}
    def command(*values, timeout=45):
        result = subprocess.run([adb, '-s', args.serial, *values], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)
        if result.returncode: raise RuntimeError(result.stdout + result.stderr)
        return result.stdout
    def dump(name):
        command('shell', 'uiautomator', 'dump', '/sdcard/wikipedia-baseline-ui.xml')
        payload = command('shell', 'cat', '/sdcard/wikipedia-baseline-ui.xml')
        (out / (name + '.xml')).write_text(payload, encoding='utf-8')
        return ET.fromstring(payload)
    def summary(tree):
        return [{k: n.attrib.get(k) for k in ('text', 'resource-id', 'content-desc', 'bounds')} for n in tree.iter('node') if n.attrib.get('text') or n.attrib.get('content-desc')]
    def dismiss_tip(tree):
        tips = [n for n in tree.iter('node') if n.attrib.get('resource-id') == package + ':id/buttonView' and n.attrib.get('text') == 'Got it']
        if len(tips) != 1: return False
        bounds = list(map(int, re.findall(r'\d+', tips[0].attrib['bounds'])))
        command('shell', 'input', 'tap', str((bounds[0] + bounds[2]) // 2), str((bounds[1] + bounds[3]) // 2))
        report['steps'].append({'name': 'dismiss-upstream-first-use-tip', 'resourceId': package + ':id/buttonView', 'bounds': tips[0].attrib['bounds'], 'realUi': True})
        return True
    def tap(selector, name, field='resource-id', resource_id=None):
        deadline = time.monotonic() + 25
        matches = []
        while not matches and time.monotonic() < deadline:
            tree = dump(name + '-before')
            matches = [n for n in tree.iter('node') if n.attrib.get(field) == selector and (resource_id is None or n.attrib.get('resource-id') == resource_id) and n.attrib.get('enabled') == 'true']
            if not matches: dismiss_tip(tree)
            if not matches and selector.startswith(package + ':id/nav_tab_'):
                introductions = [n for n in tree.iter('node') if n.attrib.get('resource-id') == package + ':id/closeButton']
                if introductions and any(n.attrib.get('text') == 'Wikipedia games' for n in tree.iter('node')):
                    bounds = list(map(int, re.findall(r'\d+', introductions[0].attrib['bounds'])))
                    command('shell', 'input', 'tap', str((bounds[0] + bounds[2]) // 2), str((bounds[1] + bounds[3]) // 2))
                    report['steps'].append({'name': 'dismiss-delayed-games-introduction', 'realUi': True, 'bounds': introductions[0].attrib['bounds']})
            if not matches: time.sleep(1)
        if len(matches) != 1: raise AssertionError(f'Expected one {field}={selector}; found {len(matches)}')
        node = matches[0]; bounds = list(map(int, re.findall(r'\d+', node.attrib['bounds']))); x, y = (bounds[0] + bounds[2]) // 2, (bounds[1] + bounds[3]) // 2
        command('shell', 'input', 'tap', str(x), str(y)); report['steps'].append({'name': name, 'selector': selector, 'field': field, 'bounds': node.attrib['bounds'], 'realUi': True}); time.sleep(.8)
    def wait_for(selector, name, field='resource-id', timeout=60):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            if any(n.attrib.get(field) == selector for n in tree.iter('node')): return tree
            dismiss_tip(tree)
            time.sleep(1)
        raise AssertionError('Timed out waiting for ' + selector)
    lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            apks = list((ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug').glob('*.apk'))
            if len(apks) != 1: raise RuntimeError('Expected one full upstream prodDebug APK')
            apk = apks[0]; report['artifact'] = {'sha256': hashlib.sha256(apk.read_bytes()).hexdigest(), 'bytes': apk.stat().st_size}
            if not args.resume:
                report['install'] = command('install', '-r', str(apk), timeout=120)
                if 'Success' not in report['install']: raise RuntimeError(report['install'])
            if args.fresh_test_data:
                report['freshTestData'] = command('shell', 'pm', 'clear', package)
                if 'Success' not in report['freshTestData']: raise RuntimeError('Could not clear task test data')
            command('shell', 'am', 'force-stop', package)
            report['launch'] = command('shell', 'am', 'start', '-W', '-n', package + '/.main.MainActivity')
            time.sleep(3)
            tree = dump('01-launch')
            if any(n.attrib.get('resource-id') == package + ':id/fragment_onboarding_skip_button' for n in tree.iter('node')):
                tap(package + ':id/fragment_onboarding_skip_button', '02-skip-onboarding'); time.sleep(2); tree = dump('03-home')
            if any(n.attrib.get('resource-id') == package + ':id/closeButton' for n in tree.iter('node')):
                tap(package + ':id/closeButton', '03-close-introduction'); tree = dump('03-home-ready')
            if args.probe:
                print(json.dumps(summary(tree), ensure_ascii=False)); return
            if not any(n.get('resource-id')==package+':id/nav_tab_reading_lists' for n in tree.iter('node')):
                command('shell','input','keyevent','4');wait_for(package+':id/nav_tab_reading_lists','03-reader-return')
            tap(package + ':id/nav_tab_reading_lists', '04-saved')
            tap(package + ':id/menu_overflow_button', '05-list-menu')
            tap(package + ':id/reading_lists_overflow_create_new_list', '06-new-list')
            name = 'Science' + str(int(time.time()))
            # Upstream onShow focuses and selects this field. Do not tap stale
            # pre-IME coordinates while Android is resizing the dialog.
            wait_for(package + ':id/text_input', '07-list-name-focused')
            command('shell', 'input', 'keycombination', '113', '29')
            command('shell', 'input', 'text', name)
            wait_for(name, '08-entered-list-name', 'text')
            report['steps'].append({'name': '08-type-list-name', 'input': name, 'realUi': True})
            tap('android:id/button1', '09-create-list')
            wait_for(name, '10-list-created', 'text')
            command('shell', 'am', 'force-stop', package)
            command('shell', 'am', 'start', '-W', '-n', package + '/.main.MainActivity'); time.sleep(2)
            tap(package + ':id/nav_tab_reading_lists', '11-saved-after-restart')
            wait_for(name, '12-list-persistence', 'text')
            tap(package + ':id/nav_tab_search', '13-search')
            tap('Search Wikipedia', '13-open-search', 'text')
            wait_for(package + ':id/search_src_text', '14-query-input')
            command('shell', 'input', 'text', args.article.replace(' ', '%s'))
            report['steps'].append({'name': '15-type-query', 'input': args.article, 'realUi': True})
            wait_for(args.article, '16-search-results', 'text')
            # Select the actual result row, not the query input with the same text.
            deadline = time.monotonic() + 60
            matches = []
            while not matches and time.monotonic() < deadline:
                tree = dump('17-result-before')
                matches = [n for n in tree.iter('node') if n.attrib.get('text') == args.article and n.attrib.get('resource-id') != package + ':id/search_src_text']
                if not matches: time.sleep(1)
            if len(matches) != 1: raise AssertionError('Expected one search result row for ' + args.article)
            bounds = list(map(int, re.findall(r'\d+', matches[0].attrib['bounds'])))
            command('shell', 'input', 'tap', str((bounds[0] + bounds[2]) // 2), str((bounds[1] + bounds[3]) // 2))
            report['steps'].append({'name': '17-open-article', 'text': args.article, 'bounds': matches[0].attrib['bounds'], 'realUi': True})
            wait_for(package + ':id/page_save', '18-article')
            time.sleep(4); dump('19-rendered-article')
            command('shell', 'screencap', '-p', '/sdcard/wikipedia-baseline-reader.png')
            command('pull', '/sdcard/wikipedia-baseline-reader.png', str(out / 'reader.png'))
            tap(package + ':id/page_save', '20-save-article'); time.sleep(2); dump('21-article-saved')
            command('shell', 'am', 'force-stop', package)
            command('shell', 'am', 'start', '-W', '-n', package + '/.main.MainActivity'); time.sleep(2)
            tap(package + ':id/nav_tab_reading_lists', '22-saved-after-restart')
            tap('Saved', '23-default-list', 'text', package + ':id/item_title')
            wait_for(args.article, '24-saved-article-persistence', 'text')
            report['passed'] = True
            report['scenarios'] = ['custom-list-create', 'list-process-restart-persistence', 'live-search', 'article-open', 'save-and-process-restart-persistence']
        except Exception as error:
            report['error'] = str(error)
            try: dump('failure')
            except Exception: pass
            raise
        finally:
            (out / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
            command('shell', 'am', 'force-stop', package)
    print(json.dumps(report, ensure_ascii=False))

if __name__ == '__main__': main()
