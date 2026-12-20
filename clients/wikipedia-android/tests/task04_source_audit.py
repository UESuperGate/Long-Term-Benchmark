"""Freeze exact task 04 source contracts without claiming native role acceptance."""
import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
TASK = ROOT / 'benchmark_projects/wikipedia-android/tasks/04_reading_lists'
OUT = ROOT / 'audits/wikipedia_full_migration_20261210/task04-source-contract-20261216-v1'
SOURCE = ROOT / '_sources/wikipedia-baseline-50566'


def main():
    OUT.mkdir(parents=True, exist_ok=False)
    task = json.loads((TASK / 'task.json').read_text(encoding='utf8'))
    paths = list(task['evidence']['productionPaths']) + [
        'app/src/main/java/org/wikipedia/readinglist/sync/ReadingListSyncAdapter.kt']
    roles = {}
    for role in ['base', 'final']:
        commit = task['android'][role + 'Commit']
        files = []
        for path in paths:
            result = subprocess.run(['git', '-C', str(SOURCE), 'show', commit + ':' + path], capture_output=True)
            entry = {'path': path, 'present': result.returncode == 0}
            if result.returncode == 0:
                target = OUT / role / path
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(result.stdout)
                entry['sha256'] = hashlib.sha256(result.stdout).hexdigest()
            files.append(entry)
        roles[role] = {'commit': commit, 'ref': task['android'][role + 'Ref'], 'files': files}
    cases = [{'checkpointId': cp['checkpointId'], 'caseId': case,
              'roles': {platform + '_' + role: 'pending_exact_native_evidence'
                        for platform in ['android', 'harmony'] for role in ['base', 'final']}}
             for cp in task['checkpoints'] for case in cp['caseIds']]
    report = {'kind': 'source-contract-only', 'taskId': task['taskId'], 'roles': roles,
              'cases': cases, 'caseCount': len(cases), 'nativeObservationsRequired': len(cases) * 4,
              'taskBindingsChanged': False, 'agentResultStarted': False, 'fullClientParity': False,
              'notes': ['First-version ReadingLists mock passes are not task04 four-way acceptance.',
                        'Source absence is a recorded version fact, not an observed base test failure.']}
    (OUT / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
    print(json.dumps({'cases': len(cases), 'nativeObservationsRequired': len(cases) * 4, 'output': str(OUT)}))


if __name__ == '__main__':
    main()
