"""WIKI-01 Harmony dual: savedpages.fault.storage-429 natural 429 backoff/resume.

Reuses first_version production HAP (10baa1c62580…). Natural large-article download
against public Commons/enwiki — prove queue-wide HTTP 429 cooler + resume.
Optional storage-full notice is natural-only (no quota inject); host offline.test.cjs
remains adjacency, not acceptance.

HARD CLEANUP: install from source HAP path; never leave subject.hap / *.hap in evidence.
NO invent dual_pass — Android sibling must expose matching fault path.
Leave scheduler.natural-work untouched.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[3]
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

EXPECTED_HAP_PREFIX = '10baa1c62580'
DEFAULT_HAP = (
    ROOT / 'clients/wikipedia-android/harmony'
    / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
)


def probe_http(url: str, timeout: int = 20, attempts: int = 2) -> dict:
    last: dict = {'url': url, 'ok': False}
    headers = {'User-Agent': 'LTB-SavedpagesStorage429/1.0 (local migration audit)'}
    for attempt in range(attempts):
        try:
            request = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(request, timeout=timeout) as response:
                body = response.read(400)
                return {
                    'url': url,
                    'ok': True,
                    'status': getattr(response, 'status', 200),
                    'sample': body.decode('utf8', 'replace')[:200],
                    'attempt': attempt + 1,
                }
        except Exception as error:
            status = error.code if isinstance(error, urllib.error.HTTPError) else None
            last = {
                'url': url, 'ok': False, 'status': status,
                'error': str(error), 'attempt': attempt + 1,
            }
            time.sleep(1.0)
    return last


def resource_stats(job: dict | None) -> dict:
    resources = (job or {}).get('resources') or []
    committed = sum(1 for item in resources if item.get('record'))
    missing = [item.get('url') for item in resources if not item.get('record')]
    return {
        'total': len(resources),
        'committed': committed,
        'missing': len(missing),
        'missingSample': missing[:6],
        'status': (job or {}).get('status'),
        'error': (job or {}).get('error') or '',
        'attempts': (job or {}).get('attempts') or 0,
        'nextAttempt': (job or {}).get('nextAttempt') or 0,
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--article', default='Pi')
    parser.add_argument('--hap', type=pathlib.Path, default=DEFAULT_HAP)
    parser.add_argument('--timeout-sec', type=int, default=1500)
    parser.add_argument('--bundle', default='org.wikipedia.harmony.baseline')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = args.bundle
    article = args.article
    article_id = f'article-en-{article}'
    remote_files = f'/data/app/el2/100/base/{bundle}/haps/entry/files/'

    hap = args.hap.resolve()
    assert hap.is_file(), hap
    hap_sha = hashlib.sha256(hap.read_bytes()).hexdigest()
    assert hap_sha.startswith(EXPECTED_HAP_PREFIX), hap_sha

    source_bytes = pathlib.Path(__file__).read_bytes()
    (out / 'test-source.py').write_bytes(source_bytes)

    report: dict = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'savedpages-storage-429-dual-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': dict(BINDINGS),
        'article': article,
        'steps': [],
        'stepResults': {},
        'progress': [],
        'backoffEvents': [],
        'resumeEvents': [],
        'behaviors': {
            'rateLimitBackoffProven': False,
            'resumeAfterBackoff': False,
            'storageFaultProven': False,
        },
        'passed': False,
        'verdict': 'FAIL',
        'computerUse': False,
        'counterpartOf': 'android-savedpages-storage-429-dual-v1',
        'inventedDualPass': False,
        'subjectHapCopiedToEvidence': False,
        'fullClientParity': False,
        'seeded': False,
        'fakeHttpDisabled': True,
        'prepRef': 'audits/wikipedia_full_migration_20261210/savedpages-residual-bookkeeping-20261214/report.json',
        'adjacencyNotThisId': [
            'audits/wikipedia_full_migration_20261210/harmony-wiki01-offline-complete-v1/report.json',
            'clients/wikipedia-android/tests/offline.test.cjs',
        ],
        'testSourceSha256': hashlib.sha256(source_bytes).hexdigest(),
        'artifact': {
            'sha256': hap_sha,
            'bytes': hap.stat().st_size,
            'kind': 'first_version-baseline-production',
            'rebuildPath': str(hap.relative_to(ROOT)).replace('\\', '/'),
            'reuseMatchedExpected': hap_sha.startswith(EXPECTED_HAP_PREFIX),
            'productionRebuildReason': 'reuse first_version HAP (10baa1c62580…)',
        },
    }

    probes = {
        'publicSearch': probe_http(
            'https://en.wikipedia.org/w/api.php?action=opensearch&search='
            + urllib.parse.quote(article) + '&limit=3&format=json'
        ),
        'publicMobileHtml': probe_http(
            'https://en.wikipedia.org/api/rest_v1/page/mobile-html/'
            + urllib.parse.quote(article.replace(' ', '_'))
        ),
        'commonsSample': probe_http(
            'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a1/'
            'Debris-GEO1280.jpg/40px-Debris-GEO1280.jpg'
        ),
    }
    (out / 'host-probes.json').write_text(json.dumps(probes, indent=2) + '\n', encoding='utf8')
    report['hostProbes'] = {key: value.get('ok') is True for key, value in probes.items()}

    def command(*values, timeout=120):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        if result.returncode or '[Fail]' in result.stdout:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout

    def soft(*values, timeout=45):
        result = subprocess.run(
            [binary, '-t', args.serial, *values],
            capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout,
        )
        return result.stdout + result.stderr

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

    def read_library() -> dict:
        raw = command('shell', 'cat', remote_files + 'library.json')
        (out / 'library-latest.json').write_text(raw, encoding='utf8')
        return json.loads(raw)

    def find_job(state: dict) -> dict | None:
        return next(
            (
                item for item in state.get('jobs', [])
                if item.get('document', {}).get('page', {}).get('title') == article
            ),
            None,
        )

    def wait_fault_matrix(timeout: int) -> dict:
        deadline = time.monotonic() + timeout
        last_snapshot = ''
        last_ui_nudge = 0.0
        saw_backoff = False
        committed_at_backoff = 0
        cooling_seen = False
        resume_seen = False
        storage_seen = False

        while time.monotonic() < deadline:
            state = read_offline_state()
            job = find_job(state)
            stats = resource_stats(job)
            next_download_at = int(state.get('nextDownloadAt') or 0)
            now_ms = int(time.time() * 1000)
            cooling = next_download_at > now_ms
            err = stats['error']
            is_429 = '429' in err
            is_storage = 'storage limit' in err.lower() or 'storage temporarily' in err.lower()
            if is_storage:
                storage_seen = True
            if is_429 or cooling:
                if not saw_backoff:
                    committed_at_backoff = stats['committed']
                saw_backoff = True
                if cooling:
                    cooling_seen = True
            if saw_backoff and not cooling:
                if (
                    stats['status'] in {'downloading', 'queued', 'ready'}
                    or stats['committed'] > committed_at_backoff
                    or (stats['status'] == 'failed' and stats['committed'] > committed_at_backoff)
                ):
                    resume_seen = True

            snapshot = json.dumps({
                'status': stats['status'],
                'committed': stats['committed'],
                'total': stats['total'],
                'attempts': stats['attempts'],
                'cooling': cooling,
                'error': err[:160],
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
                if is_429 or cooling:
                    report['backoffEvents'].append(event)
                if resume_seen:
                    report['resumeEvents'].append(event)

            # Early success for this dual: 429 cooler + resume proven (storage optional).
            if saw_backoff and resume_seen:
                return {
                    'job': job or {},
                    'stats': stats,
                    'sawBackoff': True,
                    'resumeSeen': True,
                    'storageSeen': storage_seen,
                    'coolingSeen': cooling_seen,
                    'earlyExit': True,
                    'ready': stats['status'] == 'ready',
                }

            if job and job.get('status') == 'ready' and saw_backoff:
                return {
                    'job': job,
                    'stats': stats,
                    'sawBackoff': True,
                    'resumeSeen': True,
                    'storageSeen': storage_seen,
                    'coolingSeen': cooling_seen,
                    'earlyExit': False,
                    'ready': True,
                }

            if (
                job
                and job.get('status') == 'failed'
                and not cooling
                and not (job.get('nextAttempt') or 0)
                and (job.get('attempts') or 0) >= 5
                and not saw_backoff
            ):
                return {
                    'job': job,
                    'stats': stats,
                    'sawBackoff': False,
                    'resumeSeen': False,
                    'storageSeen': storage_seen,
                    'coolingSeen': cooling_seen,
                    'earlyExit': False,
                    'ready': False,
                    'permanentFail': True,
                }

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
                        'error': err,
                        'status': stats['status'],
                    })
                except Exception as warning:
                    report.setdefault('offlineNudgeWarnings', []).append(str(warning))
                    last_ui_nudge = time.monotonic()
            time.sleep(8)

        job = find_job(read_offline_state())
        stats = resource_stats(job)
        return {
            'job': job or {'status': 'missing', 'error': 'timeout', 'resources': []},
            'stats': stats,
            'sawBackoff': saw_backoff,
            'resumeSeen': resume_seen,
            'storageSeen': storage_seen,
            'coolingSeen': cooling_seen,
            'earlyExit': False,
            'ready': stats['status'] == 'ready',
            'timedOut': True,
        }

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            soft('uninstall', bundle)
            report['install'] = command('install', '-r', str(hap), timeout=180)
            assert 'successfully' in report['install'].lower() or 'success' in report['install'].lower()
            assert not (out / 'subject.hap').exists()
            assert not list(out.glob('*.hap')), 'HAP must not land in evidence'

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
            tap(
                'settings-language', 'set-primary-language',
                action_type='inputText', text_value='en', replace_text=True, hide_keyboard=True,
            )
            for attempt in range(12):
                rows = attributes(dump(f'settings-scroll-{attempt}'))
                if any(row.get('id') == 'save-settings' and row.get('visible') == 'true' for row in rows):
                    break
                scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
                if scrolls:
                    x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[0]['bounds']))
                    command(
                        'shell', 'uitest', 'uiInput', 'swipe',
                        str((x1 + x2) // 2), str(y2 - 120),
                        str((x1 + x2) // 2), str(y1 + 120), '600',
                    )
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
            tap(
                'search-input', 'search-query',
                action_type='inputText', text_value=article, replace_text=True, hide_keyboard=True,
            )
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
            outcome = wait_fault_matrix(args.timeout_sec)
            elapsed = int(time.time() - started)
            stats = outcome['stats']
            (out / 'offline-final.json').write_text(
                json.dumps(outcome.get('job') or {}, indent=2, ensure_ascii=False) + '\n',
                encoding='utf8',
            )
            (out / 'offline-final-state.json').write_text(
                json.dumps({
                    'elapsedSec': elapsed,
                    'stats': stats,
                    'sawBackoff': outcome['sawBackoff'],
                    'resumeSeen': outcome['resumeSeen'],
                    'storageSeen': outcome['storageSeen'],
                    'coolingSeen': outcome['coolingSeen'],
                    'backoffEvents': len(report['backoffEvents']),
                    'resumeEvents': len(report['resumeEvents']),
                }, indent=2) + '\n',
                encoding='utf8',
            )

            report['behaviors']['rateLimitBackoffProven'] = bool(outcome['sawBackoff'])
            report['behaviors']['resumeAfterBackoff'] = bool(outcome['resumeSeen'])
            report['behaviors']['storageFaultProven'] = bool(outcome['storageSeen'])
            report['elapsedSec'] = elapsed
            report['resourceCounts'] = {
                'total': stats['total'],
                'committed': stats['committed'],
                'missing': stats['missing'],
            }
            report['earlyExit'] = bool(outcome.get('earlyExit'))
            report['ready'] = bool(outcome.get('ready'))

            mark(
                'storage-429-fault-matrix',
                outcome['sawBackoff'] and outcome['resumeSeen'],
                **{k: outcome[k] for k in (
                    'sawBackoff', 'resumeSeen', 'storageSeen', 'coolingSeen', 'ready'
                )},
                elapsedSec=elapsed,
            )

            if outcome['sawBackoff'] and outcome['resumeSeen']:
                # Storage optional — 429 backoff/resume alone closes the device dual assert.
                report['verdict'] = 'PASS'
                report['passed'] = True
                if not outcome['storageSeen']:
                    report['storageFaultNote'] = (
                        'Natural storage-full notice not observed this run; host offline.test.cjs '
                        'quota algorithm remains adjacency only (not mock_pass).'
                    )
            elif outcome['sawBackoff']:
                report['verdict'] = 'PARTIAL'
                report['passed'] = False
                report['partial'] = True
                report['verdictReason'] = (
                    f'HTTP 429 cooler observed but resume not proven within {elapsed}s '
                    f'(committed {stats["committed"]}/{stats["total"]}).'
                )
            else:
                report['verdict'] = 'FAIL'
                report['passed'] = False
                report['verdictReason'] = stats.get('error') or f'status={stats.get("status")}; no 429 cooler'

            report['claims'] = [
                f'reuse first_version HAP {hap_sha[:12]}',
                'Natural public Commons/enwiki download (no seeding, no fake 200s)',
                'Observes Offline.ts queue-wide 429 cooler + resume',
            ]
            report['nonClaims'] = [
                'Not dual_pass until Android sibling matches',
                'Not scheduler.natural-work',
                'Not invent storage-full from host unit',
                'Not fullClientParity / VER-01 / agent_result',
                '≠ ReadingLists / app/offline adjacency packs',
            ]
            report['behaviorsClosed'] = [
                key for key, value in report['behaviors'].items() if value
            ]
            report['behaviorsOpen'] = [
                key for key, value in report['behaviors'].items() if not value
            ]
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            report['passed'] = False
            try:
                dump('failure')
            except Exception:
                pass
        finally:
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            uninstall = soft('uninstall', bundle)
            report['cleanupUninstalled'] = 'successfully' in uninstall.lower() or 'success' in uninstall.lower()
            report['subjectHapPresent'] = (out / 'subject.hap').exists()
            report['hapCopiesInEvidence'] = [p.name for p in out.glob('*.hap')]
            (out / 'report.json').write_text(
                json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf8',
            )
            (out / 'README.md').write_text(
                '\n'.join([
                    '# harmony-savedpages-storage-429-dual-v1',
                    '',
                    'WIKI-01 Harmony device dual — `savedpages.fault.storage-429` natural 429 backoff/resume.',
                    '',
                    '| Field | Value |',
                    '|---|---|',
                    f'| Verdict | **{report.get("verdict", "FAIL")}** |',
                    f'| Production HAP sha256 | `{hap_sha}` |',
                    f'| Serial | `{args.serial}` |',
                    f'| Article | {article} (public RO) |',
                    f'| Backoff / resume | {report["behaviors"]["rateLimitBackoffProven"]} / '
                    f'{report["behaviors"]["resumeAfterBackoff"]} |',
                    f'| Storage fault | {report["behaviors"]["storageFaultProven"]} |',
                    f'| Counterpart | `android-savedpages-storage-429-dual-v1` |',
                    f'| `agentResult` | `false` |',
                    f'| HAP / `subject.hap` copy | **absent** (HARD CLEANUP) |',
                    '',
                    '## Limits',
                    '',
                    '- Do **not** invent dual_pass — Android sibling must expose matching cooler.',
                    '- `scheduler.natural-work` untouched (ranked #2 later).',
                    '- two-version / network-cut stay harmony_only from prior dual.',
                    '- Host `offline.test.cjs` ≠ acceptance / mock_pass.',
                    '',
                ]) + '\n',
                encoding='utf8',
            )

    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'artifact': report.get('artifact'),
        'elapsedSec': report.get('elapsedSec'),
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'subjectHapPresent': report.get('subjectHapPresent'),
        'error': report.get('error'),
        'evidence': str(out),
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
