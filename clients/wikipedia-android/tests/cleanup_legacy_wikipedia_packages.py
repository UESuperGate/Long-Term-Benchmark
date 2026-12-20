"""Explicitly authorized cleanup of five proven, ended historical Wiki subjects."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import psutil

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
TARGETS = ['org.wikipedia.harmony.integration', 'org.wikipedia.harmony.integration.onboardingv3',
    'org.wikipedia.harmony.integration.onboardingv4', 'org.wikipedia.harmony.integration.placesv1',
    'org.wikipedia.harmony.integration.placesv3']
p = argparse.ArgumentParser()
p.add_argument('--provenance', type=Path, required=True)
p.add_argument('--evidence', type=Path, required=True)
a = p.parse_args()
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
shutil.copy2(__file__, out / 'test-source.py')
proof = json.loads(a.provenance.read_text(encoding='utf8'))
assert set(proof['targets']) == set(TARGETS) and proof['readOnly']
shutil.copy2(a.provenance, out / 'provenance-reference.json')
report = {'passed': False, 'authorization': 'Parent explicitly authorized these five historical subjects on 2026-12-17',
    'currentTask04AndAgentProbeExcluded': True, 'applicationDataInspected': False, 'packages': {}}
serial = '127.0.0.1:15555'

def binding(path):
    raw = path.read_bytes()
    match = re.search(r'["\']bundleName["\']\s*:\s*["\']([^"\']+)', raw.decode('utf8'))
    return match[1] if match else None, hashlib.sha256(raw).hexdigest()

def receipt_matches(path, digest):
    data = json.loads(path.read_text(encoding='utf8'))
    return bool(data.get('artifacts')) and any(isinstance(item, dict) and item.get('path', '').replace('\\', '/') == 'AppScope/app.json5'
        and item.get('sha256') == digest for item in (data.get('sources') or []))

for target in TARGETS:
    data = proof['targets'][target]
    found = None
    for project in data['projects']:
        config = Path(project['config']).resolve()
        if not config.is_relative_to(ROOT): continue
        name, digest = binding(config)
        if name != target or digest != project['sha256'] or not project.get('receipt'): continue
        if not receipt_matches(Path(project['receipt']), digest): continue
        for archived in data['archivedReceipts']:
            if archived['appScopeSha256'] != digest: continue
            archived_path = Path(archived['path']).resolve()
            if not archived_path.is_relative_to(ROOT / 'audits') or not receipt_matches(archived_path, digest): continue
            ended_path = archived_path.with_name('report.json')
            if not ended_path.exists(): continue
            ended = json.loads(ended_path.read_text(encoding='utf8'))
            if not isinstance(ended.get('passed'), bool) or ended.get('testStillRunning') is True: continue
            found = {'projectConfig': str(config), 'projectReceipt': project['receipt'], 'appScopeSha256': digest,
                     'archivedBuildReceipt': str(archived_path), 'endedRoundReport': str(ended_path), 'endedRoundPassed': ended['passed']}
            break
        if found: break
    report['packages'][target] = {'provenOwnedEndedSubject': found is not None, 'proof': found}

# Read-only host-process check. A current test naming one of these subjects
# prevents its cleanup; service processes and other projects are never stopped.
blockers = {target: [] for target in TARGETS}
for process in psutil.process_iter(['name', 'cmdline']):
    try:
        args = process.info['cmdline'] or []
        if process.pid == psutil.Process().pid or not process.info['name'].lower().startswith('python') or len(args) < 2: continue
        script = Path(args[1]).resolve()
        if not script.is_file() or not script.is_relative_to(ROOT / 'clients/wikipedia-android/tests'): continue
        if script.name in ['collect_legacy_package_provenance.py', Path(__file__).name]: continue
        subject = None
        if '--project' in args:
            candidate = Path(args[args.index('--project') + 1])
            if not candidate.is_absolute(): candidate = Path(process.cwd()) / candidate
            config = candidate / 'AppScope/app.json5'
            if config.exists(): subject = binding(config)[0]
        elif '--bundle' in args:
            subject = args[args.index('--bundle') + 1]
        else:
            text = script.read_text(encoding='utf8')
            for target in TARGETS:
                if re.search(r'["\']' + re.escape(target) + r'["\']', text): blockers[target].append({'pid': process.pid, 'script': str(script)})
        if subject in blockers: blockers[subject].append({'pid': process.pid, 'script': str(script)})
    except (OSError, psutil.Error, ValueError):
        continue
for target in TARGETS:
    report['packages'][target]['activeHostTestBlockers'] = blockers[target]

def command(*parts):
    if parts and parts[0] == 'shell': parts = ('shell', ' '.join(shlex.quote(part) for part in parts[1:]))
    result = subprocess.run([str(hdc_bin()), '-t', serial, *parts], capture_output=True,
        text=True, encoding='utf8', errors='replace', timeout=40)
    assert result.returncode == 0 and '[Fail]' not in result.stdout, 'HDC cleanup command failed'
    return result.stdout

def packages(name):
    raw = command('shell', 'bm', 'dump', '-a')
    assert 'error:' not in raw.lower()
    (out / (name + '-package-enumeration.txt')).write_text(raw, encoding='utf8')
    names = set(re.findall(r'\b[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z0-9_]+)+\b', raw))
    assert 20 <= len(names) <= 150, 'Installed-package enumeration was not recognized'
    return names

try:
    with lock_path('ltb-arkts-device-' + hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease, LOCK_EX)
        before = packages('before')
        report['packageCountBefore'] = len(before)
        for target in TARGETS:
            row = report['packages'][target]
            row['presentBefore'] = target in before
            if not row['provenOwnedEndedSubject'] or row['activeHostTestBlockers']:
                row['preserved'] = True
                continue
            if target in before:
                try: command('shell', 'aa', 'force-stop', target)
                except Exception as error: row['forceStopErrorType'] = type(error).__name__
                try: row['uninstallOutput'] = command('uninstall', target)
                except Exception as error: row['uninstallErrorType'] = type(error).__name__
            try:
                row['absenceVerified'] = target not in packages(target + '-after')
                row['uninstalled'] = row['presentBefore'] and row['absenceVerified']
            except Exception as error: row['absenceCheckErrorType'] = type(error).__name__
        after = packages('final')
        report['packageCountAfter'] = len(after)
        report['otherEnumeratedPackagesUnchanged'] = before - set(TARGETS) == after - set(TARGETS)
        report['passed'] = all(row.get('absenceVerified', False) for row in report['packages'].values()) and report['otherEnumeratedPackagesUnchanged']
except BaseException as error:
    report.update(errorType=type(error).__name__, error=str(error))
finally:
    (out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps({'passed': report['passed'], 'before': report.get('packageCountBefore'), 'after': report.get('packageCountAfter'),
    'targets': {target: {key: row.get(key) for key in ['provenOwnedEndedSubject', 'uninstalled', 'absenceVerified', 'preserved']} for target, row in report['packages'].items()}}))
raise SystemExit(0 if report['passed'] else 1)
