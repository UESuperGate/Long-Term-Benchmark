"""Bind an HTTP-only candidate to the complete built production runtime sources."""
import argparse
import hashlib
import json
import shutil
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
parser=argparse.ArgumentParser()
parser.add_argument('--project',type=Path,required=True)
parser.add_argument('--production-project',type=Path,required=True)
parser.add_argument('--service',type=Path,required=True)
args=parser.parse_args()
project,production,service=(value.resolve() for value in (args.project,args.production_project,args.service))
assert project.is_relative_to(ROOT/'_sources') and production.is_relative_to(ROOT/'_sources')
assert service.is_relative_to(ROOT/'audits')
assert not (project/'.benchmark-build-receipt.json').exists(), 'Bind only an unbuilt new candidate'
binding=json.loads((project/'integration-source-binding.json').read_text(encoding='utf8'))
assert binding['networkMockOnly'] and binding['queueClockSchedulerUnmodified']
source=production/'.benchmark-build-receipt.json'
receipt=json.loads(source.read_text(encoding='utf8'));assert receipt['passed']
protected=[]
for row in receipt['sources']:
    relative=row['path']
    if not relative.startswith('entry/src/main/ets/') or relative=='entry/src/main/ets/platform/WikiHttp.ets':continue
    assert hashlib.sha256((production/relative).read_bytes()).hexdigest()==row['sha256'], relative
    assert hashlib.sha256((project/relative).read_bytes()).hexdigest()==row['sha256'], relative
    protected.append({'path':relative,'sha256':row['sha256'],'matchesBuiltProductionSource':True})
assert len(protected)>90, 'Require the complete runtime, not selected scheduler components'
assert any(row['path'].endswith('/BackgroundWork.ts') for row in protected)
reference=service/'production-build-receipt.json'
assert not reference.exists(), 'Never change an existing natural test reference'
shutil.copy2(source,reference)
result={'networkMockOnly':True,'queueClockSchedulerUnmodified':True,
        'protectedRuntimeScope':'all entry/src/main/ets sources except WikiHttp transport binding',
        'productionReferenceReceiptSha256':hashlib.sha256(reference.read_bytes()).hexdigest(),
        'productionProject':str(production),'protectedFiles':protected}
target=project/'production-source-invariants.json'
assert not target.exists()
target.write_text(json.dumps(result,indent=2),encoding='utf8')
print(json.dumps({'protectedRuntimeFiles':len(protected),'networkMockOnly':True}))
