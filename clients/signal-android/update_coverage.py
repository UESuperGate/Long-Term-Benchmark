"""Regenerate provenance/coverage.json from inventory + unit-progress.json."""
import json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
HERE=Path(__file__).resolve().parent
PROV=HERE/'provenance'
INV=ROOT/'audits/full_client_inventory_20261210/signal-android'
caps=json.loads((INV/'capability-units.json').read_text(encoding='utf-8'))
# locate first-version inventory by commit prefix
first=None
for p in INV.iterdir():
  if p.is_dir() and (p/'inventory.json').exists():
    inv=json.loads((p/'inventory.json').read_text(encoding='utf-8'))
    if inv.get('commit','').startswith('556bcda58ae6'):
      first=inv; break
if first is None: raise SystemExit('first inventory missing')
base_ids={u['id'] for u in first['capabilityUnits']}
progress=json.loads((PROV/'unit-progress.json').read_text(encoding='utf-8'))
pu=progress.get('units') or {}
rows=[]
for unit in caps['units']:
  name=unit['id']; active=name in base_ids; ov=pu.get(name) or {}
  status=ov.get('status') or ('not_started' if active else 'later_version_only')
  if active and status=='later_version_only': raise SystemExit(name)
  if (not active) and status=='not_started': status='later_version_only'
  row={'id':name,'presentInFirstVersion':active,'status':status,'note':ov.get('note') or 'Retained in full migration scope; no completed shared-client implementation or regression claimed.','versions':unit['versions'],'firstVersionSourceFiles':[]}
  if ov.get('evidence'): row['evidence']=ov['evidence']
  rows.append(row)
full=sum(r['status']=='full' for r in rows); partial=sum(r['status']=='partial' for r in rows)
ns=sum(r['status']=='not_started' for r in rows); lo=sum(r['status']=='later_version_only' for r in rows)
report={'schemaVersion':2,'projectId':'signal-android','androidRef':first.get('ref'),'androidCommit':first.get('commit'),'androidTree':first.get('tree'),'androidVariant':'requires_explicit_variant_lock_before_build','harmonyCommit':None,'snapshotStatus':'implementation_in_progress' if (HERE/'harmony/AppScope/app.json5').is_file() else 'client_not_scaffolded','fullClientParity':False,'taskBindingsChanged':False,'agentResultStarted':False,'unitsAcrossVersions':len(rows),'unitsInFirstVersion':len(base_ids),'fullyMigratedUnits':full,'partiallyImplementedUnits':partial,'notStartedUnits':ns,'laterVersionOnlyUnits':lo,'unitProgressSource':'provenance/unit-progress.json','units':rows,'limitations':['Regenerated from inventory + unit-progress overrides.']}
(PROV/'coverage.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps({k:report[k] for k in report if k!='units'},ensure_ascii=False))
