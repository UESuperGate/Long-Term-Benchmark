"""Read-only regression of the untouched Android client's real offline pipeline.

Run android_device_regression.py first to save Earth through the native UI.
The database is observed, never modified. Device network settings are restored.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import re
import sqlite3
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--article', default='Earth')
    parser.add_argument('--body-text', default='planet')
    parser.add_argument('--find', default='ocean')
    parser.add_argument('--capture-formula', action='store_true')
    args = parser.parse_args()
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
    adb = str(android_sdk() / 'platform-tools/adb.exe'); package = 'org.wikipedia'
    report = {'platform': 'android', 'passed': False, 'agentResult': False, 'steps': []}
    def command(*values, binary=False):
        r = subprocess.run([adb, '-s', args.serial, *values], capture_output=True, timeout=60)
        if r.returncode: raise RuntimeError(r.stderr.decode('utf8', 'replace'))
        return r.stdout if binary else r.stdout.decode('utf8', 'replace').strip()
    def dump(name):
        command('shell', 'uiautomator', 'dump', '/sdcard/wikipedia-offline-ui.xml')
        text = command('shell', 'cat', '/sdcard/wikipedia-offline-ui.xml')
        (out / (name + '.xml')).write_text(text, encoding='utf8'); return ET.fromstring(text)
    def tap(value, name, field='resource-id', resource_id=None):
        deadline = time.monotonic() + 40; nodes = []
        while time.monotonic() < deadline:
            tree = dump(name + '-before')
            nodes = [n for n in tree.iter('node') if n.get(field) == value and (not resource_id or n.get('resource-id') == resource_id)]
            if nodes: break
            time.sleep(1)
        assert len(nodes) == 1, f'{value}: found {len(nodes)} controls'
        box = list(map(int, re.findall(r'\d+', nodes[0].get('bounds'))))
        command('shell', 'input', 'tap', str((box[0]+box[2])//2), str((box[1]+box[3])//2))
        report['steps'].append({'name': name, 'selector': value, 'bounds': box, 'realUi': True}); time.sleep(1)
    def database():
        with tempfile.TemporaryDirectory(prefix='wikipedia-offline-') as tmp:
            for name in ['wikipedia.db', 'wikipedia.db-wal']:
                data = command('exec-out', 'run-as', package, 'cat', 'databases/' + name, binary=True)
                (Path(tmp) / name).write_bytes(data)
            connection = sqlite3.connect(str(Path(tmp) / 'wikipedia.db'))
            connection.row_factory = sqlite3.Row
            try:
                pages = [dict(row) for row in connection.execute('SELECT id,apiTitle,status,offline,sizeBytes FROM ReadingListPage')]
                objects = [dict(row) for row in connection.execute('SELECT url,lang,path,usedByStr FROM OfflineObject')]
                return {'pages': pages, 'objects': objects}
            finally: connection.close()
    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        initial = {key: command('shell', 'settings', 'get', 'global', key) for key in ['airplane_mode_on', 'wifi_on', 'mobile_data']}
        changed = False
        try:
            apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
            report['artifact'] = {'sha256': hashlib.sha256(apk.read_bytes()).hexdigest(), 'bytes': apk.stat().st_size}
            command('shell', 'am', 'start', '-W', '-n', package + '/.main.MainActivity')
            deadline = time.monotonic() + 600
            while time.monotonic() < deadline:
                data = database(); page = next((p for p in data['pages'] if p['apiTitle'].replace('_', ' ') == args.article), None)
                if page and page['status'] == 1 and page['sizeBytes'] > 0: break
                time.sleep(5)
            else: raise AssertionError('Android native saved-page download did not complete')
            records = [r for r in data['objects'] if '|' + str(page['id']) + '|' in r['usedByStr']]
            assert len(records) > 3
            for r in records:
                assert re.fullmatch(r'/data/(?:user/0|data)/org\.wikipedia/files/offline_files/[A-Za-z0-9._-]+', r['path']), r['path']
                r['sha256'] = command('shell', 'run-as', package, 'sha256sum', r['path'] + '.1').split()[0]
                r['bytes'] = int(command('shell', 'run-as', package, 'stat', '-c', '%s', r['path'] + '.1'))
            (out / 'resource-inventory.json').write_text(json.dumps({'page': page, 'objects': records}, indent=2), encoding='utf8')
            report['nativeResources'] = {'count': len(records), 'bytes': sum(r['bytes'] for r in records)}
            report['initialNetworkSettings'] = initial; changed = True
            command('shell', 'cmd', 'connectivity', 'airplane-mode', 'enable')
            command('shell', 'svc', 'wifi', 'disable'); command('shell', 'svc', 'data', 'disable')
            report['offlineNetworkSettings'] = {key: command('shell', 'settings', 'get', 'global', key) for key in initial}
            assert report['offlineNetworkSettings']['airplane_mode_on'] == '1'
            assert report['offlineNetworkSettings']['wifi_on'] == '0'
            command('shell', 'am', 'force-stop', package)
            command('shell', 'am', 'start', '-W', '-n', package + '/.main.MainActivity'); time.sleep(2)
            tap(package + ':id/nav_tab_reading_lists', 'offline-saved')
            tap('Saved', 'offline-default', 'text', package + ':id/item_title')
            tap(args.article, 'offline-open', 'text')
            deadline = time.monotonic() + 90
            while time.monotonic() < deadline:
                tree = dump('offline-body')
                body = ' '.join(n.get('text', '') + ' ' + n.get('content-desc', '') for n in tree.iter('node'))
                if args.article in body and args.body_text.lower() in body.lower(): break
                time.sleep(2)
            else: raise AssertionError('Cached article text missing')
            command('shell', 'screencap', '-p', '/sdcard/wikipedia-offline.png'); command('pull', '/sdcard/wikipedia-offline.png', str(out / 'reader-offline.png'))
            tap(package + ':id/page_find_in_article', 'offline-find')
            time.sleep(1);tap(package+':id/search_src_text','offline-find-focus')
            command('shell', 'input', 'text', args.find.replace(' ', '%s')); time.sleep(2)
            deadline=time.monotonic()+30;matches=[]
            while time.monotonic()<deadline:
                tree = dump('offline-find-matches')
                matches = [n.get('text', '') for n in tree.iter('node') if n.get('resource-id') == package + ':id/find_in_page_match']
                if matches and any(re.search(r'[1-9]',v) for v in matches):break
                time.sleep(1)
            assert matches and any(re.search(r'[1-9]', v) for v in matches), 'Offline find produced no matches'
            report['findMatches'] = matches
            if args.capture_formula:
                command('shell','input','keyevent','4');time.sleep(1)
                for index in range(3):
                    dump('formula-page-'+str(index));command('shell','screencap','-p','/sdcard/wikipedia-formula.png');command('pull','/sdcard/wikipedia-formula.png',str(out/('formula-page-'+str(index)+'.png')))
                    command('shell','input','swipe','500','1750','500','1000','600');time.sleep(1)
                report['formulaVisualAcceptance']='pending manual screenshot inspection'
            report['passed'] = True; report['scenarios'] = ['native-resource-download', 'native-cache-inventory', 'network-disabled-process-restart-reader']
        except Exception as e:
            report['error'] = str(e)
            try: dump('failure')
            except Exception: pass
            raise
        finally:
            if changed:
                command('shell', 'cmd', 'connectivity', 'airplane-mode', 'enable' if initial['airplane_mode_on'] == '1' else 'disable')
                command('shell', 'svc', 'wifi', 'enable' if initial['wifi_on'] == '1' else 'disable')
                command('shell', 'svc', 'data', 'enable' if initial['mobile_data'] == '1' else 'disable')
                time.sleep(3)
                command('shell', 'settings', 'put', 'global', 'mobile_data', initial['mobile_data'])
                report['restoredNetworkSettings'] = {key: command('shell', 'settings', 'get', 'global', key) for key in initial}
            command('shell', 'am', 'force-stop', package)
            (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps(report))

if __name__ == '__main__': main()
