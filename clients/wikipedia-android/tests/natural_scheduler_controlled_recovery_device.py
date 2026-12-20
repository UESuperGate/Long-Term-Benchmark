"""Real OS WorkScheduler delivery under an explicit controlled HTTP boundary.

Only mock_pass is eligible here. This never supplies public-vendor dual acceptance.

Protocol (matches prior harmony-natural-background-v1 honesty):
  1. Restrict downloadWifiOnly
  2. Save article via product UI → job status waiting (0 committed)
  3. Unrestrict wifi-only via settings
  4. HOME immediately
  5. Wait for natural OS WorkScheduler delivery — NO hidumper / harness startWork force
  6. PASS only if DownloadWorker lease + ready (or honest progress) under natural wait

Refuse as PASS: hidumper force, harness-only startWork, continuous-transfer adjacency alone.
HARD CLEANUP: install from source HAP path; never leave subject.hap / *.hap in evidence.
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
import psutil

def _repo_root() -> pathlib.Path:
    here = pathlib.Path(__file__).resolve()
    for candidate in [here.parent, *here.parents]:
        if (candidate / 'scripts' / 'ltb_arkts_ui.py').is_file():
            return candidate
    raise RuntimeError('Long-Term-Benchmark root not found from ' + str(here))


ROOT = _repo_root()
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_arkts_ui import tap_control
from ltb_filelock import LOCK_EX, LOCK_UN, flock, lock_path
from ltb_paths import hdc_bin
from resource_fault_service_host import stop_owned_service

BINDINGS = {
    'taskBindingsChanged': False,
    'agentResultStarted': False,
    'fullClientParity': False,
    'androidRef': 'r/50566-r-2026-02-04',
    'androidCommit': '6a085362ecf74ff69a3abf689038ba2882976c07',
    'productVariant': 'prodDebug',
    'productProfile': 'first_version',
}

DEFAULT_HAP = (
    ROOT / 'clients/wikipedia-android/harmony'
    / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
)


def resource_stats(job: dict | None) -> dict:
    resources = (job or {}).get('resources') or []
    committed = sum(1 for item in resources if item.get('record'))
    return {
        'total': len(resources),
        'committed': committed,
        'status': (job or {}).get('status'),
        'error': (job or {}).get('error') or '',
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument('--article', default='Task04Smoke1797417600')
    parser.add_argument('--mock-service',type=pathlib.Path,required=True)
    parser.add_argument('--hap', type=pathlib.Path)
    parser.add_argument('--timeout-sec', type=int, default=150 * 60)
    parser.add_argument('--verify-periodic-first-delay',action='store_true')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.baseline')
    parser.add_argument('--project', type=pathlib.Path, default=ROOT/'clients/wikipedia-android/harmony')
    args = parser.parse_args()
    service=json.loads((args.mock_service/'service.json').read_text(encoding='utf8'))
    fixture=json.loads((args.mock_service/'fixture.json').read_text(encoding='utf8'))
    assert service['networkMockOnly'] and service['resourceCount']==40 and fixture['title']==args.article
    binding=json.loads((args.project/'integration-source-binding.json').read_text(encoding='utf8'))
    assert binding['networkMockOnly'] and binding['queueClockSchedulerUnmodified'] and binding['productProfile']=='first_version'
    assert '127.0.0.1:'+str(service['port']) in (args.project/'entry/src/main/ets/platform/WikiHttp.ets').read_text(encoding='utf8')
    invariants=json.loads((args.project/'production-source-invariants.json').read_text(encoding='utf8'))
    reference=args.mock_service/'production-build-receipt.json'
    assert hashlib.sha256(reference.read_bytes()).hexdigest()==invariants['productionReferenceReceiptSha256']
    protected={row['path']:row['sha256'] for row in json.loads(reference.read_text(encoding='utf8'))['sources']}
    for row in invariants['protectedFiles']:
        assert hashlib.sha256((args.project/row['path']).read_bytes()).hexdigest()==row['sha256']==protected[row['path']]

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = args.bundle
    assert bundle.startswith('org.wikipedia.harmony.integration.natural'), 'Long natural wait requires its own isolated bundle'
    article = args.article
    article_id = f'article-en-{article}'
    remote_files = f'/data/app/el2/100/base/{bundle}/haps/entry/files/'
    remote_index = remote_files + 'offline.json'

    hap = (args.hap or args.project/'entry/build/default/outputs/default/entry-default-unsigned.hap').resolve()
    assert hap.is_file(), hap
    hap_sha = hashlib.sha256(hap.read_bytes()).hexdigest()
    project = args.project.resolve()
    assert bundle in (project/'AppScope/app.json5').read_text(encoding='utf8')
    receipt = json.loads((project / '.benchmark-build-receipt.json').read_text(encoding='utf8'))
    artifact_matches = any(item['sha256'] == hap_sha for item in receipt['artifacts'])
    assert artifact_matches, hap_sha
    for item in receipt['sources']:
        assert hashlib.sha256((project / item['path']).read_bytes()).hexdigest() == item['sha256'], item['path']
    (out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')

    source_bytes = pathlib.Path(__file__).read_bytes()
    (out / 'test-source.py').write_bytes(source_bytes)

    report: dict = {
        'schemaVersion': 1,
        'kind': 'native-os-scheduler-controlled-http-regression',
        'platform': 'harmony',
        'feature': 'savedpages-natural-scheduler-controlled-http',
        'behaviorId': 'savedpages.scheduler.natural-work-controlled-http',
        'scenarioId': 'natural-scheduler',
        'serial': args.serial,
        'agentResult': False,
        'bindings': dict(BINDINGS),
        'article': article,
        'steps': [],
        'stepResults': {},
        'progress': [],
        'behaviors': {
            'enqueuedViaProductPath': False,
            'backgroundedWithoutForceTrigger': False,
            'naturalWorkSchedulerDelivery': False,
            'downloadWorkerLeaseProven': False,
            'readyWithoutForegroundOnlyPump': False,
            'continuousTransferOnly': False,
            'hidumperForceUsed': False,
        },
        'passed': False,
        'verdict': 'FAIL',
        'computerUse': False,
        'counterpartOf': None,
        'inventedDualPass': False,
        'subjectHapCopiedToEvidence': False,
        'fullClientParity': False,
        'fakeHttpDisabled': False,
        'networkMockOnly': True,
        'publicVendorAcceptance': False,
        'productionClockOrSchedulerChanged': False,
        'prepRef': str(args.mock_service),
        'priorNaturalFail': 'audits/wikipedia_full_migration_20261210/harmony-natural-background-v1/report.json',
        'adjacencyNotThisId': [
            'audits/wikipedia_full_migration_20261210/harmony-background-v1/',
            'audits/wikipedia_full_migration_20261210/harmony-continuous-transfer-v3/',
            'audits/wikipedia_full_migration_20261210/harmony-savedpages-storage-429-dual-v1/',
            'audits/wikipedia_full_migration_20261210/harmony-savedpages-two-version-dual-v1/',
        ],
        'testSourceSha256': hashlib.sha256(source_bytes).hexdigest(),
        'artifact': {
            'sha256': hap_sha,
            'bytes': hap.stat().st_size,
            'kind': 'first_version-product-with-explicit-HTTP-boundary-routing',
            'rebuildPath': str(hap.relative_to(ROOT)).replace('\\', '/'),
            'buildReceiptMatches': artifact_matches,
            'productionRebuildReason': 'Actual product queue and scheduler; only declared HTTP routing differs',
        },
        'naturalDefinition': {
            'passEligible': [
                'Product UI enqueue',
                'OS natural WorkScheduler delivery',
                'DownloadWorker lease + ready/progress without foreground-only pump as sole path',
            ],
            'refuseAsPass': [
                'hidumper -s 1904 force callback',
                'Harness-only workScheduler.startWork as pass proof',
                'Continuous-transfer / retainedBackground adjacency alone',
            ],
        },
    }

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
        if not result.get('performed'):
            reveal(control,name+'-reveal')
            result=tap_control(binary,args.serial,control,name,out/(name+'-revealed.json'),**kwargs)
        report['steps'].append(result)
        assert result['performed'], result
        if kwargs.get('action_type')=='inputText':
            payload=dump(name+'-ime-state')
            if any(row.get('bundleName')=='com.huawei.hmos.inputmethod' and row.get('visible')=='true' for row in attributes(payload)):
                command('shell','uitest','uiInput','keyEvent','Back')
                report['steps'].append({'step':name+'-hide-ime','realUi':True,'verifiedBundle':'com.huawei.hmos.inputmethod'})
        time.sleep(0.5)

    def reveal(control: str, name: str) -> None:
        previous=None
        unchanged=0
        below=control not in ['save-settings','download-wifi-only']
        for attempt in range(18):
            rows = attributes(dump(name + '-scroll-' + str(attempt)))
            signature=tuple((row.get('id'),row.get('bounds')) for row in rows if row.get('id') and row.get('visible')=='true')
            unchanged=unchanged+1 if signature==previous else 0
            previous=signature
            if unchanged>=2:below=not below;unchanged=0
            matches = [row for row in rows if row.get('id') == control and row.get('visible') == 'true']
            if matches:
                bounds = list(map(int, re.findall(r'-?\d+', matches[0].get('bounds', ''))))
                if len(bounds) == 4 and bounds[3] > bounds[1] and bounds[2] > bounds[0]:
                    return
            scrolls = [row for row in rows if row.get('type') == 'Scroll' and row.get('visible') == 'true']
            assert scrolls, 'No visible scroll container for ' + control
            x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', scrolls[-1]['bounds']))
            target=next((row for row in rows if row.get('id')==control),None)
            original=list(map(int,re.findall(r'-?\d+',(target or {}).get('origBounds',''))))
            if len(original)==4:below=original[1]>=y1
            command(
                'shell', 'uitest', 'uiInput', 'swipe',
                str((x1 + x2) // 2), str(y2 - 120 if below else y1 + 120),
                str((x1 + x2) // 2), str(y1 + 120 if below else y2 - 120), '600',
            )

    def mark(step: str, passed: bool, **extra) -> None:
        report['stepResults'][step] = {'passed': passed, **extra}

    def read_offline_state() -> dict:
        raw = command('shell', 'cat', remote_index)
        (out / 'offline-latest.json').write_text(raw, encoding='utf8')
        return json.loads(raw)

    def find_job(state: dict) -> dict | None:
        return next(
            (
                item for item in state.get('jobs', [])
                if item.get('document', {}).get('page', {}).get('title') == article
            ),
            None,
        )

    def read_library() -> dict:
        raw = command('shell', 'cat', remote_files + 'library.json')
        (out / 'library-latest.json').write_text(raw, encoding='utf8')
        return json.loads(raw)

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    preexisting=True
    install_attempted=False
    created_reverse_ports=[]
    lock_held=True
    def package_present():
        listing=command('shell','bm','dump','-a')
        assert 'error:' not in listing.lower(), 'Unable to inspect bundle inventory'
        return bool(re.search(r'(?<![\w.])'+re.escape(bundle)+r'(?![\w.])',listing))
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            preexisting=package_present();report['preInstallPresent']=preexisting
            assert not preexisting,'Natural observer bundle already exists; preserving data'
            report['requiredAvailableMiB']=2048
            report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576
            report['resourceDeferred']=report['availableMiBBeforeInstall']<2048
            assert not report['resourceDeferred'],'Insufficient host memory; deferred before installing'
            port=str(service['port'])
            pair=['tcp:'+port,'tcp:'+port]
            mappings=[line.split() for line in command('fport','ls').splitlines()]
            relevant=[row for row in mappings if len(row)==4 and row[0]==args.serial and row[1:3]==pair]
            report['preexistingServiceMappings']=relevant
            assert not any(row[3]=='[Forward]' for row in relevant),'Preserving an ambiguous preexisting forward mapping'
            if not any(row[3]=='[Reverse]' for row in relevant):
                created_reverse_ports.append(port)
                command('rport',*pair)
            current=[line.split() for line in command('fport','ls').splitlines()]
            assert [args.serial,*pair,'[Reverse]'] in current,'Own reverse mapping was not registered'
            report['createdReversePorts']=created_reverse_ports
            install_attempted=True
            report['install'] = command('install', str(hap), timeout=180)
            assert 'successfully' in report['install'].lower() and not re.search(r'code:\s*\d+|insufficient',report['install'],re.I)
            report['installed']=package_present();assert report['installed']
            (out/'installation-state.json').write_text(json.dumps({'bundle':bundle,'serial':args.serial,'preInstallPresent':False,'installed':True,'testStillRunning':True,'retentionReason':'Natural OS scheduler observation; this test has not ended'},indent=2),encoding='utf8')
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
                    command('shell', 'aa', 'force-stop', bundle)
                    time.sleep(1)
            if not launched:
                wait_for('home-search', 'home', timeout=90)
            mark('launch', True)

            # Pin English + enable wifi-only restriction before enqueue.
            tap('nav-more', 'nav-more-settings')
            wait_for('settings', 'more-menu', timeout=40)
            tap('settings', 'open-settings')
            reveal('settings-language','settings-ready')
            tap(
                'settings-language', 'set-primary-language',
                action_type='inputText', text_value='en', replace_text=True, hide_keyboard=True,
            )
            reveal('download-wifi-only','wifi-setting')
            settings = read_library().get('settings', {})
            if not settings.get('downloadWifiOnly', False):
                tap('download-wifi-only', 'background-wifi-restrict')
            reveal('save-settings','save-restricted-setting')
            tap('save-settings', 'save-settings-wifi-restrict')
            time.sleep(1.0)
            if 'nav-explore' in dump('after-settings-save'):
                tap('nav-explore', 'nav-explore-after-settings')
            else:
                command('shell', 'aa', 'force-stop', bundle)
                command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'home-after-settings', timeout=90)
            assert read_library().get('settings', {}).get('downloadWifiOnly') is True
            mark('wifi-restrict', True)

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
            tap('save-article', 'save-article-0')
            wait_for('save-to-list-0', 'save-sheet-0')
            tap('save-to-list-0', 'save-to-0')
            wait_for('Article saved', 'offline-saved', timeout=90)
            report['behaviors']['enqueuedViaProductPath'] = True
            mark('save-default-list', True)

            tap('nav-more', 'offline-more')
            tap('offline-downloads', 'downloads-open')
            reveal('download-status-' + article, 'background-target')
            waiting_payload = wait_for('Waiting for Wi-Fi', 'background-waiting')
            assert 'Waiting for Wi-Fi' in waiting_payload
            initial_index = read_offline_state()
            pending = find_job(initial_index)
            assert pending is not None, 'No offline job after save'
            pending_stats = resource_stats(pending)
            assert pending.get('status') == 'waiting' and pending_stats['committed'] == 0, pending_stats
            (out / 'background-before.json').write_text(
                json.dumps(initial_index, indent=2, ensure_ascii=False) + '\n', encoding='utf8',
            )
            mark('queued-waiting-wifi', True, **pending_stats)

            # Unrestrict → HOME. Product path may register WorkScheduler; do NOT hidumper-force.
            tap('nav-more', 'background-unrestrict-more')
            tap('settings', 'background-unrestrict-settings')
            tap('download-wifi-only', 'background-unrestrict')
            tap('save-settings', 'background-unrestrict-save')
            command('shell', 'uitest', 'uiInput', 'keyEvent', 'Home')
            dump('background-home')
            report['behaviors']['backgroundedWithoutForceTrigger'] = True
            report['behaviors']['hidumperForceUsed'] = False

            trigger = 'Waiting for natural OS WorkScheduler delivery; no callback trigger sent.'
            (out / 'background-trigger.txt').write_text(trigger + '\n', encoding='utf8')
            report['backgroundTrigger'] = trigger
            observation={}
            for _ in range(12):
                try:
                    observation=json.loads(command('shell','cat',remote_files+'download-scheduler-observation.json'))
                    if observation.get('pending'):break
                except Exception:pass
                time.sleep(.5)
            (out/'scheduler-registration.json').write_text(json.dumps(observation,indent=2),encoding='utf8')
            assert observation.get('bundleName')==bundle,'Missing package-specific scheduler observation'
            report['appGroup']=observation.get('appGroup')
            report['groupQueryError']=observation.get('groupError')
            report['registeredWork']=observation.get('works',[])
            if args.verify_periodic_first_delay:
                periodic=next((work for work in report['registeredWork'] if work.get('workId')==1041),None)
                assert periodic and periodic.get('earliestStartTime')==7200000,'Periodic first execution was not deferred to its interval'
                raw_initial_events=soft('shell','cat',remote_files+'download-worker-events.jsonl')
                initial_events=[]
                for line in raw_initial_events.splitlines():
                    try:initial_events.append(json.loads(line))
                    except (ValueError,TypeError):pass
                initial_periodic=any(event.get('workId')==1041 and event.get('event')=='callback_start' for event in initial_events)
                report['periodicFirstDelayNativeObservation']={'earliestStartTime':periodic['earliestStartTime'],'initialPeriodicCallbackObserved':initial_periodic,'osQuotaCounterDirectlyObserved':False}
                (out/'periodic-first-delay-native.json').write_text(json.dumps(report['periodicFirstDelayNativeObservation'],indent=2),encoding='utf8')
                assert not initial_periodic,'An empty initial periodic callback still ran before pending work'
            report['phase']='natural_wait'
            report['testStillRunning']=True
            report['deviceLockReleasedDuringWait']=True
            (out/'report-running.json').write_text(json.dumps(report,indent=2),encoding='utf8')
            flock(lock,LOCK_UN);lock_held=False

            baseline_committed = pending_stats['committed']
            started = time.monotonic()
            deadline = started + args.timeout_sec
            current_job = pending
            current_index = initial_index
            worker_lease = False
            continuous_only = False
            worker_completed=False
            worker_progress=False
            while time.monotonic() < deadline:
                try:
                    current_index = read_offline_state()
                    current_job = find_job(current_index) or current_job
                except Exception as warning:
                    report.setdefault('offlineReadWarnings', []).append(str(warning))
                    time.sleep(5)
                    continue
                stats = resource_stats(current_job)
                event = {
                    'at': int(time.time()),
                    'elapsedSec': round(time.monotonic() - started, 1),
                    'remainingSec': int(deadline - time.monotonic()),
                    **stats,
                }
                (out/'observation-heartbeat.json').write_text(json.dumps({**event,'testStillRunning':True,'deviceLockHeld':False},indent=2),encoding='utf8')
                if not report['progress'] or report['progress'][-1].get('status') != stats['status'] or report['progress'][-1].get('committed') != stats['committed']:
                    report['progress'].append(event)
                    (out / 'progress-latest.json').write_text(json.dumps(event, indent=2) + '\n', encoding='utf8')

                raw_events=soft('shell','cat',remote_files+'download-worker-events.jsonl')
                worker_events=[]
                for line in raw_events.splitlines():
                    try:worker_events.append(json.loads(line))
                    except (ValueError,TypeError):pass
                (out/'background-worker-events.json').write_text(json.dumps(worker_events,indent=2),encoding='utf8')
                observation_raw=soft('shell','cat',remote_files+'download-scheduler-observation.json')
                try:
                    observation=json.loads(observation_raw)
                    (out/'scheduler-observation-latest.json').write_text(json.dumps(observation,indent=2),encoding='utf8')
                    previous=report.setdefault('schedulerRegistrations',[])
                    if not previous or previous[-1].get('at')!=observation.get('at'):
                        previous.append(observation)
                        (out/'scheduler-registrations.json').write_text(json.dumps(previous,indent=2),encoding='utf8')
                except (ValueError,TypeError):pass
                worker_lease=any(item.get('event')=='lease_acquired' for item in worker_events)
                loaded=[job for item in worker_events if item.get('event')=='queue_loaded' for job in item.get('jobs',[]) if job.get('key')==(current_job or {}).get('key')]
                finished=[job for item in worker_events if item.get('event')=='queue_idle' for job in item.get('jobs',[]) if job.get('key')==(current_job or {}).get('key')]
                worker_completed=any(job.get('status') in ['queued','waiting','downloading','failed'] for job in loaded) and any(job.get('status')=='ready' for job in finished)
                worker_progress=bool(loaded and finished and max(job.get('committed',0) for job in finished)>min(job.get('committed',0) for job in loaded))
                if stats['status']=='ready' and not worker_completed:continuous_only=True

                if stats['status'] == 'ready' and worker_lease and worker_completed:
                    break
                if stats['status'] == 'ready' and continuous_only and not worker_lease:
                    # Continuous-transfer adjacency alone is not natural-work PASS.
                    break
                time.sleep(5)

            elapsed = round(time.monotonic() - started, 1)
            final_stats = resource_stats(current_job)
            (out / 'background-after.json').write_text(
                json.dumps(current_index, indent=2, ensure_ascii=False) + '\n', encoding='utf8',
            )
            report['elapsedSec'] = elapsed
            report['finalStats'] = final_stats
            report['behaviors']['downloadWorkerLeaseProven'] = worker_lease
            report['behaviors']['continuousTransferOnly'] = bool(continuous_only and not worker_lease)
            report['backgroundWorker'] = {
                'nativeCallback': worker_lease,
                'trigger': 'natural OS scheduling',
                'noForegroundReader': True,
                'hidumperForceUsed': False,
                'elapsedSeconds': elapsed,
                'ready': final_stats['status'] == 'ready',
                'committedDelta': final_stats['committed'] - baseline_committed,
            }

            natural_ready = (
                final_stats['status'] == 'ready'
                and worker_lease
                and worker_completed
                and not report['behaviors']['hidumperForceUsed']
            )
            natural_progress = (
                worker_lease
                and worker_progress
                and final_stats['committed'] > baseline_committed
                and not report['behaviors']['hidumperForceUsed']
            )
            report['behaviors']['naturalWorkSchedulerDelivery'] = bool(natural_ready or natural_progress)
            report['behaviors']['readyWithoutForegroundOnlyPump'] = bool(natural_ready)

            mark(
                'natural-work-wait',
                natural_ready,
                workerLease=worker_lease,
                continuousOnly=report['behaviors']['continuousTransferOnly'],
                **final_stats,
                elapsedSec=elapsed,
            )

            if natural_ready:
                report['verdict'] = 'PASS'
                report['passed'] = True
            elif natural_progress:
                report['verdict'] = 'PARTIAL'
                report['passed'] = False
                report['partial'] = True
                report['verdictReason'] = (
                    f'DownloadWorker lease proven under natural wait but not ready '
                    f'({final_stats["committed"]}/{final_stats["total"]}) within {elapsed}s.'
                )
            elif report['behaviors']['continuousTransferOnly'] and final_stats['status'] == 'ready':
                report['verdict'] = 'FAIL'
                report['passed'] = False
                report['verdictReason'] = (
                    'Queue completed via continuous-transfer adjacency only; '
                    'DownloadWorker natural WorkScheduler lease not proven — refuse as natural-work PASS.'
                )
            else:
                report['verdict'] = 'FAIL'
                report['passed'] = False
                report['verdictReason'] = (
                    f'OS background worker did not complete the queue under natural wait '
                    f'({elapsed}s; status={final_stats["status"]}; committed={final_stats["committed"]}/{final_stats["total"]}; '
                    f'workerLease={worker_lease}). No hidumper force applied.'
                )

            report['claims'] = [
                f'reuse first_version HAP {hap_sha[:12]}',
                'Product UI enqueue under wifi-only then unrestrict + HOME',
                'Natural WorkScheduler wait only — hidumper/startWork force refused as PASS',
            ]
            report['nonClaims'] = [
                'Never dual_pass: HTTP boundary is controlled even if the OS delivery is genuine',
                'Not invent from storage-429 / two-version PARTIAL',
                'Not continuous-transfer / hidumper adjacency as natural-work',
                'Not fullClientParity / VER-01 / agent_result',
                '≠ ReadingLists / app/offline',
            ]
            report['behaviorsClosed'] = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
        except Exception as error:
            report['error'] = str(error)
            report['verdict'] = 'FAIL'
            report['passed'] = False
            if not lock_held:flock(lock,LOCK_EX);lock_held=True
            try:
                dump('failure')
            except Exception:
                pass
        finally:
            if not lock_held:flock(lock,LOCK_EX);lock_held=True
            report['phase']='finished';report['testStillRunning']=False
            if install_attempted and not preexisting:
                try:
                    if package_present():
                        try:
                            index=json.loads(command('shell','cat',remote_index))
                            expected={row['url']:row for row in fixture['resources']}
                            verified=[];directory=out/'native-resources';directory.mkdir(exist_ok=True)
                            for job in index.get('jobs',[]):
                                for resource in job.get('resources',[]):
                                    record=resource.get('record');reference=expected.get(resource.get('url'))
                                    if not record or not reference:continue
                                    digest=record['key'];assert re.fullmatch(r'[a-f0-9]{64}',digest)
                                    assert digest==reference['sha256']
                                    target=directory/digest
                                    command('file','recv',remote_files+'offline-resources/'+digest,str(target))
                                    assert target.is_file() and hashlib.sha256(target.read_bytes()).hexdigest()==digest
                                    verified.append({'url':resource['url'],'sha256':digest,'bytes':target.stat().st_size,'matchesRealVendorCapture':True})
                            verification={'realCapturedResourceCount':40,'verified':verified,'all40Verified':len({row['url'] for row in verified})==40,'articleEnvelopeIsVendor':False,'networkMockOnly':True}
                            (out/'native-resource-verification.json').write_text(json.dumps(verification,indent=2),encoding='utf8')
                            if report['passed'] and not verification['all40Verified']:
                                report['passed']=False;report['resourceVerificationFailure']=True
                        except Exception as error:
                            report['resourceVerificationErrorType']=type(error).__name__;report['passed']=False
                        try:command('shell','aa','force-stop',bundle)
                        except Exception as error:report['forceStopWarning']=str(error)
                        report['uninstallOutput']=command('uninstall',bundle)
                except Exception as error:report['cleanupWarning']=str(error)
                try:
                    report['absenceVerified']=not package_present();report['uninstalled']=report['absenceVerified']
                except Exception as error:
                    report['absenceVerified']=False;report['cleanupVerificationError']=str(error)
                report['passed']=report['passed'] and report['absenceVerified']
                if not report['absenceVerified']:report['verdict']='FAIL'
            report['cleanupUninstalled']=report.get('absenceVerified',False)
            for port in reversed(created_reverse_ports):
                try:
                    pair=['tcp:'+port,'tcp:'+port]
                    rows=[line.split() for line in command('fport','ls').splitlines()]
                    relevant=[row for row in rows if len(row)==4 and row[0]==args.serial and row[1:3]==pair]
                    assert not any(row[3]!='[Reverse]' for row in relevant),'Preserving an unexpected mapping owner/direction'
                    if relevant:command('fport','rm',*pair)
                    after=[line.split() for line in command('fport','ls').splitlines()]
                    absent=[args.serial,*pair,'[Reverse]'] not in after
                    report.setdefault('createdReverseAbsenceVerified',{})[port]=absent
                    report['passed']=report['passed'] and absent
                except Exception as error:
                    report.setdefault('reverseCleanupErrors',{})[port]=type(error).__name__
                    report['passed']=False
            try:report['mockServiceCleanup']=stop_owned_service(args.mock_service)
            except Exception as error:
                report['mockServiceCleanupErrorType']=type(error).__name__;report['passed']=False
            report['nativeOutcomeBeforeNetworkBoundaryLabel']=report['verdict']
            report['verdict']='mock_pass' if report['passed'] else ('mock_partial' if report.get('partial') else 'mock_fail')
            (out/'installation-state.json').write_text(json.dumps({'bundle':bundle,'serial':args.serial,'preInstallPresent':preexisting,'installed':report.get('installed',False),'uninstalled':report.get('uninstalled',False),'absenceVerified':report.get('absenceVerified',False),'testStillRunning':False},indent=2),encoding='utf8')
            report['subjectHapPresent'] = (out / 'subject.hap').exists()
            report['hapCopiesInEvidence'] = [p.name for p in out.glob('*.hap')]
            (out / 'report.json').write_text(
                json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf8',
            )
            (out / 'README.md').write_text(
                '\n'.join([
                    '# Natural OS scheduler under controlled HTTP',
                    '',
                    'Actual OS WorkScheduler, queue, clock, and lease; HTTP boundary is mock_only.',
                    '',
                    '| Field | Value |',
                    '|---|---|',
                    f'| Verdict | **{report.get("verdict", "FAIL")}** |',
                    f'| Production HAP sha256 | `{hap_sha}` |',
                    f'| Serial | `{args.serial}` |',
                    f'| Article | {article} (controlled envelope; captured vendor resources) |',
                    f'| DownloadWorker lease | {report["behaviors"].get("downloadWorkerLeaseProven")} |',
                    f'| Natural delivery | {report["behaviors"].get("naturalWorkSchedulerDelivery")} |',
                    f'| Ready without FG-only pump | {report["behaviors"].get("readyWithoutForegroundOnlyPump")} |',
                    f'| hidumper force | {report["behaviors"].get("hidumperForceUsed")} (refuse as PASS) |',
                    '| Public-vendor / dual acceptance | false |',
                    f'| `agentResult` | `false` |',
                    f'| HAP / `subject.hap` copy | **absent** (HARD CLEANUP) |',
                    '',
                    '## Limits',
                    '',
                    '- Refuse hidumper / harness `startWork` force as PASS.',
                    '- Continuous-transfer adjacency ≠ natural-work.',
                    '- two-version / network-cut / storage-429 stay harmony_only from prior PARTIAL (0 invent).',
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
        'verdictReason': report.get('verdictReason'),
        'evidence': str(out),
    }, ensure_ascii=False))


if __name__ == '__main__':
    try:main()
    finally:
        # Hash/binding guards run before device setup. Their failures must also
        # end this uniquely owned HTTP service, without touching any bundle.
        if '--mock-service' in sys.argv:
            service_directory=pathlib.Path(sys.argv[sys.argv.index('--mock-service')+1]).resolve()
            if (service_directory/'host-process.json').exists():
                try:stop_owned_service(service_directory)
                except Exception as error:
                    (service_directory/'outer-cleanup-failure.json').write_text(json.dumps({'errorType':type(error).__name__},indent=2),encoding='utf8')
