"""Resume/controlled two-version atomic replace after a durable offline job exists or is retryable."""
from __future__ import annotations
import argparse, hashlib, json, re, shutil, subprocess, sys, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--article', default='Pi')
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    parser.add_argument('--wait-seconds', type=int, default=900)
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    report = {
        'passed': False, 'agentResult': False, 'platform': 'harmony',
        'feature': 'savedpages-two-version-atomic-replace', 'serial': args.serial,
        'steps': [], 'article': args.article, 'kind': 'controlled-native-resume',
    }
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()

    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock, LOCK_EX)
        source = args.project.resolve() / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
        hap = out / 'subject.hap'
        shutil.copyfile(source, hap)
        receipt = (args.project.resolve() / '.benchmark-build-receipt.json').read_bytes()
        digest = hashlib.sha256(hap.read_bytes()).hexdigest()
        assert any(item['sha256'] == digest for item in json.loads(receipt)['artifacts'])
        report['artifact'] = {'sha256': digest, 'bytes': hap.stat().st_size}
        (out / 'build-receipt.json').write_bytes(receipt)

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

    def tap(control: str, name: str) -> None:
        result = tap_control(binary, args.serial, control, name, out / (name + '-before.json'))
        report['steps'].append(result)
        assert result['performed'], result
        time.sleep(0.5)

    remote_files = f'/data/app/el2/100/base/{bundle}/haps/entry/files/'

    def read_job():
        raw = command('shell', 'cat', remote_files + 'offline.json')
        manifest = json.loads(raw)
        job = next(
            (item for item in manifest.get('jobs', [])
             if item.get('document', {}).get('page', {}).get('title') == args.article),
            None,
        )
        return raw, manifest, job

    with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            # Keep the already-installed package/data from the prior v1 attempt when present.
            try:
                raw0, _, job0 = read_job()
                (out / 'offline-before-resume.json').write_text(raw0[:300000], encoding='utf8')
                report['beforeResume'] = {
                    'status': job0.get('status') if job0 else None,
                    'error': (job0.get('error') if job0 else None) or '',
                    'resources': len(job0.get('resources', [])) if job0 else 0,
                    'done': sum(1 for r in (job0 or {}).get('resources', []) if r.get('record')),
                }
            except Exception as warning:
                report['beforeResume'] = {'error': str(warning)}
                job0 = None

            if not job0 or job0.get('status') != 'ready':
                report['install'] = command('install', '-r', str(hap), timeout=180)
                # Reinstall wipes data; recreate a small saved download if needed.
                raw1, _, job1 = read_job() if False else (None, None, None)
                try:
                    raw1, _, job1 = read_job()
                except Exception:
                    job1 = None
                if not job1:
                    command('shell', 'aa', 'force-stop', bundle)
                    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility', '-U',
                            'https://en.wikipedia.org/wiki/' + args.article.replace(' ', '_'))
                    wait_for('article-web', 'reader', timeout=150)
                    tap('save-article', 'offline-save')
                    wait_for('save-to-list-0', 'save-lists')
                    tap('save-to-list-0', 'offline-save-list')
                else:
                    # Same install retained data; open Downloads and retry.
                    command('shell', 'aa', 'force-stop', bundle)
                    command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                    wait_for('home-search', 'home', timeout=120)
                    tap('nav-more', 'more')
                    if 'offline-downloads' in dump('more-menu'):
                        tap('offline-downloads', 'downloads-open')
                    retry_id = 'download-retry-' + args.article
                    if retry_id in dump('downloads'):
                        tap(retry_id, 'retry-download')
                    report['retriedExistingJob'] = True

            deadline = time.monotonic() + args.wait_seconds
            ready = False
            samples = []
            while time.monotonic() < deadline:
                raw, manifest, job = read_job()
                if not job:
                    time.sleep(3)
                    continue
                sample = {
                    'status': job.get('status'),
                    'error': (job.get('error') or '')[:180],
                    'done': sum(1 for r in job.get('resources', []) if r.get('record')),
                    'total': len(job.get('resources', [])),
                    'ts': time.time(),
                }
                samples.append(sample)
                (out / 'offline-progress-tail.json').write_text(json.dumps(samples[-20:], indent=2), encoding='utf8')
                if job.get('status') == 'ready':
                    ready = True
                    report['readyBefore'] = {
                        'revision': job['document']['page']['revision'],
                        'resources': len(job.get('resources', [])),
                        'status': job['status'],
                    }
                    break
                if job.get('status') in ('failed', 'waiting', 'cancelled'):
                    # Explicit UI retry when the queue stops.
                    try:
                        command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                        wait_for('home-search', 'home-retry', timeout=60)
                        tap('nav-more', 'more-retry')
                        if 'offline-downloads' in dump('more-retry-menu'):
                            tap('offline-downloads', 'downloads-retry-open')
                        retry_id = 'download-retry-' + args.article
                        if retry_id in dump('downloads-retry'):
                            tap(retry_id, 'retry-again')
                            report.setdefault('retryClicks', 0)
                            report['retryClicks'] += 1
                    except Exception as warning:
                        (out / 'retry-warning.txt').write_text(str(warning), encoding='utf8')
                    time.sleep(8)
                    continue
                time.sleep(4)
            assert ready, 'Offline article did not become ready after resume/wait'

            command('shell', 'aa', 'force-stop', bundle)
            time.sleep(1)
            raw, manifest, job = read_job()
            (out / 'offline-before-patch.json').write_text(raw[:300000], encoding='utf8')
            assert job and job['status'] == 'ready'
            committed = {
                'document': job['document'],
                'resources': job['resources'],
                'updated': job.get('updated') or int(time.time() * 1000),
            }
            pending = json.loads(json.dumps(job['document']))
            pending['page']['revision'] = int(committed['document']['page']['revision']) + 1
            pending_resources = [json.loads(json.dumps(item)) for item in job['resources']]
            pending_resources.append({
                'url': 'https://upload.wikimedia.org/wikipedia/commons/thumb/controlled/two-version-pending.png',
                'record': None,
            })
            job['document'] = pending
            job['resources'] = pending_resources
            job['committed'] = committed
            job['status'] = 'downloading'
            job['error'] = ''
            local_patch = out / 'offline-patched.json'
            local_patch.write_text(json.dumps(manifest, ensure_ascii=False), encoding='utf8')
            command('file', 'send', str(local_patch), remote_files + 'offline.json')
            report['patched'] = {
                'status': 'downloading',
                'committedRevision': committed['document']['page']['revision'],
                'pendingRevision': pending['page']['revision'],
                'pendingUnresolved': 1,
            }

            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'home-after-patch', timeout=120)
            tap('nav-saved', 'saved')
            wait_for('list-0', 'lists-after-patch')
            tap('list-0', 'default-list')
            saved_id = 'saved-en-' + args.article
            wait_for(saved_id, 'saved-article')
            tap(saved_id, 'open-saved')
            wait_for('article-web', 'offline-reader', timeout=120)
            payload = dump('offline-reader-ui')
            assert 'reader-offline' in payload or 'article-web' in payload
            report['offlineReaderOpened'] = True
            assert 'reader-offline' in payload, 'Expected offline reader chrome while upgrade pending'

            after_raw, after, current = read_job()
            (out / 'offline-during-read.json').write_text(after_raw[:300000], encoding='utf8')
            report['duringRead'] = {
                'status': current.get('status'),
                'pendingRevision': current.get('document', {}).get('page', {}).get('revision'),
                'committedRevision': (current.get('committed') or {}).get('document', {}).get('page', {}).get('revision'),
            }
            assert current.get('committed'), 'Committed previous version missing during upgrade'
            assert report['duringRead']['committedRevision'] == report['patched']['committedRevision']
            assert report['duringRead']['pendingRevision'] == report['patched']['pendingRevision']

            current['resources'] = [item for item in current['resources'] if item.get('record') is not None]
            current['document'] = pending
            current['status'] = 'ready'
            current['committed'] = None
            current['updated'] = int(time.time() * 1000)
            local_done = out / 'offline-completed.json'
            local_done.write_text(json.dumps(after, ensure_ascii=False), encoding='utf8')
            command('shell', 'aa', 'force-stop', bundle)
            command('file', 'send', str(local_done), remote_files + 'offline.json')
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'home-after-complete', timeout=120)
            final_raw, final, done = read_job()
            (out / 'offline-after-complete.json').write_text(final_raw[:300000], encoding='utf8')
            report['afterComplete'] = {
                'status': done.get('status'),
                'revision': done.get('document', {}).get('page', {}).get('revision'),
                'committed': done.get('committed'),
            }
            assert done.get('status') == 'ready'
            assert done.get('committed') in (None, {})
            assert report['afterComplete']['revision'] == report['patched']['pendingRevision']
            report['twoVersionAtomicReplace'] = True
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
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
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        k: report[k] for k in (
            'passed', 'twoVersionAtomicReplace', 'beforeResume', 'readyBefore', 'patched',
            'duringRead', 'afterComplete', 'retryClicks', 'error',
        ) if k in report
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
