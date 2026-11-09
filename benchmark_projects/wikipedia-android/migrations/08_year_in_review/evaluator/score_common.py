from __future__ import annotations
import hashlib, json
from pathlib import Path
from typing import Any

def contains(actual: Any, expected: Any) -> bool:
    if isinstance(expected, dict): return isinstance(actual, dict) and all(k in actual and contains(actual[k], v) for k, v in expected.items())
    if isinstance(expected, list): return actual == expected
    if isinstance(expected, float) and isinstance(actual, (int, float)): return abs(float(actual) - expected) < 1e-9
    return actual == expected

def effects_match(actual: list[Any], expected: list[Any]) -> bool:
    remaining = list(actual)
    for item in expected:
        pos = next((i for i, candidate in enumerate(remaining) if contains(candidate, item)), None)
        if pos is None: return False
        remaining.pop(pos)
    return True

def score_case(case: dict[str, Any], episode: dict[str, Any]) -> dict[str, Any]:
    observed = episode.get('observed', {}); expected = case['expected']; structural = {k: v for k, v in expected.items() if k not in {'effects', 'absentEffects'}}
    names = [str(item.get('name', '')) for item in observed.get('effects', []) if isinstance(item, dict)]
    core = contains(observed, structural) and effects_match(observed.get('effects', []), expected.get('effects', [])) and all(token not in names for token in expected.get('absentEffects', []))
    state = observed.get('state', {}); given = episode.get('given', {}); invoked = episode.get('invokedProductionMethods', [])
    values = [episode.get('givenEstablished') is True, episode.get('commonEntryObserved') is True and episode.get('event', {}).get('name') in invoked, state.get('sessionId') == given.get('sessionId') and episode.get('storageReopened') is True]
    checks = [{'invariant': text, 'passed': values[i], 'evidence': {'before': episode.get('before', {}), 'after': episode.get('after', {})}} for i, text in enumerate(case['invariants'])]
    boundary = [{'check': 'canonical given/event reached adapter', 'passed': episode.get('given') == case['given'] and episode.get('event') == case['event']}, {'check': 'rendered production owner executed', 'passed': episode.get('transitionExecuted') is True and episode.get('earlyExit') is False}, {'check': 'production feature available', 'passed': observed.get('featureAvailable') is True}]
    passed = core and all(row['passed'] for row in checks + boundary)
    return {'caseId': case['caseId'], 'key': case['key'], 'traceDigest': case['traceDigest'], 'status': 'pass' if passed else 'fail', 'checkpoints': [{'label': 'before', 'state': episode.get('before', {})}, {'label': 'after', 'state': episode.get('after', {})}], 'observed': observed, 'invariantChecks': checks, 'runtimeBoundaryChecks': boundary}

def inventory(root: Path, suffixes: tuple[str, ...]) -> list[dict[str, Any]]:
    rows=[]
    for path in sorted(p for p in root.rglob('*') if p.is_file() and p.suffix in suffixes and 'build' not in p.parts):
        raw=path.read_bytes(); rows.append({'path': str(path.relative_to(root)), 'sha256': hashlib.sha256(raw).hexdigest(), 'bytes': len(raw)})
    return rows

source_inventory = inventory

def verified_compile_receipt(project: Path) -> dict[str, Any]:
    receipt_path=project/'.benchmark-build-receipt.json'
    if not receipt_path.is_file(): raise RuntimeError(f'compile receipt missing: {receipt_path}')
    receipt=json.loads(receipt_path.read_text())
    if receipt.get('passed') is not True or not receipt.get('command') or not receipt.get('artifacts'):
        raise RuntimeError(f'invalid compile receipt: {receipt_path}')
    for item in receipt['artifacts']:
        artifact_path=project/item['path']; raw=artifact_path.read_bytes()
        if len(raw)!=item['bytes'] or hashlib.sha256(raw).hexdigest()!=item['sha256']:
            raise RuntimeError(f'compile artifact no longer matches receipt: {artifact_path}')
    return receipt

def write_report(path: Path, task: str, platform: str, role: str, rows: list[dict[str, Any]], sources: list[dict[str, Any]], runtime: dict[str, Any], episodes: list[dict[str, Any]], compile_info: dict[str, Any]) -> None:
    summary={'total':len(rows),'pass':sum(r['status']=='pass' for r in rows),'fail':sum(r['status']=='fail' for r in rows),'notScored':sum(r['status']=='not_scored' for r in rows)}
    normalized=[]
    for source_row in rows:
        row=dict(source_row)
        row.setdefault('checkpoints', [{'label':'before','state':{}},{'label':'after','state':{}}])
        row['productionSources']=[dict(source) for source in sources]
        normalized.append(row)
    semantic={'passed':summary['pass'],'failed':summary['fail'],'notScored':summary['notScored'],'total':summary['total'],'cases':normalized}
    diagnostics={'sourceObserver':False,'adapter':'runtime_state_transition','transport':'ready' if summary['notScored']==0 else 'incomplete'}
    code_generation={'passed':None,'candidateRole':role,'changedProductionFiles':[]}
    report={'schemaVersion':3,'taskId':task,'platform':platform,'role':role,'observationMode':'runtime_state_transition','codeGeneration':code_generation,'compile':compile_info,'semantic':semantic,'diagnostics':diagnostics,'summary':summary,'runtime':runtime,'sources':sources,'cases':normalized}
    path.parent.mkdir(parents=True,exist_ok=True); path.write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
    path.with_name(path.stem+'.raw.json').write_text(json.dumps({'episodes':episodes},indent=2,ensure_ascii=False)+'\n')
