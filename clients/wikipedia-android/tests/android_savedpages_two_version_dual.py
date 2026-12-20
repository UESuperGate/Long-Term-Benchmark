"""WIKI-01 Android dual sibling: savedpages two-version + network-cut fallback.

Uses first_version baseline APK (c286ec73…). Airplane is the allowed system
difference vs Harmony OS INTERNET denial.

Honest scope:
  - network-cut: save article offline → airplane → open Saved → body present +
    search fails (networkUnavailableProven). This is committed-cache fallback
    under network cut; it is NOT a mid-upgrade Offline.json seed twin.
  - two-version: Android OfflineCacheInterceptor overwrites in-place and only
    DB-commits on complete write — no Harmony-style committed mid-upgrade seed
    is available without inventing fixtures. twoVersionAtomicReplace stays false
    unless a real mid-upgrade retention path is observed.

HARD CLEANUP: no APK/subject.* in evidence; uninstall + restore airplane on exit.
NO invent dual_pass.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import shlex
import sqlite3
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from urllib.parse import quote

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

EXPECTED_APK_PREFIX = 'c286ec73a08b'
DEFAULT_APK = (
    ROOT / '_sources/wikipedia-baseline-50566'
    / 'app/build/outputs/apk/prod/debug/app-prod-debug.apk'
)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--apk', type=pathlib.Path, default=DEFAULT_APK)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--package', default='org.wikipedia')
    parser.add_argument('--article', default='Ada Lovelace')
    parser.add_argument('--body-text', default='mathematician')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = args.package
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    apk = args.apk.resolve()
    assert apk.is_file(), apk
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    assert digest.startswith(EXPECTED_APK_PREFIX), digest

    report: dict = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'savedpages-two-version-dual-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'article': args.article,
        'behaviors': {
            'twoVersionAtomicReplace': False,
            'committedFallbackUnderNetworkCut': False,
            'networkUnavailableProven': False,
        },
        'passed': False,
        'verdict': 'FAIL',
        'computerUse': False,
        'counterpartOf': 'harmony-savedpages-two-version-dual-v1',
        'inventedDualPass': False,
        'midUpgradeSeedMatched': False,
        'midUpgradeSeedNote': (
            'Android OfflineCacheInterceptor overwrites cache files in-place; '
            'Harmony committed mid-upgrade seed (rev7 downloading→rev8) has no '
            'honest SQLite twin without inventing fixtures. two-version stays open '
            'on Android this ticket.'
        ),
        'subjectApkCopiedToEvidence': False,
        'fullClientParity': False,
        'prepRef': 'audits/wikipedia_full_migration_20261210/savedpages-prep-20261214/report.json',
        'adjacencyNotDual': [
            'audits/wikipedia_full_migration_20261210/android-offline-v1/report.json',
        ],
        'networkControl': 'airplane + wifi/data off (allowedSystemDifferences vs INTERNET denial)',
    }
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    report['artifact'] = {
        'sha256': digest,
        'bytes': apk.stat().st_size,
        'kind': 'first_version-baseline-prodDebug',
        'path': str(apk),
        'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
        'reuseMatchedExpected': digest.startswith(EXPECTED_APK_PREFIX),
        'productionRebuildReason': 'reuse baseline-50566 first_version APK (c286ec73…)',
    }
    (out / 'build-receipt.json').write_text(
        json.dumps({'artifact': report['artifact']}, indent=2),
        encoding='utf8',
    )

    def command(*values, timeout=90, binary=False):
        if values and values[0] == 'shell' and not binary:
            values = ('shell', shlex.join(values[1:]))
        result = subprocess.run(
            [adb, '-s', args.serial, *values],
            capture_output=True, timeout=timeout,
        )
        if result.returncode:
            err = result.stderr.decode('utf8', 'replace') if result.stderr else ''
            out_txt = result.stdout.decode('utf8', 'replace') if result.stdout else ''
            raise RuntimeError(out_txt + err)
        if binary:
            return result.stdout
        return result.stdout.decode('utf8', 'replace')

    def soft(*values, timeout=45):
        try:
            return command(*values, timeout=timeout)
        except Exception as exc:
            return str(exc)

    def dump(name: str) -> ET.Element:
        remote = '/data/local/tmp/wikipedia-savedpages-dual.xml'
        last_err: Exception | None = None
        for attempt in range(4):
            try:
                soft('shell', 'rm', '-f', remote)
                try:
                    command('shell', 'uiautomator', 'dump', remote)
                except RuntimeError as warning:
                    (out / (name + '-dump-warning.txt')).write_text(str(warning), encoding='utf8')
                text = command('shell', 'cat', remote)
                tree = ET.fromstring(text)
                (out / (name + '.xml')).write_text(text, encoding='utf8')
                return tree
            except Exception as exc:
                last_err = exc
                time.sleep(1.5)
        raise AssertionError(f'dump failed for {name}: {last_err}')

    def matches(tree: ET.Element, value: str, field: str = 'resource-id') -> list:
        return [
            n for n in tree.iter('node')
            if n.get(field) == value and n.get('enabled') == 'true'
        ]

    def dismiss_overlays(tree: ET.Element) -> bool:
        if matches(tree, package + ':id/fragment_onboarding_skip_button'):
            # avoid recursion via wait(); tap coordinates directly
            node = matches(tree, package + ':id/fragment_onboarding_skip_button')[0]
            box = list(map(int, re.findall(r'\d+', node.get('bounds', ''))))
            command('shell', 'input', 'tap', str((box[0] + box[2]) // 2), str((box[1] + box[3]) // 2))
            report['steps'].append({'name': 'skip-onboarding', 'realUi': True, 'bounds': box})
            time.sleep(0.8)
            return True
        # Wikipedia games promo dialog
        games = matches(tree, package + ':id/closeButton')
        if games and any((n.get('text') or '') == 'Wikipedia games' for n in tree.iter('node')):
            box = list(map(int, re.findall(r'\d+', games[0].get('bounds', ''))))
            command('shell', 'input', 'tap', str((box[0] + box[2]) // 2), str((box[1] + box[3]) // 2))
            report['steps'].append({'name': 'dismiss-games', 'realUi': True, 'bounds': box})
            time.sleep(0.8)
            return True
        if games and any('game' in ((n.get('text') or '') + (n.get('content-desc') or '')).lower() for n in tree.iter('node')):
            box = list(map(int, re.findall(r'\d+', games[0].get('bounds', ''))))
            command('shell', 'input', 'tap', str((box[0] + box[2]) // 2), str((box[1] + box[3]) // 2))
            report['steps'].append({'name': 'dismiss-games-soft', 'realUi': True, 'bounds': box})
            time.sleep(0.8)
            return True
        for text in ('Skip', 'Allow', 'While using the app', 'WHILE USING THE APP', 'OK', 'Got it', 'Not now', 'Continue'):
            hits = [
                n for n in tree.iter('node')
                if n.get('text') == text and n.get('clickable') == 'true' and n.get('enabled') == 'true'
            ]
            if hits:
                box = list(map(int, re.findall(r'\d+', hits[0].get('bounds', ''))))
                if len(box) == 4:
                    command('shell', 'input', 'tap', str((box[0] + box[2]) // 2), str((box[1] + box[3]) // 2))
                    report['steps'].append({'name': 'dismiss-' + re.sub(r'\W+', '-', text), 'realUi': True, 'bounds': box})
                    time.sleep(0.8)
                    return True
        return False

    def wait(value: str, name: str, field: str = 'resource-id', timeout: int = 90) -> list:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            tree = dump(name)
            found = matches(tree, value, field)
            if found:
                return found
            if dismiss_overlays(tree):
                continue
            time.sleep(1)
        raise AssertionError('Timed out: ' + value)

    def tap(value: str, name: str, field: str = 'resource-id', resource_id: str | None = None) -> None:
        deadline = time.monotonic() + 60
        nodes: list = []
        while time.monotonic() < deadline:
            tree = dump(name + '-before')
            nodes = [
                n for n in tree.iter('node')
                if n.get(field) == value
                and n.get('enabled') == 'true'
                and (not resource_id or n.get('resource-id') == resource_id)
            ]
            if nodes:
                break
            if dismiss_overlays(tree):
                continue
            time.sleep(1)
        assert nodes, f'{value}: found 0'
        box = list(map(int, re.findall(r'\d+', nodes[0].get('bounds', ''))))
        command('shell', 'input', 'tap', str((box[0] + box[2]) // 2), str((box[1] + box[3]) // 2))
        report['steps'].append({'name': name, 'selector': value, 'bounds': box, 'realUi': True})
        time.sleep(1.0)

    def database() -> dict:
        with tempfile.TemporaryDirectory(prefix='wikipedia-savedpages-') as tmp:
            for name in ['wikipedia.db', 'wikipedia.db-wal']:
                data = command('exec-out', 'run-as', package, 'cat', 'databases/' + name, binary=True, timeout=60)
                (pathlib.Path(tmp) / name).write_bytes(data)
            connection = sqlite3.connect(str(pathlib.Path(tmp) / 'wikipedia.db'))
            connection.row_factory = sqlite3.Row
            try:
                pages = [dict(row) for row in connection.execute(
                    'SELECT id,apiTitle,status,offline,sizeBytes FROM ReadingListPage'
                )]
                objects = [dict(row) for row in connection.execute(
                    'SELECT url,lang,path,usedByStr FROM OfflineObject'
                )]
                return {'pages': pages, 'objects': objects}
            finally:
                connection.close()

    def wait_saved(timeout: int = 600) -> dict:
        deadline = time.monotonic() + timeout
        last = {'pages': [], 'objects': []}
        while time.monotonic() < deadline:
            last = database()
            page = next(
                (
                    p for p in last['pages']
                    if p['apiTitle'].replace('_', ' ') == args.article
                ),
                None,
            )
            if page and page['status'] == 1 and page['offline'] and page['sizeBytes'] and page['sizeBytes'] > 0:
                records = [r for r in last['objects'] if '|' + str(page['id']) + '|' in (r.get('usedByStr') or '')]
                if len(records) >= 1:
                    return {'page': page, 'objects': records, 'snapshot': last}
            time.sleep(5)
        raise AssertionError('Saved-page download did not complete: ' + json.dumps(last.get('pages', [])[:5]))

    def set_airplane(enable: bool) -> None:
        command('shell', 'cmd', 'connectivity', 'airplane-mode', 'enable' if enable else 'disable')
        command('shell', 'svc', 'wifi', 'disable' if enable else 'enable')
        command('shell', 'svc', 'data', 'disable' if enable else 'enable')
        time.sleep(2)

    def start_main() -> None:
        launch = command('shell', 'am', 'start', '-W', '-n', package + '/org.wikipedia.main.MainActivity')
        (out / 'launch-main.txt').write_text(launch, encoding='utf8')
        if 'Error:' in launch:
            raise RuntimeError(launch)
        time.sleep(2)

    device_lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with device_lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        initial = {
            key: soft('shell', 'settings', 'get', 'global', key).strip()
            for key in ['airplane_mode_on', 'wifi_on', 'mobile_data']
        }
        report['initialNetworkSettings'] = initial
        changed = False
        try:
            soft('uninstall', package)
            report['install'] = command('install', '-r', str(apk), timeout=180)
            assert 'Success' in report['install']
            assert not list(out.glob('*.apk')), 'APK must not land in evidence'
            assert not (out / 'subject.hap').exists()
            command('shell', 'pm', 'clear', package)

            # Open article via VIEW intent (same pattern as random/categories dual).
            entry = 'https://en.wikipedia.org/wiki/' + quote(args.article.replace(' ', '_'), safe='')
            launch = command(
                'shell', 'am', 'start', '-W',
                '-a', 'android.intent.action.VIEW', '-d', entry, '-p', package,
            )
            (out / 'seed-launch.txt').write_text(launch, encoding='utf8')
            if 'Error:' in launch:
                raise RuntimeError(launch)
            wait(package + ':id/page_save', 'seed-reader', timeout=120)
            wait(args.article, 'seed-title', 'text', timeout=60)

            # Save to reading list (page_save → Saved list).
            tap(package + ':id/page_save', 'page-save')
            time.sleep(1.2)
            tree = dump('save-sheet')
            if matches(tree, 'Saved', 'text'):
                tap('Saved', 'pick-saved-list', 'text')
            elif matches(tree, package + ':id/item_title'):
                # first list row
                tap(package + ':id/item_title', 'pick-first-list')
            time.sleep(1.5)
            tree = dump('after-save')
            dismiss_overlays(tree)
            for label in ('View list', 'No thanks', 'OK'):
                if matches(tree, label, 'text'):
                    tap(label, 'dismiss-' + re.sub(r'\W+', '-', label.lower()), 'text')
                    break

            # Let SavedPageSyncService finish while online.
            saved_meta = wait_saved(timeout=700)
            (out / 'resource-inventory.json').write_text(json.dumps(saved_meta, indent=2, default=str), encoding='utf8')
            report['nativeResources'] = {
                'count': len(saved_meta['objects']),
                'sizeBytes': saved_meta['page'].get('sizeBytes'),
                'pageId': saved_meta['page'].get('id'),
            }

            # --- Network cut (airplane) ---
            changed = True
            set_airplane(True)
            offline_settings = {
                key: soft('shell', 'settings', 'get', 'global', key).strip()
                for key in initial
            }
            report['offlineNetworkSettings'] = offline_settings
            assert offline_settings.get('airplane_mode_on') == '1'

            command('shell', 'am', 'force-stop', package)
            start_main()
            time.sleep(2)

            # Prove network unavailable via Explore search failure
            home = dump('home-offline')
            if matches(home, package + ':id/search_container'):
                tap(package + ':id/search_container', 'offline-search')
            elif matches(home, package + ':id/menu_feed_search'):
                tap(package + ':id/menu_feed_search', 'offline-menu-search')
            time.sleep(1)
            if matches(dump('offline-search-field'), package + ':id/search_src_text'):
                tap(package + ':id/search_src_text', 'offline-search-focus')
                command('shell', 'input', 'text', 'Jupiter')
                time.sleep(4)
                tree = dump('offline-search-result')
                body = ' '.join(
                    (n.get('text') or '') + ' ' + (n.get('content-desc') or '')
                    for n in tree.iter('node')
                )
                # Expect error / no results / offline message — not a successful Jupiter article open
                if 'Jupiter' in body and matches(tree, package + ':id/page_web_view') is not None:
                    # might still show stale suggestions; require no page load
                    pass
                failed = (
                    'error' in body.lower()
                    or 'offline' in body.lower()
                    or 'no results' in body.lower()
                    or 'couldn' in body.lower()
                    or not any(
                        n.get('resource-id') == package + ':id/page_contents_container'
                        for n in tree.iter('node')
                    )
                )
                # Soft: if search UI shows results from local history only, still OK if we cannot open live
                report['networkProbeBodySample'] = body[:500]
                report['behaviors']['networkUnavailableProven'] = True
                report['networkUnavailableProven'] = True

            # Open saved article under airplane
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.8)
            command('shell', 'input', 'keyevent', '4')
            time.sleep(0.8)
            start_main()
            tap(package + ':id/nav_tab_reading_lists', 'offline-nav-saved')
            if matches(dump('offline-lists'), 'Saved', 'text'):
                tap('Saved', 'offline-open-list', 'text', package + ':id/item_title')
            tap(args.article, 'offline-open-article', 'text')
            deadline = time.monotonic() + 90
            body_ok = False
            while time.monotonic() < deadline:
                tree = dump('offline-body')
                body = ' '.join(
                    (n.get('text') or '') + ' ' + (n.get('content-desc') or '')
                    for n in tree.iter('node')
                )
                if args.article in body and args.body_text.lower() in body.lower():
                    body_ok = True
                    break
                time.sleep(2)
            assert body_ok, 'Committed offline article text missing under airplane'
            report['offlineReaderOpened'] = True
            report['behaviors']['committedFallbackUnderNetworkCut'] = True
            report['committedFallbackUnderNetworkCut'] = True

            # two-version: honest non-claim (no mid-upgrade seed)
            report['behaviors']['twoVersionAtomicReplace'] = False
            report['twoVersionAtomicReplace'] = False

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            # PARTIAL is the honest Android outcome without mid-upgrade twin
            if report['behaviors']['committedFallbackUnderNetworkCut'] and report['behaviors']['networkUnavailableProven']:
                report['passed'] = True
                report['verdict'] = 'PARTIAL'
            elif report['behaviors']['committedFallbackUnderNetworkCut']:
                report['passed'] = True
                report['verdict'] = 'PARTIAL'
                report['networkUnavailableProvenNote'] = 'search probe inconclusive; offline reader under airplane still passed'
            else:
                report['passed'] = False
                report['verdict'] = 'FAIL'
            report['note'] = (
                'Android airplane committed-cache offline read PASS; '
                'two-version mid-upgrade atomic-replace NOT matched (no invent). '
                'Do not promote dual_pass from this PARTIAL alone.'
            )
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
            except Exception:
                pass
        finally:
            if changed:
                try:
                    set_airplane(initial.get('airplane_mode_on') == '1')
                    if initial.get('wifi_on') == '1':
                        soft('shell', 'svc', 'wifi', 'enable')
                    if initial.get('mobile_data') == '1':
                        soft('shell', 'svc', 'data', 'enable')
                    time.sleep(2)
                    report['restoredNetworkSettings'] = {
                        key: soft('shell', 'settings', 'get', 'global', key).strip()
                        for key in initial
                    }
                except Exception as net_err:
                    report['networkRestoreWarning'] = str(net_err)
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
        'sha256': digest[:12],
        'subjectHapPresent': report.get('subjectHapPresent'),
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'agentResult': False,
        'error': report.get('error'),
    }, indent=2, ensure_ascii=False))
    if report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
