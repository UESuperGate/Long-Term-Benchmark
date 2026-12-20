"""Read-only discovery of the five explicitly named historical Wiki subjects."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil

ROOT = Path(__file__).resolve().parents[3]
TARGETS = ['org.wikipedia.harmony.integration', 'org.wikipedia.harmony.integration.onboardingv3',
    'org.wikipedia.harmony.integration.onboardingv4', 'org.wikipedia.harmony.integration.placesv1',
    'org.wikipedia.harmony.integration.placesv3']
p = argparse.ArgumentParser()
p.add_argument('--evidence', type=Path, required=True)
a = p.parse_args()
out = a.evidence.resolve()
assert out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
shutil.copy2(__file__, out / 'test-source.py')
report = {'readOnly': True, 'deviceAccessed': False, 'packagesUninstalled': False,
          'targets': {name: {'projects': [], 'archivedReceipts': [], 'endedReports': [], 'testSources': []} for name in TARGETS}}
configs = []
for base in [ROOT / '_sources', ROOT / 'work']:
    for folder in base.glob('wikipedia*'):
        for config in [folder / 'AppScope/app.json5', folder / 'harmony/AppScope/app.json5']:
            if not config.is_file(): continue
            try:
                body = config.read_bytes()
                text = body.decode('utf8')
                match = re.search(r'["\']bundleName["\']\s*:\s*["\']([^"\']+)', text)
                if not match: continue
                bundle = match[1]
                configs.append((config, body, bundle))
                if bundle not in TARGETS: continue
                receipt = config.parent.parent / '.benchmark-build-receipt.json'
                row = {'config': str(config), 'sha256': hashlib.sha256(body).hexdigest(), 'receipt': str(receipt) if receipt.exists() else None}
                if receipt.exists():
                    data = json.loads(receipt.read_text(encoding='utf8'))
                    row['receiptBindsExactAppScope'] = any(isinstance(item,dict) and item.get('path','').replace('\\', '/') == 'AppScope/app.json5' and item.get('sha256') == row['sha256'] for item in (data.get('sources') or []))
                report['targets'][bundle]['projects'].append(row)
            except (OSError, ValueError, KeyError):
                continue

# Reconstructing only the bundle-name substitution allows an old archived SDK
# source digest to identify v3 even if a later v4 reused its preparation path.
candidate_inputs = {}
baseline = ROOT / 'clients/wikipedia-android/harmony/AppScope/app.json5'
configs.append((baseline, baseline.read_bytes(), 'org.wikipedia.harmony.baseline'))
for config, body, existing_bundle in configs:
    if existing_bundle not in TARGETS + ['org.wikipedia.harmony.baseline']: continue
    for target in TARGETS:
        transformed = body.replace(existing_bundle.encode(), target.encode())
        digest = hashlib.sha256(transformed).hexdigest()
        candidate_inputs.setdefault(digest, {'bundle': target, 'derivedFrom': str(config),
            'sourceSha256': hashlib.sha256(body).hexdigest(), 'bytes': transformed})

for area in (ROOT / 'audits').glob('wikipedia*'):
    if not area.is_dir(): continue
    for path in area.rglob('build-receipt.json'):
        try:
            data = json.loads(path.read_text(encoding='utf8'))
            if not isinstance(data,dict):continue
            for item in data.get('sources') or []:
                if not isinstance(item,dict):continue
                if item.get('path', '').replace('\\', '/') != 'AppScope/app.json5': continue
                candidate = candidate_inputs.get(item.get('sha256'))
                if candidate:
                    target = candidate['bundle']
                    stored = out / (target + '-' + item['sha256'][:12] + '.json5')
                    stored.write_bytes(candidate['bytes'])
                    report['targets'][target]['archivedReceipts'].append({'path': str(path), 'appScopeSha256': item['sha256'],
                        'derivedFrom': candidate['derivedFrom'], 'derivedFromSha256': candidate['sourceSha256'],
                        'reconstructedInput': str(stored), 'artifactCount': len(data.get('artifacts') or [])})
        except (OSError, ValueError): continue
    for path in area.rglob('test-source.py'):
        if any(part.startswith('legacy-package-provenance-') for part in path.parts):continue
        try: text = path.read_text(encoding='utf8')
        except (OSError, ValueError): continue
        for target in TARGETS:
            if re.search(r'["\']' + re.escape(target) + r'["\']', text):
                report['targets'][target]['testSources'].append(str(path))
    for path in area.rglob('report.json'):
        try: data = json.loads(path.read_text(encoding='utf8'))
        except (OSError, ValueError): continue
        if not isinstance(data,dict):continue
        # Report contents are never printed: old UI trees can contain unrelated
        # package icons. Only explicit subject fields identify an ended round.
        subject = data.get('bundle') or data.get('bundleName') or data.get('package')
        if subject in TARGETS and isinstance(data.get('passed'), bool) and data.get('testStillRunning') is not True:
            report['targets'][subject]['endedReports'].append({'path': str(path), 'passed': data['passed'],
                'verdict': data.get('verdict'), 'kind': data.get('kind')})

for target, evidence in report['targets'].items():
    for receipt in evidence['archivedReceipts']:
        path=Path(receipt['path']).with_name('report.json')
        if not path.exists() or any(row['path']==str(path) for row in evidence['endedReports']):continue
        try:data=json.loads(path.read_text(encoding='utf8'))
        except (OSError,ValueError):continue
        if isinstance(data,dict) and isinstance(data.get('passed'),bool) and data.get('testStillRunning') is not True:
            evidence['endedReports'].append({'path':str(path),'passed':data['passed'],
                'subjectBoundByArchivedBuildSourceDigest':True,'kind':data.get('kind')})

(out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps({name: {key: len(value) for key, value in data.items()} for name, data in report['targets'].items()}))
