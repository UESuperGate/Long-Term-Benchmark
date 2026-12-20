"""WIKI-01 Android dual sibling: savedpages.fault.storage-429.

Uses first_version baseline APK (c286ec73…). Probes whether SavedPageSyncService
exposes an observable HTTP 429 queue-wide cooler + resume (and optional storage
fault notice) matching Harmony Offline.ts.

Honest first_version facts (do not invent):
  - isRetryable() rethrows non-404 HTTP errors for media URLs.
  - Outer savePages marks non-offline/timeout/network HttpStatusException as
    success=true → page can be STATUS_SAVED without a queue-wide cooler.
  - ThrowableUtil.isNetworkError does not treat HTTP 429 as transient.
  → first_version does **not** expose Harmony-equivalent 429 backoff/resume.

This smoke still exercises a real save of a large article and scrapes logcat/DB
for any natural 429. PASS only if cooler+resume are honestly observed (unlikely).
Otherwise PARTIAL/FAIL with firstVersionExposesFaultPath=false — no dual_pass.

HARD CLEANUP: no APK/subject.* in evidence; uninstall on exit.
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

CODE_EXPOSURE = {
    'firstVersionExposesQueueWide429Cooler': False,
    'reason': (
        'SavedPageSyncService.savePages treats HttpStatusException (incl. 429) as '
        'non-transient → success=true / STATUS_SAVED; ThrowableUtil.isNetworkError '
        'omits HTTP 429; no Offline.ts-style nextDownloadAt cooler.'
    ),
    'sources': [
        '_sources/wikipedia-baseline-50566/app/src/main/java/org/wikipedia/savedpages/SavedPageSyncService.kt',
        '_sources/wikipedia-baseline-50566/app/src/main/java/org/wikipedia/util/ThrowableUtil.kt',
    ],
}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--apk', type=pathlib.Path, default=DEFAULT_APK)
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--serial', default='emulator-5554')
    parser.add_argument('--package', default='org.wikipedia')
    parser.add_argument('--article', default='Pi')
    parser.add_argument('--timeout-sec', type=int, default=480)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    package = args.package
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    apk = args.apk.resolve()
    assert apk.is_file(), apk
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    assert digest.startswith(EXPECTED_APK_PREFIX), digest

    source_bytes = pathlib.Path(__file__).read_bytes()
    (out / 'test-source.py').write_bytes(source_bytes)

    report: dict = {
        'schemaVersion': 1,
        'kind': 'full-upstream-client-real-ui-regression',
        'platform': 'android',
        'feature': 'savedpages-storage-429-dual-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'article': args.article,
        'steps': [],
        'progress': [],
        'logcatHits': [],
        'behaviors': {
            'rateLimitBackoffProven': False,
            'resumeAfterBackoff': False,
            'storageFaultProven': False,
        },
        'firstVersionExposure': CODE_EXPOSURE,
        'passed': False,
        'verdict': 'FAIL',
        'computerUse': False,
        'counterpartOf': 'harmony-savedpages-storage-429-dual-v1',
        'inventedDualPass': False,
        'subjectApkCopiedToEvidence': False,
        'fullClientParity': False,
        'prepRef': 'audits/wikipedia_full_migration_20261210/savedpages-residual-bookkeeping-20261214/report.json',
        'testSourceSha256': hashlib.sha256(source_bytes).hexdigest(),
        'artifact': {
            'sha256': digest,
            'bytes': apk.stat().st_size,
            'kind': 'first_version-baseline-prodDebug',
            'path': str(apk),
            'rebuildPath': str(apk.relative_to(ROOT)).replace('\\', '/'),
            'reuseMatchedExpected': digest.startswith(EXPECTED_APK_PREFIX),
            'productionRebuildReason': 'reuse baseline-50566 first_version APK (c286ec73…)',
        },
    }
    (out / 'build-receipt.json').write_text(
        json.dumps({'artifact': report['artifact'], 'firstVersionExposure': CODE_EXPOSURE}, indent=2),
        encoding='utf8',
    )
    (out / 'code-exposure.json').write_text(json.dumps(CODE_EXPOSURE, indent=2) + '\n', encoding='utf8')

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
        remote = '/data/local/tmp/wikipedia-savedpages-429.xml'
        last_err: Exception | None = None
        for _ in range(4):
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
            node = matches(tree, package + ':id/fragment_onboarding_skip_button')[0]
            box = list(map(int, re.findall(r'\d+', node.get('bounds', ''))))
            command('shell', 'input', 'tap', str((box[0] + box[2]) // 2), str((box[1] + box[3]) // 2))
            report['steps'].append({'name': 'skip-onboarding', 'realUi': True, 'bounds': box})
            time.sleep(0.8)
            return True
        games = matches(tree, package + ':id/closeButton')
        if games:
            box = list(map(int, re.findall(r'\d+', games[0].get('bounds', ''))))
            command('shell', 'input', 'tap', str((box[0] + box[2]) // 2), str((box[1] + box[3]) // 2))
            report['steps'].append({'name': 'dismiss-games', 'realUi': True, 'bounds': box})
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

    def tap(value: str, name: str, field: str = 'resource-id') -> None:
        deadline = time.monotonic() + 60
        nodes: list = []
        while time.monotonic() < deadline:
            tree = dump(name + '-before')
            nodes = [
                n for n in tree.iter('node')
                if n.get(field) == value and n.get('enabled') == 'true'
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
        with tempfile.TemporaryDirectory(prefix='wikipedia-savedpages-429-') as tmp:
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

    def scrape_logcat() -> list:
        raw = soft('logcat', '-d', '-t', '400', '*:W')
        hits = []
        for line in raw.splitlines():
            low = line.lower()
            if any(token in low for token in ('429', 'too many requests', 'retry-after', 'storage', 'savedpagesync')):
                if 'wikipedia' in low or 'okhttp' in low or 'retrofit' in low or 'savedpage' in low:
                    hits.append(line[:400])
        # Also broader HTTP 429 without package filter (Commons).
        for line in raw.splitlines():
            if '429' in line and line not in hits:
                hits.append(line[:400])
        report['logcatHits'] = hits[:40]
        (out / 'logcat-hits.json').write_text(json.dumps(hits[:40], indent=2) + '\n', encoding='utf8')
        return hits

    def watch_save(timeout: int) -> dict:
        deadline = time.monotonic() + timeout
        last_page = None
        saw_429 = False
        saw_storage = False
        while time.monotonic() < deadline:
            snap = database()
            page = next(
                (
                    p for p in snap['pages']
                    if p['apiTitle'].replace('_', ' ') == args.article
                ),
                None,
            )
            hits = scrape_logcat()
            if any('429' in h for h in hits):
                saw_429 = True
            if any('storage' in h.lower() and 'full' in h.lower() for h in hits):
                saw_storage = True
            event = {
                'at': int(time.time()),
                'remainingSec': int(deadline - time.monotonic()),
                'page': page,
                'objectCount': len(snap['objects']),
                'saw429': saw_429,
                'sawStorage': saw_storage,
            }
            if page != last_page:
                report['progress'].append(event)
                (out / 'progress-latest.json').write_text(json.dumps(event, indent=2, default=str) + '\n', encoding='utf8')
                last_page = page
            if page and page.get('status') == 1 and page.get('offline') and (page.get('sizeBytes') or 0) > 0:
                return {
                    'page': page,
                    'objects': snap['objects'],
                    'saw429': saw_429,
                    'sawStorage': saw_storage,
                    'completed': True,
                }
            time.sleep(5)
        snap = database()
        page = next(
            (
                p for p in snap['pages']
                if p['apiTitle'].replace('_', ' ') == args.article
            ),
            None,
        )
        return {
            'page': page,
            'objects': snap['objects'],
            'saw429': saw_429,
            'sawStorage': saw_storage,
            'completed': bool(page and page.get('status') == 1),
            'timedOut': True,
        }

    device_lease = lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with device_lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            soft('uninstall', package)
            report['install'] = command('install', '-r', str(apk), timeout=180)
            assert 'Success' in report['install']
            assert not list(out.glob('*.apk')), 'APK must not land in evidence'
            assert not (out / 'subject.hap').exists()
            command('shell', 'pm', 'clear', package)
            soft('logcat', '-c')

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

            tap(package + ':id/page_save', 'page-save')
            time.sleep(1.2)
            tree = dump('save-sheet')
            if matches(tree, 'Saved', 'text'):
                tap('Saved', 'pick-saved-list', 'text')
            elif matches(tree, package + ':id/item_title'):
                tap(package + ':id/item_title', 'pick-first-list')
            time.sleep(1.5)
            tree = dump('after-save')
            dismiss_overlays(tree)
            for label in ('View list', 'No thanks', 'OK'):
                if matches(tree, label, 'text'):
                    tap(label, 'dismiss-' + re.sub(r'\W+', '-', label.lower()), 'text')
                    break

            started = time.time()
            outcome = watch_save(args.timeout_sec)
            elapsed = int(time.time() - started)
            report['elapsedSec'] = elapsed
            (out / 'resource-inventory.json').write_text(
                json.dumps(outcome, indent=2, default=str) + '\n', encoding='utf8',
            )

            # Device may observe raw 429 in logcat, but first_version has no cooler twin.
            report['behaviors']['rateLimitBackoffProven'] = False
            report['behaviors']['resumeAfterBackoff'] = False
            report['behaviors']['storageFaultProven'] = bool(outcome.get('sawStorage'))
            report['deviceObservedHttp429'] = bool(outcome.get('saw429'))
            report['saveCompleted'] = bool(outcome.get('completed'))
            report['nativeResources'] = {
                'count': len(outcome.get('objects') or []),
                'sizeBytes': (outcome.get('page') or {}).get('sizeBytes'),
                'pageId': (outcome.get('page') or {}).get('id'),
                'status': (outcome.get('page') or {}).get('status'),
            }

            exposes = CODE_EXPOSURE['firstVersionExposesQueueWide429Cooler']
            report['firstVersionExposesFaultPath'] = exposes

            if exposes and report['behaviors']['rateLimitBackoffProven'] and report['behaviors']['resumeAfterBackoff']:
                report['verdict'] = 'PASS'
                report['passed'] = True
            else:
                # Honest: first_version does not expose matching fault path.
                report['verdict'] = 'PARTIAL'
                report['passed'] = False
                report['partial'] = True
                report['verdictReason'] = (
                    'first_version SavedPageSyncService does not expose Harmony-equivalent '
                    'queue-wide 429 cooler/resume (HttpStatusException → mark success). '
                    f'deviceObservedHttp429={outcome.get("saw429")}; '
                    f'saveCompleted={outcome.get("completed")}; '
                    'storageFault unproven. No dual_pass invented.'
                )

            report['claims'] = [
                f'reuse first_version APK {digest[:12]}',
                'Real UI save of large article + logcat/DB probe',
                'Documented first_version non-exposure of queue-wide 429 cooler',
            ]
            report['nonClaims'] = [
                'Not dual_pass',
                'Not invent Android cooler from WorkManager retry adjacency',
                'Not scheduler.natural-work',
                'Not fullClientParity / VER-01 / agent_result',
            ]
            report['behaviorsClosed'] = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            report['passed'] = False
            report['firstVersionExposesFaultPath'] = False
            try:
                dump('failure')
            except Exception:
                pass
        finally:
            soft('shell', 'am', 'force-stop', package)
            uninstall = soft('uninstall', package)
            report['cleanupUninstalled'] = 'Success' in uninstall
            report['subjectApkPresent'] = bool(list(out.glob('*.apk')))
            report['subjectHapPresent'] = (out / 'subject.hap').exists()
            (out / 'report.json').write_text(
                json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf8',
            )
            (out / 'README.md').write_text(
                '\n'.join([
                    '# android-savedpages-storage-429-dual-v1',
                    '',
                    'WIKI-01 Android device dual sibling — `savedpages.fault.storage-429`.',
                    '',
                    '| Field | Value |',
                    '|---|---|',
                    f'| Verdict | **{report.get("verdict", "FAIL")}** |',
                    f'| APK sha256 | `{digest}` |',
                    f'| Serial | `{args.serial}` |',
                    f'| firstVersionExposesFaultPath | `{report.get("firstVersionExposesFaultPath")}` |',
                    f'| Counterpart | `harmony-savedpages-storage-429-dual-v1` |',
                    f'| `agentResult` | `false` |',
                    f'| APK copy in evidence | **absent** (HARD CLEANUP) |',
                    '',
                    '## Honesty',
                    '',
                    '- first_version does **not** expose Offline.ts-style queue-wide 429 cooler.',
                    '- HttpStatusException (429) → mark page success; no invent dual_pass.',
                    '- two-version / network-cut stay harmony_only; natural-work left for later.',
                    '',
                ]) + '\n',
                encoding='utf8',
            )

    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'firstVersionExposesFaultPath': report.get('firstVersionExposesFaultPath'),
        'artifact': report.get('artifact'),
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'error': report.get('error'),
        'evidence': str(out),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
