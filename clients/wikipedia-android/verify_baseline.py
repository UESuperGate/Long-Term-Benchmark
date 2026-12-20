"""Verify and archive the limited shared-client milestone, never full-app parity."""
from __future__ import annotations
import hashlib
import json
import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CLIENT = Path(__file__).resolve().parent
OUT = ROOT / 'audits/wikipedia_shared_baseline_20261210'
LOGS = ROOT.parent / 'runtime_logs'

def read(path): return json.loads(path.read_text(encoding='utf-8'))
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def write(path, value): path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

def main():
    expected = '6a085362ecf74ff69a3abf689038ba2882976c07'
    upstream = ROOT / '_sources/wikipedia-baseline-50566'
    assert subprocess.check_output(['git', '-C', str(upstream), 'rev-parse', 'HEAD'], text=True).strip() == expected
    assert not subprocess.check_output(['git', '-C', str(upstream), 'diff', '--name-only', 'HEAD'], text=True).strip(), 'Upstream product source was modified'
    android = read(OUT / 'android-ui-complete/report.json')
    harmony = read(OUT / 'harmony-ui-final/report.json')
    assert android['passed'] is True and harmony['passed'] is True, 'Both final native regressions must pass'
    assert android.get('freshTestData') and harmony.get('freshTestData'), 'Final runs must start with empty test data'
    assert harmony.get('nativeWebCompletion'), 'A Web container alone does not prove article rendering'
    apk = upstream / 'app/build/outputs/apk/prod/debug/app-prod-debug.apk'
    hap = CLIENT / 'harmony/entry/build/default/outputs/default/entry-default-unsigned.hap'
    for path, report in [(apk, android), (hap, harmony)]:
        assert sha(path) == report['artifact']['sha256'] and path.stat().st_size == report['artifact']['bytes'], 'Tested artifact does not match build'
    receipt = read(CLIENT / 'harmony/.benchmark-build-receipt.json')
    assert receipt['passed'] and receipt['artifacts'][0]['sha256'] == harmony['artifact']['sha256']
    tap = (LOGS / 'wikipedia-shared-core-tests.tap').read_text(encoding='utf-8-sig')
    tests = int(re.search(r'^# tests (\d+)$', tap, re.M)[1])
    assert tests > 0 and re.search(r'^# fail 0$', tap, re.M), 'Core tests did not pass'
    coverage = read(CLIENT / 'provenance/coverage.json')
    assert len(coverage['units']) == 67 and sum(x['presentInFirstVersion'] for x in coverage['units']) == 66
    assert sum(len(x['firstVersionSourceFiles']) for x in coverage['units']) == 887
    assert not coverage['fullClientParity'] and coverage['fullyMigratedUnits'] == 0
    source_manifest = []
    for path in sorted((CLIENT / 'harmony').rglob('*')):
        if not path.is_file() or any(part in ('build', '.hvigor', 'node_modules', 'oh_modules') for part in path.relative_to(CLIENT / 'harmony').parts): continue
        if path.name.startswith('.') or path.name == 'local.properties': continue
        source_manifest.append({'path': path.relative_to(ROOT).as_posix(), 'sha256': sha(path), 'bytes': path.stat().st_size})
    for name in ['core.test.cjs', 'device_regression.py', 'android_device_regression.py']:
        path = CLIENT / 'tests' / name
        source_manifest.append({'path': path.relative_to(ROOT).as_posix(), 'sha256': sha(path), 'bytes': path.stat().st_size})
    write(OUT / 'source-manifest.json', source_manifest)
    build_logs = []
    for original, published in [('wikipedia-full-android-build-retry.log', 'android-build.txt'), ('wikipedia-shared-harmony-build-final.log', 'harmony-build.txt'), ('wikipedia-shared-core-tests.tap', 'core-tests.tap')]:
        source = LOGS / original; target = OUT / published; shutil.copyfile(source, target)
        build_logs.append({'path': published, 'sha256': sha(target), 'bytes': target.stat().st_size})
    assert 'BUILD SUCCESSFUL' in (OUT / 'android-build.txt').read_text(encoding='utf-8-sig')
    assert 'BUILD SUCCESSFUL' in (OUT / 'harmony-build.txt').read_text(encoding='utf-8-sig')
    result = {'schemaVersion': 1, 'date': '2026-12-10', 'milestone': 'shared-client-foundation',
              'milestoneVerified': True, 'requestedFullMigrationComplete': False, 'fullClientParity': False,
              'androidCommit': expected, 'androidVariant': 'prodDebug', 'androidSourceModified': False,
              'harmonySnapshotPublished': False, 'variantClosureComplete': False,
              'builds': {'android': android['artifact'], 'harmony': harmony['artifact']},
              'coreTests': {'passed': tests, 'failed': 0, 'kind': 'client-domain-and-protocol-tests-not-benchmark-scores'},
              'nativeRegressions': {'android': 'android-ui-complete/report.json', 'harmony': 'harmony-ui-final/report.json'},
              'sharedVerifiedScope': ['custom-reading-list-create', 'reading-list-persistence-after-process-restart', 'live-search', 'live-article-rendering', 'save-article-and-persist-after-process-restart'],
              'harmonyAdditionalScope': ['settings-persistence', 'invalid-language-rejection', 'history-persistence'],
              'coverage': {'allVersionUnits': 67, 'firstVersionUnits': 66, 'partiallyImplemented': 18, 'notStartedInFirstVersion': 48, 'laterVersionOnly': 1, 'fullyMigrated': 0},
              'limitations': ['Reader uses action=parse, not full upstream mobile-html bridge.', 'Only article text is cached; full offline resources/queue/sync remain incomplete.', 'Authenticated login/edit/watch behavior has protocol tests, not complete dual-device account regression.', 'No later-version snapshots or task-adapter rebinding have been performed.'],
              'buildLogs': build_logs, 'sourceManifestSha256': sha(OUT / 'source-manifest.json'),
              'existingAcceptedTaskCount': read(ROOT / 'accepted_tasks.json')['totals']['acceptedTasks'],
              'existingTaskCalibrationChanged': False, 'agentResultStarted': False}
    write(OUT / 'verification.json', result)
    evidence = [{'path': p.relative_to(OUT).as_posix(), 'sha256': sha(p), 'bytes': p.stat().st_size}
                for p in sorted(OUT.rglob('*')) if p.is_file() and p.name != 'evidence-manifest.json']
    write(OUT / 'evidence-manifest.json', evidence)
    print(json.dumps(result, ensure_ascii=False, indent=2))

if __name__ == '__main__': main()
