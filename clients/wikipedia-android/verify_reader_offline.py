"""Freeze reproducible reader/offline evidence without claiming full-app parity."""
from __future__ import annotations
import hashlib, json, re, shutil, subprocess
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
CLIENT = Path(__file__).resolve().parent
OUT = ROOT / 'audits/wikipedia_reader_offline_20261210'
LOGS = ROOT.parent / 'runtime_logs'
def read(p): return json.loads(p.read_text('utf8'))
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def write(p, data): p.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', 'utf8')

def main():
    upstream = ROOT / '_sources/wikipedia-baseline-50566'
    commit = subprocess.check_output(['git', '-C', str(upstream), 'rev-parse', 'HEAD'], text=True).strip()
    assert commit == '6a085362ecf74ff69a3abf689038ba2882976c07'
    assert not subprocess.check_output(['git', '-C', str(upstream), 'diff', '--name-only', 'HEAD'], text=True).strip()
    locations = {'androidUi': 'android-ui-v1/report.json', 'androidOffline': 'android-offline-v4/report.json',
                 'harmonyOffline': 'harmony-offline-final/report.json', 'harmonyPermissionDenied': 'harmony-permission-denied/report.json'}
    reports = {name: read(OUT / path) for name, path in locations.items()}
    assert all(r['passed'] and r['agentResult'] is False for r in reports.values())
    assert reports['androidOffline']['initialNetworkSettings'] == reports['androidOffline']['restoredNetworkSettings']
    assert reports['harmonyPermissionDenied']['networkUnavailableProven'] and reports['harmonyPermissionDenied']['productionPackageRestored']
    assert reports['harmonyOffline']['freshTestData'] and reports['harmonyOffline']['nativeResources']['allHashesVerified']
    denied = read(OUT / 'network-denied-build.json')
    assert denied['productionCodeIdentical'] and denied['differences'] == ['entry/src/main/module.json5']
    for row in denied['sourceFiles']:
        assert sha(CLIENT / 'harmony' / row['path']) == row['sha256'], 'Permission test used older production source: ' + row['path']
    artifacts = {
        'android': (upstream / 'app/build/outputs/apk/prod/debug/app-prod-debug.apk', reports['androidOffline']),
        'harmony': (CLIENT / 'harmony/entry/build/default/outputs/default/entry-default-unsigned.hap', reports['harmonyOffline']),
        'harmonyPermissionDenied': (ROOT / '_sources/wikipedia-reader-network-denied/entry/build/default/outputs/default/entry-default-unsigned.hap', reports['harmonyPermissionDenied'])}
    built = {}
    for name, (path, report) in artifacts.items():
        assert sha(path) == report['artifact']['sha256'] and path.stat().st_size == report['artifact']['bytes']
        built[name] = {'path': path.relative_to(ROOT).as_posix(), **report['artifact']}
    counts = {}
    for name in ['core-tests.tap', 'offline-tests.tap']:
        text = (OUT / name).read_text('utf-8-sig'); count = int(re.search(r'^# tests (\d+)$', text, re.M)[1])
        assert re.search(r'^# fail 0$', text, re.M) and count > 0; counts[name] = count
    for original, published in [('wikipedia-reader-build-final.log', 'harmony-build.txt'), ('wikipedia-reader-android-build.log', 'android-build.txt'), ('wikipedia-reader-denied-build-final.log', 'permission-denied-build.txt')]:
        shutil.copyfile(LOGS / original, OUT / published)
        assert 'BUILD SUCCESSFUL' in (OUT / published).read_text('utf-8-sig')
    sources = []; excluded = {'build', '.hvigor', 'node_modules', 'oh_modules', '__pycache__'}
    for path in sorted(CLIENT.rglob('*')):
        rel = path.relative_to(CLIENT)
        if not path.is_file() or any(part in excluded for part in rel.parts) or path.name.startswith('.') or path.name == 'local.properties': continue
        if path.suffix not in {'.ts', '.ets', '.py', '.cjs', '.json', '.json5', '.md', '.svg'} and path.name != 'COPYING': continue
        dest = OUT / 'source-snapshot' / rel; dest.parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(path, dest)
        sources.append({'path': path.relative_to(ROOT).as_posix(), 'snapshot': dest.relative_to(OUT).as_posix(), 'sha256': sha(path), 'bytes': path.stat().st_size})
    write(OUT / 'source-manifest.json', sources)
    coverage = read(CLIENT / 'provenance/coverage.json')
    assert coverage['fullyMigratedUnits'] == 0 and len(coverage['units']) == 67
    result = {'schemaVersion': 1, 'date': '2026-12-10', 'milestone': 'mobile-html-and-durable-resource-pipeline',
              'milestoneVerified': True, 'requestedFullMigrationComplete': False, 'completeReaderVerified': False,
              'fullClientParity': False, 'agentResultStarted': False, 'taskBindingsChanged': False,
              'androidCommit': commit, 'androidSourceModified': False, 'androidVariant': 'prodDebug',
              'builds': built, 'hostTests': counts, 'nativeReports': locations,
              'androidResources': reports['androidOffline']['nativeResources'],
              'harmonyResources': reports['harmonyOffline']['nativeResources'],
              'networkBoundary': {'android': 'airplane mode plus Wi-Fi/mobile data disabled; original state restored',
                 'harmony': 'byte-identical product code in INTERNET-permission-denied packaging; real HTTP permission denial observed; normal package restored',
                 'harmonyProductionPhysicalDisconnectVerified': False},
              'verifiedCommonScope': ['native reader renders article', 'saved resources persist across process restart', 'reader works when network access is unavailable', 'native find-in-page returns matches'],
              'coverage': {'partiallyImplemented': coverage['partiallyImplementedUnits'], 'fullyMigrated': 0, 'firstVersionUnits': 66, 'allVersionUnits': 67},
              'limitations': ['Different representative articles were used (Android Earth; Harmony Ada Lovelace); no identical-corpus parity claim.',
                 'Static HTML/CSS resource graph does not cover all dynamic JavaScript/media dependencies.',
                 'Full summary/media-list/gallery/reference/footer behavior and OS background scheduling remain incomplete.',
                 'Cancellation, corruption, quota and shared-resource cleanup have host-domain tests; complete native fault matrix remains pending.',
                 'No later-version snapshots, full variant closure, task rebinding, four-way recalibration or agent_result.'],
              'sourceManifestSha256': sha(OUT / 'source-manifest.json'), 'acceptedTasks': read(ROOT / 'accepted_tasks.json')['totals']['acceptedTasks']}
    write(OUT / 'verification.json', result)
    write(OUT / 'evidence-manifest.json', [{'path': p.relative_to(OUT).as_posix(), 'sha256': sha(p), 'bytes': p.stat().st_size} for p in sorted(OUT.rglob('*')) if p.is_file() and p.name != 'evidence-manifest.json'])
    print(json.dumps({k: v for k, v in result.items() if k not in ['limitations', 'builds']}, ensure_ascii=False))

if __name__ == '__main__': main()
