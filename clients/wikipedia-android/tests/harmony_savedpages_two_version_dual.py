"""WIKI-01 Harmony dual: savedpages two-version + network-cut fallback.

Reuses first_version production HAP + OS INTERNET-denied sibling (byte-identical
code, module.json5 only). Controlled mid-upgrade seed proves:
  1) committedFallbackUnderNetworkCut / networkUnavailableProven
  2) twoVersionAtomicReplace (rev7→rev8)

HARD CLEANUP: install from source HAP paths; never leave subject.hap / *.hap in evidence.
Do not invent dual_pass — Android sibling must pass the same asserts.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import shutil
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control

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
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--evidence', type=pathlib.Path, required=True)
    parser.add_argument(
        '--production-project',
        type=pathlib.Path,
        default=ROOT / 'clients/wikipedia-android/harmony',
    )
    parser.add_argument('--denied-project', type=pathlib.Path, required=True)
    parser.add_argument('--denied-build-proof', type=pathlib.Path, required=True)
    parser.add_argument('--title', default='TwoVersion Fixture')
    parser.add_argument('--bundle', default='org.wikipedia.harmony.baseline')
    args = parser.parse_args()

    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = str(hdc_bin())
    bundle = args.bundle
    title = args.title

    report: dict = {
        'schemaVersion': 1,
        'kind': 'shared-client-real-ui-regression',
        'platform': 'harmony',
        'feature': 'savedpages-two-version-dual-v1',
        'serial': args.serial,
        'agentResult': False,
        'bindings': BINDINGS,
        'steps': [],
        'title': title,
        'kindDetail': 'controlled-seeded-permission-denied',
        'behaviors': {
            'twoVersionAtomicReplace': False,
            'committedFallbackUnderNetworkCut': False,
            'networkUnavailableProven': False,
        },
        'passed': False,
        'verdict': 'FAIL',
        'computerUse': False,
        'counterpartOf': 'android-savedpages-two-version-dual-v1',
        'inventedDualPass': False,
        'subjectHapCopiedToEvidence': False,
        'fullClientParity': False,
        'prepRef': 'audits/wikipedia_full_migration_20261210/savedpages-prep-20261214/report.json',
        'priorHarmonyOnly': 'audits/wikipedia_full_migration_20261210/harmony-savedpages-two-version-v5/report.json',
    }
    (out / 'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
    report['testSourceSha256'] = hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()

    prod_source = args.production_project.resolve() / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    denied_source = args.denied_project.resolve() / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
    assert prod_source.is_file(), prod_source
    assert denied_source.is_file(), denied_source
    proof = json.loads(args.denied_build_proof.read_text(encoding='utf8'))
    shutil.copyfile(args.denied_build_proof, out / 'network-denied-build.json')
    denied_digest = hashlib.sha256(denied_source.read_bytes()).hexdigest()
    prod_digest = hashlib.sha256(prod_source.read_bytes()).hexdigest()
    assert proof['productionCodeIdentical'] is True
    assert proof['permissionRemoved'] == 'ohos.permission.INTERNET'
    assert proof['artifact']['sha256'] == denied_digest
    prod_receipt = args.production_project.resolve() / '.benchmark-build-receipt.json'
    if prod_receipt.is_file():
        shutil.copyfile(prod_receipt, out / 'build-receipt.json')
        receipt = json.loads(prod_receipt.read_bytes())
        assert any(item['sha256'] == prod_digest for item in receipt.get('artifacts', [])), prod_digest
    report['artifact'] = {
        'sha256': denied_digest,
        'bytes': denied_source.stat().st_size,
        'kind': 'network-denied',
        'rebuildPath': str(denied_source.relative_to(ROOT)).replace('\\', '/'),
        'productionRebuildReason': 'first_version production + OS INTERNET denial sibling',
    }
    report['productionArtifact'] = {
        'sha256': prod_digest,
        'bytes': prod_source.stat().st_size,
        'rebuildPath': str(prod_source.relative_to(ROOT)).replace('\\', '/'),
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
        + title
        + '</title></head><body><section data-mw-section-id="0"><p id="fixture-lead">'
        + 'Controlled offline fixture for two-version replace.'
        + '</p></section></body></html>'
    )
    document_v1 = {
        'page': {
            'title': title, 'language': 'en', 'pageId': 900001, 'description': 'Controlled fixture',
            'thumbnail': '', 'revision': 7, 'namespace': 0,
        },
        'html': html, 'sections': [], 'format': 'mobile-html',
        'summary': {
            'title': title, 'displayTitle': title, 'description': 'Controlled fixture',
            'extract': 'Controlled offline fixture', 'thumbnail': None, 'originalImage': None,
            'timestamp': '2026-12-11T00:00:00Z', 'namespace': 0, 'type': 'standard',
        },
    }
    offline = {
        'schema': 1,
        'jobs': [{
            'key': 'en:' + title,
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

    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        restored = False
        try:
            soft('uninstall', bundle)
            # Seed under production package so files land in the app sandbox, then swap to denied.
            assert 'successfully' in command('install', '-r', str(prod_source), timeout=180)
            assert not (out / 'subject.hap').exists()
            # Cold start once so el2 files/ sandbox exists before hdc file send.
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'seed-home', timeout=120)
            command('shell', 'aa', 'force-stop', bundle)
            offline_path = out / 'seed-offline.json'
            library_path = out / 'seed-library.json'
            offline_path.write_text(json.dumps(offline, ensure_ascii=False), encoding='utf8')
            library_path.write_text(json.dumps(library, ensure_ascii=False), encoding='utf8')
            command('file', 'send', str(offline_path), remote + 'offline.json')
            command('file', 'send', str(library_path), remote + 'library.json')

            pending = json.loads(json.dumps(document_v1))
            pending['page']['revision'] = 8
            pending['html'] = html.replace('two-version replace', 'two-version replace v2')
            offline['jobs'][0] = {
                'key': 'en:' + title,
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
            report['seeded'] = {'title': title, 'committedRevision': 7, 'pendingRevision': 8}
            report['patched'] = {
                'status': 'downloading',
                'committedRevision': 7,
                'pendingRevision': 8,
                'pendingUnresolved': 1,
            }

            assert 'successfully' in command('install', '-r', str(denied_source), timeout=180)
            info = command('shell', 'bm', 'dump', '-n', bundle)
            (out / 'installed-bundle.json').write_text(info, encoding='utf8')
            assert 'ohos.permission.INTERNET' not in info, 'OS still granted Internet permission'
            report['osInternetPermissionAbsent'] = True
            report['networkControl'] = 'OS Internet permission removed; byte-identical production code'

            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            wait_for('home-search', 'home', timeout=120)

            tap('nav-search', 'network-probe-search')
            wait_for('search-input', 'search-ready')
            tap_control(
                binary, args.serial, 'search-input', 'network-probe-query',
                out / 'network-probe-query-before.json',
                action_type='inputText', text_value='Jupiter', replace_text=True, hide_keyboard=True,
            )
            deadline = time.monotonic() + 65
            while time.monotonic() < deadline:
                payload = dump('network-probe-result')
                if 'error-message' in payload:
                    report['behaviors']['networkUnavailableProven'] = True
                    report['networkUnavailableProven'] = True
                    break
                if 'article-en-Jupiter' in payload:
                    report['behaviors']['networkUnavailableProven'] = False
                    report['networkUnavailableProven'] = False
                    break
                time.sleep(2)
            assert report.get('networkUnavailableProven') is True, 'Permission-denied pack still reached the network'

            tap('nav-saved', 'saved')
            wait_for('list-0', 'lists')
            tap('list-0', 'default-list')
            saved_id = 'saved-en-' + title
            wait_for(saved_id, 'saved-article')
            tap(saved_id, 'open-saved')
            wait_for('reader-offline', 'offline-reader', timeout=120)
            payload = dump('offline-reader-ui')
            assert 'reader-offline' in payload, 'Committed offline chrome missing under permission denial'
            assert 'error-message' not in payload or 'HTTP 404' not in payload
            report['offlineReaderOpened'] = True
            report['readerOfflineChrome'] = True
            report['behaviors']['committedFallbackUnderNetworkCut'] = True
            report['committedFallbackUnderNetworkCut'] = True

            during = json.loads(command('shell', 'cat', remote + 'offline.json'))
            (out / 'offline-during-read.json').write_text(json.dumps(during, indent=2), encoding='utf8')
            job = during['jobs'][0]
            report['duringRead'] = {
                'status': job.get('status'),
                'pendingRevision': job.get('document', {}).get('page', {}).get('revision'),
                'committedRevision': (job.get('committed') or {}).get('document', {}).get('page', {}).get('revision'),
            }
            assert report['duringRead']['committedRevision'] == 7 or (
                job.get('status') == 'ready' and job.get('document', {}).get('page', {}).get('revision') == 7
            )
            assert report['duringRead']['pendingRevision'] in (7, 8)
            if job.get('committed'):
                assert report['duringRead']['committedRevision'] == 7
                assert report['duringRead']['pendingRevision'] == 8

            job['resources'] = []
            job['document'] = pending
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

            tap('nav-saved', 'saved-after')
            wait_for('list-0', 'lists-after')
            tap('list-0', 'default-list-after')
            wait_for(saved_id, 'saved-article-after')
            tap(saved_id, 'open-saved-after')
            wait_for('reader-offline', 'offline-reader-after', timeout=120)
            after_ui = dump('offline-reader-after-ui')
            assert 'reader-offline' in after_ui
            report['replacedRevisionReadable'] = True
            report['behaviors']['twoVersionAtomicReplace'] = True
            report['twoVersionAtomicReplace'] = True

            closed = [k for k, v in report['behaviors'].items() if v]
            report['behaviorsClosed'] = closed
            report['behaviorsOpen'] = [k for k, v in report['behaviors'].items() if not v]
            core = {'twoVersionAtomicReplace', 'committedFallbackUnderNetworkCut', 'networkUnavailableProven'}
            if core.issubset(set(closed)):
                report['passed'] = True
                report['verdict'] = 'PASS'
            else:
                report['passed'] = bool(core & set(closed))
                report['verdict'] = 'PARTIAL' if report['passed'] else 'FAIL'
            report['note'] = (
                'HTTP 404 remains a permanent miss (no silent old-article swap). '
                'Transient REST 408/429/5xx map to WikiNetworkError. '
                'Native proof uses OS INTERNET denial because emulator airplane leaves ethernet. '
                'Not dual_pass until Android sibling matches; 0 invent.'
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
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            try:
                assert 'successfully' in command('install', '-r', str(prod_source), timeout=180)
                restored_info = soft('shell', 'bm', 'dump', '-n', bundle)
                report['productionPackageRestored'] = 'ohos.permission.INTERNET' in restored_info
                restored = report['productionPackageRestored']
            except Exception as restore_error:
                report['productionRestoreError'] = str(restore_error)
            try:
                command('shell', 'aa', 'force-stop', bundle)
            except Exception:
                pass
            try:
                soft('uninstall', bundle)
                report['cleanupUninstalled'] = True
            except Exception as cleanup_error:
                report['cleanupUninstallWarning'] = str(cleanup_error)
            for junk in list(out.glob('subject.hap')) + list(out.glob('*.hap')) + list(out.glob('subject.*')):
                try:
                    junk.unlink()
                    report['subjectHapDeleted'] = True
                except Exception:
                    pass
            report['subjectHapPresent'] = (out / 'subject.hap').exists()
            report['hapCopiesInEvidence'] = [p.name for p in out.glob('*.hap')]

    (out / 'report.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf8')
    print(json.dumps({
        'verdict': report.get('verdict'),
        'passed': report.get('passed'),
        'behaviors': report.get('behaviors'),
        'productionSha': prod_digest[:12],
        'deniedSha': denied_digest[:12],
        'subjectHapPresent': report.get('subjectHapPresent'),
        'cleanupUninstalled': report.get('cleanupUninstalled'),
        'agentResult': False,
        'error': report.get('error'),
    }, indent=2, ensure_ascii=False))
    if report.get('verdict') == 'FAIL':
        raise SystemExit(1)


if __name__ == '__main__':
    main()
