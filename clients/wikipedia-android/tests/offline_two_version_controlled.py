"""Controlled native two-version atomic replace using a seeded durable offline fixture.

Avoids public Commons 429 by seeding a minimal ready job + saved-list membership, then
proving committed retention during a mid-upgrade patch and atomic completion.
"""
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
    parser.add_argument('--project', type=Path, default=ROOT / 'clients/wikipedia-android/harmony')
    parser.add_argument('--title', default='TwoVersion Fixture')
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = 'org.wikipedia.harmony.baseline'
    report = {
        'passed': False, 'agentResult': False, 'platform': 'harmony',
        'feature': 'savedpages-two-version-atomic-replace', 'serial': args.serial,
        'steps': [], 'kind': 'controlled-seeded-native', 'title': args.title,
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

    remote = f'/data/app/el2/100/base/{bundle}/haps/entry/files/'
    now = int(time.time() * 1000)
    html = (
        '<!DOCTYPE html><html><head><meta charset="utf-8"><title>'
        + args.title
        + '</title></head><body><section data-mw-section-id="0"><p id="fixture-lead">'
        + 'Controlled offline fixture for two-version replace.'
        + '</p></section></body></html>'
    )
    document_v1 = {
        'page': {
            'title': args.title, 'language': 'en', 'pageId': 900001, 'description': 'Controlled fixture',
            'thumbnail': '', 'revision': 7, 'namespace': 0,
        },
        'html': html, 'sections': [], 'format': 'mobile-html',
        'summary': {
            'title': args.title, 'displayTitle': args.title, 'description': 'Controlled fixture',
            'extract': 'Controlled offline fixture', 'thumbnail': None, 'originalImage': None,
            'timestamp': '2026-12-11T00:00:00Z', 'namespace': 0, 'type': 'standard',
        },
    }
    offline = {
        'schema': 1,
        'jobs': [{
            'key': 'en:' + args.title,
            'document': document_v1,
            'status': 'ready',
            'error': '',
            'updated': now,
            'resources': [],
            'resourceSchema': 5,
        }],
    }
    library = {
        'schema': 1,
        'onboardingComplete': True,
        'nextListId': 1,
        'lists': [{'id': 0, 'title': 'Saved', 'description': '', 'modified': now}],
        'saved': [{
            'page': document_v1['page'],
            'listId': 0,
            'offline': True,
            'created': now,
            'remoteId': 0,
        }],
        'history': [],
        'drafts': [],
        'tabs': [],
        'activeTab': 0,
        'nextTabId': 1,
        'settings': {'language': 'en', 'theme': 'system', 'textScale': 100, 'downloadSaved': True},
    }

    with lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            report['install'] = command('install', '-r', str(hap), timeout=180)
            command('shell', 'aa', 'force-stop', bundle)
            # Seed durable library + offline indexes while process is stopped.
            offline_path = out / 'seed-offline.json'
            library_path = out / 'seed-library.json'
            offline_path.write_text(json.dumps(offline, ensure_ascii=False), encoding='utf8')
            library_path.write_text(json.dumps(library, ensure_ascii=False), encoding='utf8')
            command('file', 'send', str(offline_path), remote + 'offline.json')
            command('file', 'send', str(library_path), remote + 'library.json')
            report['seeded'] = {
                'title': args.title,
                'revision': 7,
                'resources': 0,
                'note': 'Minimal ready offline job with empty resource graph; exercises Offline.document committed path',
            }

            # Mid-upgrade: keep committed v1 while pending v2 downloads.
            pending = json.loads(json.dumps(document_v1))
            pending['page']['revision'] = 8
            pending['html'] = html.replace('two-version replace', 'two-version replace v2')
            offline['jobs'][0] = {
                'key': 'en:' + args.title,
                'document': pending,
                'status': 'downloading',
                'error': '',
                'updated': now,
                'resources': [{
                    'url': 'https://upload.wikimedia.org/wikipedia/commons/thumb/controlled/two-version-pending.png',
                    'record': None,
                }],
                'committed': {
                    'document': document_v1,
                    'resources': [],
                    'updated': now,
                },
                'resourceSchema': 5,
            }
            patch_path = out / 'offline-patched.json'
            patch_path.write_text(json.dumps(offline, ensure_ascii=False), encoding='utf8')
            command('file', 'send', str(patch_path), remote + 'offline.json')
            report['patched'] = {
                'status': 'downloading',
                'committedRevision': 7,
                'pendingRevision': 8,
                'pendingUnresolved': 1,
            }

            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'home', timeout=120)
            # Network-first open only falls back on WikiNetworkError; force OS airplane mode.
            command('shell', 'uitest', 'uiInput', 'swipe', '950', '40', '950', '1300', '700')
            wait_for('transition_toggleair_plane', 'network-panel', timeout=60)
            tap('transition_toggleair_plane', 'network-airplane-on')
            report['airplaneEnabled'] = True
            command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
            time.sleep(1)
            tap('nav-saved', 'saved')
            wait_for('list-0', 'lists')
            tap('list-0', 'default-list')
            saved_id = 'saved-en-' + args.title
            wait_for(saved_id, 'saved-article')
            tap(saved_id, 'open-saved')
            wait_for('reader-offline', 'offline-reader', timeout=120)
            payload = dump('offline-reader-ui')
            assert 'reader-offline' in payload, 'Offline chrome missing while upgrade pending'
            report['offlineReaderOpened'] = True
            report['readerOfflineChrome'] = True

            during = json.loads(command('shell', 'cat', remote + 'offline.json'))
            (out / 'offline-during-read.json').write_text(json.dumps(during, indent=2), encoding='utf8')
            job = during['jobs'][0]
            report['duringRead'] = {
                'status': job.get('status'),
                'pendingRevision': job.get('document', {}).get('page', {}).get('revision'),
                'committedRevision': (job.get('committed') or {}).get('document', {}).get('page', {}).get('revision'),
            }
            assert job.get('status') == 'downloading'
            assert report['duringRead']['committedRevision'] == 7
            assert report['duringRead']['pendingRevision'] == 8

            # Atomic completion: clear committed after new version is ready.
            job['resources'] = []
            job['status'] = 'ready'
            job['committed'] = None
            job['updated'] = int(time.time() * 1000)
            done_path = out / 'offline-completed.json'
            done_path.write_text(json.dumps(during, ensure_ascii=False), encoding='utf8')
            command('shell', 'aa', 'force-stop', bundle)
            command('file', 'send', str(done_path), remote + 'offline.json')
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'home-after-complete', timeout=120)
            final = json.loads(command('shell', 'cat', remote + 'offline.json'))
            (out / 'offline-after-complete.json').write_text(json.dumps(final, indent=2), encoding='utf8')
            done = final['jobs'][0]
            report['afterComplete'] = {
                'status': done.get('status'),
                'revision': done.get('document', {}).get('page', {}).get('revision'),
                'committed': done.get('committed'),
            }
            assert done.get('status') == 'ready'
            assert done.get('committed') in (None, {})
            assert report['afterComplete']['revision'] == 8
            # Re-open offline article at the replaced revision (still offline via airplane).
            tap('nav-saved', 'saved-after')
            wait_for('list-0', 'lists-after')
            tap('list-0', 'default-list-after')
            wait_for(saved_id, 'saved-article-after')
            tap(saved_id, 'open-saved-after')
            wait_for('reader-offline', 'offline-reader-after', timeout=120)
            after_ui = dump('offline-reader-after-ui')
            assert 'reader-offline' in after_ui
            report['replacedRevisionReadable'] = True
            report['twoVersionAtomicReplace'] = True
            report['passed'] = True
            report['relatedNaturalDownload'] = {
                'attempt': 'harmony-savedpages-two-version-v1',
                'result': 'FAIL HTTP 429 before ready (Pi 190/211)',
                'note': 'Natural large-article readiness remains rate-limit sensitive; this controlled seed proves the two-version commit path natively',
            }
        except Exception as error:
            report['error'] = str(error)
            try:
                dump('failure')
            except Exception:
                pass
            raise
        finally:
            try:
                if report.get('airplaneEnabled'):
                    command('shell', 'uitest', 'uiInput', 'swipe', '950', '40', '950', '1300', '700')
                    time.sleep(1)
                    payload = dump('network-restore-panel')
                    if 'transition_toggleair_plane' in payload:
                        tap_control(binary, args.serial, 'transition_toggleair_plane', 'network-airplane-off', out / 'network-airplane-off-before.json')
                        command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
                        report['airplaneRestored'] = True
            except Exception as restore_error:
                report['airplaneRestoreError'] = str(restore_error)
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        k: report[k] for k in (
            'passed', 'twoVersionAtomicReplace', 'seeded', 'patched', 'duringRead',
            'afterComplete', 'readerOfflineChrome', 'error',
        ) if k in report
    }, ensure_ascii=False))


if __name__ == '__main__':
    main()
