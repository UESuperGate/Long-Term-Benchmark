"""Wikipedia WIKI-01 offline resource-complete sibling (Harmony).

Closes the first-flow PARTIAL gap: natural Commons/enwiki resource queue for a
real article must reach ready with integrity, or honestly document remaining
HTTP 429 throttle after real queue-wide backoff/resume (no host seeding, no fake
200s). Evidence sibling to harmony-wiki01-first-flow-v1.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}


def probe_http(url: str, timeout: int = 25, attempts: int = 3) -> dict:
    last: dict = {'url': url, 'ok': False}
    headers = {'User-Agent': 'LTB-Wiki01-OfflineComplete/1.0 (local migration audit; Long-Term-Benchmark)'}
    for attempt in range(attempts):
        try:
            request = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(request, timeout=timeout) as response:
                body = response.read(800)
                return {
                    'url': url,
                    'ok': True,
                    'status': getattr(response, 'status', 200),
                    'sample': body.decode('utf8', 'replace')[:400],
                    'attempt': attempt + 1,
                }
        except Exception as error:
            status = error.code if isinstance(error, urllib.error.HTTPError) else None
            last = {'url': url, 'ok': False, 'status': status, 'error': str(error), 'attempt': attempt + 1}
            time.sleep(1.5)
    return last


def resource_stats(job: dict | None) -> dict:
    resources = (job or {}).get('resources') or []
    committed = sum(1 for item in resources if item.get('record'))
    missing = [item.get('url') for item in resources if not item.get('record')]
    return {
        'total': len(resources),
        'committed': committed,
        'missing': len(missing),
        'missingSample': missing[:8],
        'status': (job or {}).get('status'),
        'error': (job or {}).get('error') or '',
        'attempts': (job or {}).get('attempts') or 0,
        'nextAttempt': (job or {}).get('nextAttempt') or 0,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--article', default='Earth')
    parser.add_argument('--hap', type=Path, default=None)
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    parser.add_argument('--timeout-sec', type=int, default=2700)
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=True)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    remote_files = f'/data/app/el2/100/base/{bundle}/haps/entry/files/'
    article = args.article
    article_id = f'article-en-{article}'

    source_bytes = Path(__file__).read_bytes()
    (out / 'test-source.py').write_bytes(source_bytes)

    report: dict = {
        'id': 'harmony-wiki01-offline-complete-v1',
        'schemaVersion': 1,
        'passed': False,
        'agentResult': False,
        'platform': 'harmony',
        'feature': 'wiki01-offline-resource-complete',
        'serial': args.serial,
        'article': article,
        'plan': 'docs/full-migration-status-20261214.md §3 ⑤ offline PARTIAL gap',
        'bindings': dict(BINDINGS),
        'testSourceSha256': hashlib.sha256(source_bytes).hexdigest(),
        'steps': [],
        'stepResults': {},
        'progress': [],
        'backoffEvents': [],
        'device': {'hdcTarget': args.serial, 'available': True},
        'fullClientParity': False,
        'seeded': False,
        'fakeHttpDisabled': True,
    }

    project = args.project.resolve()
    if args.hap is None:
        hap_src = project / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    else:
        hap_src = args.hap.resolve()
    assert hap_src.is_file(), f'missing HAP: {hap_src}'
    hap = out / 'subject.hap'
    shutil.copyfile(hap_src, hap)
    hap_sha = hashlib.sha256(hap.read_bytes()).hexdigest()
    report['artifact'] = {
        'sha256': hap_sha,
        'bytes': hap.stat().st_size,
        'kind': 'production-gated-first_version-rebuilt',
        'source': str(hap_src),
    }
    receipt_src = project / '.benchmark-build-receipt.json'
    if receipt_src.is_file():
        shutil.copyfile(receipt_src, out / 'build-receipt.json')
        receipt = json.loads(receipt_src.read_bytes())
        report['receiptMatch'] = any(item.get('sha256') == hap_sha for item in receipt.get('artifacts', []))
        offline_src = next(
            (item for item in receipt.get('sources') or [] if item.get('path', '').endswith('core/Offline.ts')),
            None,
        )
        report['offlineSource'] = offline_src

    probes = {
        'publicSearch': probe_http(
            f'https://en.wikipedia.org/w/api.php?action=opensearch&search={urllib.parse.quote(article)}&limit=3&format=json'
        ),
        'publicMobileHtml': probe_http(
            f'https://en.wikipedia.org/api/rest_v1/page/mobile-html/{urllib.parse.quote(article.replace(" ", "_"))}'
        ),
        'commonsHeadSample': probe_http('https://upload.wikimedia.org/wikipedia/commons/thumb/a/a1/Debris-GEO1280.jpg/40px-Debris-GEO1280.jpg'),
    }
    (out / 'host-probes.json').write_text(json.dumps(probes, indent=2) + '\n', encoding='utf8')
    report['hostProbes'] = {key: value.get('ok') is True for key, value in probes.items()}
    report['stepResults']['host-probes'] = {
        'passed': report['hostProbes']['publicSearch'] and report['hostProbes']['publicMobileHtml'],
        'details': report['hostProbes'],
    }

    def command(*values, timeout=120):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def dump(name: str) -> str:
        for _ in range(5):
            response = command('shell', 'uitest', 'dumpLayout')
            remote = re.search(r'/data/\S+\.json', response)
            if remote:
                break
            time.sleep(1)
        assert remote, 'No UI hierarchy'
        payload = command('shell', 'cat', remote.group())
        (out / (name + '.json')).write_text(payload, encoding='utf8')
        return payload

    def attributes(payload: str):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []):
                yield from walk(child)
        return list(walk(json.loads(payload)))

    def wait_for(control: str, name: str, timeout: int = 120) -> str:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if control in payload:
                return payload
            if 'onboarding-skip' in payload:
                tap_control(binary, args.serial, 'onboarding-skip', 'skip-onboarding', out / (name + '-skip.json'))
            time.sleep(0.8)
        raise AssertionError('Timed out: ' + control)

    def tap(control: str, name: str, **kwargs) -> None:
        result = tap_control(binary, args.serial, control, name, out / (name + '-before.json'), **kwargs)
        report['steps'].append(result)
        assert result['performed'], result
        time.sleep(0.5)

    def mark(step: str, passed: bool, **extra) -> None:
        report['stepResults'][step] = {'passed': passed, **extra}

    def read_offline_state() -> dict:
        try:
            raw = command('shell', 'cat', remote_files + 'offline.json')
            (out / 'offline-latest.json').write_text(raw, encoding='utf8')
            return json.loads(raw)
        except Exception as warning:
            (out / 'offline-read-warning.txt').write_text(str(warning), encoding='utf8')
            return {'schema': 1, 'jobs': []}

    def read_offline_job() -> dict | None:
        manifest = read_offline_state()
        return next(
            (
                item for item in manifest.get('jobs', [])
                if item.get('document', {}).get('page', {}).get('title') == article
            ),
            None,
        )

    def read_library() -> dict:
        raw = command('shell', 'cat', remote_files + 'library.json')
        (out / 'library-latest.json').write_text(raw, encoding='utf8')
        return json.loads(raw)

    def wait_natural_ready(timeout: int) -> dict:
        deadline = time.monotonic() + timeout
        last_snapshot = ''
        last_ui_nudge = 0.0
        while time.monotonic() < deadline:
            state = read_offline_state()
            job = next(
                (
                    item for item in state.get('jobs', [])
                    if item.get('document', {}).get('page', {}).get('title') == article
                ),
                None,
            )
            stats = resource_stats(job)
            next_download_at = int(state.get('nextDownloadAt') or 0)
            now_ms = int(time.time() * 1000)
            cooling = next_download_at > now_ms
            snapshot = json.dumps({
                'status': stats['status'],
                'committed': stats['committed'],
                'total': stats['total'],
                'attempts': stats['attempts'],
                'cooling': cooling,
                'error': stats['error'][:160],
            }, ensure_ascii=False)
            if snapshot != last_snapshot:
                event = {
                    'at': int(time.time()),
                    'remainingSec': int(deadline - time.monotonic()),
                    'nextDownloadAt': next_download_at,
                    'coolingMs': max(0, next_download_at - now_ms),
                    **stats,
                }
                report['progress'].append(event)
                (out / 'progress-latest.json').write_text(json.dumps(event, indent=2) + '\n', encoding='utf8')
                last_snapshot = snapshot
                if '429' in stats['error'] or cooling:
                    report['backoffEvents'].append(event)
            if job and job.get('status') == 'ready':
                return job
            # Permanent fail with no scheduled resume after policy budget.
            if job and job.get('status') == 'failed' and not (job.get('nextAttempt') or 0) and not cooling:
                if (job.get('attempts') or 0) >= 5:
                    return job
            # Do not thrash Retry during queue-wide cooldown; only nudge after cooldown if still failed.
            if (
                job
                and job.get('status') == 'failed'
                and not cooling
                and time.monotonic() - last_ui_nudge > 90
            ):
                try:
                    if 'download-list' in dump('offline-nudge-scan'):
                        tap('download-list', f'download-nudge-{int(time.time())}')
                    retry_id = 'download-retry-' + article
                    if retry_id in dump('offline-nudge-btn'):
                        tap(retry_id, f'retry-nudge-{int(time.time())}')
                    last_ui_nudge = time.monotonic()
                    report.setdefault('offlineNudges', []).append({
                        'at': int(time.time()),
                        'error': stats['error'],
                        'status': stats['status'],
                    })
                except Exception as warning:
                    report.setdefault('offlineNudgeWarnings', []).append(str(warning))
                    last_ui_nudge = time.monotonic()
            time.sleep(8)
        job = read_offline_job()
        return job or {'status': 'missing', 'error': 'timeout', 'resources': []}

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            try:
                command('uninstall', bundle)
                report['uninstalledPrior'] = True
            except Exception as warning:
                report['uninstalledPrior'] = False
                report['uninstallWarning'] = str(warning)
            report['install'] = command('install', '-r', str(hap), timeout=180)
            command('shell', 'aa', 'force-stop', bundle)
            time.sleep(1.5)

            launched = False
            for attempt in range(4):
                command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                time.sleep(2.5 + attempt)
                try:
                    wait_for('home-search', f'home-attempt-{attempt}', timeout=45)
                    launched = True
                    break
                except AssertionError:
                    try:
                        dump(f'launch-miss-{attempt}')
                    except Exception:
                        pass
                    command('shell', 'aa', 'force-stop', bundle)
                    time.sleep(1)
            if not launched:
                wait_for('home-search', 'home', timeout=90)
            mark('launch', True)

            tap('nav-more', 'nav-more-settings')
            wait_for('settings', 'more-menu', timeout=40)
            tap('settings', 'open-settings')
            wait_for('settings-language', 'settings-ready', timeout=40)
            tap('settings-language', 'set-primary-language', action_type='inputText',
                text_value='en', replace_text=True, hide_keyboard=True)
            for attempt in range(12):
                rows = attributes(dump(f'settings-scroll-{attempt}'))
                if any(row.get('id') == 'save-settings' and row.get('visible') == 'true' for row in rows):
                    break
                scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
                if scrolls:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
                    command('shell', 'uitest', 'uiInput', 'swipe', str((x1 + x2) // 2), str(y2 - 120),
                            str((x1 + x2) // 2), str(y1 + 120), '600')
            tap('save-settings', 'save-settings-en')
            time.sleep(1.0)
            if 'nav-explore' in dump('after-settings-save'):
                tap('nav-explore', 'nav-explore-after-settings')
            else:
                command('shell', 'aa', 'force-stop', bundle)
                command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'home-after-language', timeout=90)
            library_lang = read_library().get('settings', {}).get('language')
            mark('pin-english', library_lang == 'en', language=library_lang)
            assert library_lang == 'en', library_lang

            tap('nav-search', 'nav-search')
            wait_for('search-input', 'search-ready')
            tap('search-input', 'search-query', action_type='inputText',
                text_value=article, replace_text=True, hide_keyboard=True)
            if 'search-submit' in dump('pre-submit'):
                tap('search-submit', 'search-submit')
            wait_for(article_id, 'search-results', timeout=120)
            tap(article_id, 'open-article')
            wait_for('save-article', 'reader-ready', timeout=150)
            mark('search-enter-article', True, article=article, source='public-en.wikipedia.org')

            list_ids = [item['id'] for item in read_library().get('lists', [])]
            if not list_ids:
                tap('nav-saved', 'nav-saved-create')
                wait_for('new-list', 'saved-ready')
                list_ids = [item['id'] for item in read_library().get('lists', [])]
            wait_for('save-article', 'pre-save')
            tap('save-article', 'save-article-0')
            wait_for('save-to-list-0', 'save-sheet-0')
            tap('save-to-list-0', 'save-to-0')
            wait_for('save-article', 'after-save-0', timeout=90)
            mark('save-default-list', True)

            tap('nav-saved', 'nav-saved-download')
            wait_for('list-0', 'lists-for-download')
            tap('list-0', 'open-default-list')
            wait_for('download-list', 'list-detail')
            tap('download-list', 'download-list')
            time.sleep(2)
            mark('download-queued', True)

            started = time.time()
            job = wait_natural_ready(args.timeout_sec)
            elapsed = int(time.time() - started)
            stats = resource_stats(job)
            (out / 'offline-final.json').write_text(
                json.dumps(job, indent=2, ensure_ascii=False) + '\n', encoding='utf8'
            )
            state = read_offline_state()
            (out / 'offline-final-state.json').write_text(json.dumps({
                'nextDownloadAt': state.get('nextDownloadAt'),
                'jobStatus': stats['status'],
                'stats': stats,
                'elapsedSec': elapsed,
                'backoffEvents': len(report['backoffEvents']),
            }, indent=2) + '\n', encoding='utf8')

            integrity_ok = (
                stats['status'] == 'ready'
                and stats['total'] > 0
                and stats['missing'] == 0
                and all(item.get('record') for item in (job.get('resources') or []))
            )
            still_cooling = int(state.get('nextDownloadAt') or 0) > int(time.time() * 1000)
            throttled = (
                not integrity_ok
                and (
                    '429' in stats['error']
                    or still_cooling
                    or bool(report['backoffEvents'])
                    or (stats['status'] in {'failed', 'waiting', 'queued', 'downloading'} and stats['committed'] > 0)
                )
            )

            mark(
                'offline-resource-complete',
                integrity_ok,
                mode='natural',
                elapsedSec=elapsed,
                **stats,
                stillCooling=still_cooling,
                backoffEvents=len(report['backoffEvents']),
            )

            if integrity_ok:
                report['verdict'] = 'PASS'
                report['passed'] = True
                report['resourceCounts'] = {
                    'total': stats['total'],
                    'committed': stats['committed'],
                    'missing': 0,
                }
            elif throttled:
                report['verdict'] = 'PARTIAL'
                report['passed'] = False
                report['partial'] = True
                report['resourceCounts'] = {
                    'total': stats['total'],
                    'committed': stats['committed'],
                    'missing': stats['missing'],
                }
                report['verdictReason'] = (
                    'Natural offline queue still under Commons/enwiki HTTP 429 backoff/resume after '
                    f'{elapsed}s; committed {stats["committed"]}/{stats["total"]}. No seeding; no fake 200s.'
                )
            else:
                report['verdict'] = 'FAIL'
                report['passed'] = False
                report['resourceCounts'] = {
                    'total': stats['total'],
                    'committed': stats['committed'],
                    'missing': stats['missing'],
                }
                report['verdictReason'] = stats['error'] or f'status={stats["status"]}'

            report['claims'] = [
                f'rebuilt first_version HAP {hap_sha[:12]}',
                'Public enwiki/Commons read-only natural download (no seeding)',
                '429 queue-wide cooldown + Commons pacing in Offline.ts',
            ]
            report['nonClaims'] = [
                'Not full first-flow cold-read / INTERNET-denied package this sibling',
                'Not ReadingLists REST sync',
                'Not fullClientParity / VER-01 / agent_result',
            ]
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf8')
            (out / 'README.md').write_text(
                '\n'.join([
                    '# harmony-wiki01-offline-complete-v1',
                    '',
                    'Work order ⑤ — Wikipedia offline resource-complete sibling (closes first-flow PARTIAL gap).',
                    '',
                    f'| Field | Value |',
                    f'|---|---|',
                    f'| Verdict | **{report.get("verdict", "FAIL")}** |',
                    f'| HAP sha256 | `{hap_sha}` |',
                    f'| Device | Harmony HVD `{args.serial}` |',
                    f'| Article | {article} (public en.wikipedia.org / Commons RO) |',
                    f'| Resources | {json.dumps(report.get("resourceCounts", {}))} |',
                    f'| Backoff events | {len(report.get("backoffEvents", []))} |',
                    f'| Seeded | `{report.get("seeded")}` |',
                    f'| `agentResult` | `false` |',
                    '',
                    '## Policy',
                    '',
                    '- Natural download only; no host-seeded ready job; no fake HTTP 200s.',
                    '- Shared Offline client: queue-wide 429 cooldown (90s floor / Retry-After), Commons pacing 200ms, aligned job+queue deadlines, 12 rate-limit attempts.',
                    '',
                    '## Artifacts',
                    '',
                    '- `report.json`, `offline-final.json`, `progress-latest.json`, `host-probes.json`, `subject.hap`, `build-receipt.json`',
                    '',
                ]) + '\n',
                encoding='utf8',
            )

    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'partial': report.get('partial'),
        'resourceCounts': report.get('resourceCounts'),
        'backoffEvents': len(report.get('backoffEvents', [])),
        'artifact': report.get('artifact'),
        'error': report.get('error'),
        'evidence': str(out),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
