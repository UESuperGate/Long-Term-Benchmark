"""Bind reviewed external-service boundaries to every accepted contract case.

This is an inventory/decision artifact, not device evidence or agent_result.
Fail on missing/duplicate tasks, checkpoints, cases or policy decisions.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'audits/mock_boundaries_20261215'


def read(path):
    file = ROOT / path
    raw = file.read_bytes()
    parsed = yaml.safe_load(raw.decode('utf-8-sig')) if file.suffix == '.yaml' else json.loads(raw)
    return parsed, {'path': path, 'sha256': hashlib.sha256(raw).hexdigest()}


def main():
    registry, registry_binding = read('accepted_tasks.json')
    decisions, decision_binding = read('docs/mock-boundary-decisions.json')
    matrix, matrix_binding = read('audits/full_client_inventory_20261210/task-upgrade-matrix.json')
    versions = {(t['projectId'], t['taskId']): t for t in matrix['tasks']}
    keys = {t['projectId'] + '/' + t['taskId'] for t in registry['tasks']}
    assert keys == set(decisions['rules']), 'Missing or orphan boundary decision'
    rows = []
    for task in registry['tasks']:
        key = task['projectId'] + '/' + task['taskId']
        contract, contract_binding = read(task['contractPath'])
        metadata, metadata_binding = read(task['metadataPath'])
        checkpoints = metadata.get('checkpoints') or contract.get('checkpoints')
        assert checkpoints, key
        cp_cases = {}
        case_cp = {}
        for cp in checkpoints:
            cp_id = cp.get('checkpointId', cp.get('id'))
            ids = cp.get('caseIds', cp.get('case_ids', []))
            assert cp_id and ids and cp_id not in cp_cases, (key, cp)
            cp_cases[cp_id] = ids
            for cid in ids:
                assert cid not in case_cp, (key, cid, 'multiple checkpoints')
                case_cp[cid] = cp_id
        cases = []
        for case in contract['cases']:
            cid = case.get('caseId', case.get('id'))
            assert cid in case_cp, (key, cid, 'unmapped')
            if case.get('checkpointId'):
                assert case['checkpointId'] == case_cp[cid], (key, cid, 'checkpoint mismatch')
            cases.append({'caseId': cid, 'checkpointId': case_cp[cid],
                          'contractCaseSha256': hashlib.sha256(json.dumps(case, sort_keys=True, ensure_ascii=False, separators=(',', ':')).encode()).hexdigest(),
                          'title': case.get('title', case.get('key', cid)),
                          'event': case.get('event', case.get('action', case.get('steps'))),
                          'upstreamEvidence': case.get('evidence', {}),
                          'boundaryDecision': key,
                          'migrationValidation': 'pending_native_shared_client_evidence'})
        assert len(cases) == len({c['caseId'] for c in cases}) == task['testcaseCount'], key
        assert set(case_cp) == {c['caseId'] for c in cases}, key
        assert len(cp_cases) == task['checkpointCount'], key
        assert {c['checkpointId']: c['testcaseCount'] for c in task['checkpoints']} == {k:len(v) for k,v in cp_cases.items()}, key
        version = versions[(task['projectId'],task['taskId'])]
        rows.append({'projectId':task['projectId'], 'taskId':task['taskId'],
                     'baseRef':version['baseRef'], 'baseCommit':version['baseCommit'],
                     'finalRef':version['finalRef'], 'finalCommit':version['finalCommit'],
                     'taskRelatedUnits':version.get('taskRelatedUnits',[]),
                     'inputs':[contract_binding,metadata_binding],
                     'contractBoundaryReview':'reviewed',
                     'productionPathAudit':'pending_at_shared_client_integration',
                     'decision':decisions['rules'][key],
                     'checkpoints':cp_cases, 'cases':cases})
    totals={'tasks':len(rows),'checkpoints':sum(len(r['checkpoints']) for r in rows),
            'testcases':sum(len(r['cases']) for r in rows)}
    assert totals == {'tasks':38,'checkpoints':122,'testcases':544},totals
    report={'schemaVersion':1,'date':'2026-12-15','agentResult':False,
            'historicalAcceptanceChanged':False,'taskBindingsChanged':False,'fullClientParity':False,
            'scope':'All accepted task contracts and version inventory reviewed for external Mock boundaries; no new native or runtime acceptance claimed',
            'inputs':[registry_binding,decision_binding,matrix_binding],
            'totals':totals,'mappingValidationPassed':True,'tasks':rows}
    OUT.mkdir(exist_ok=True)
    (OUT/'task-boundaries.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    lines=['# 38 项任务 Mock 边界核对（2026-12-15）','',
           '已核对全部 canonical 契约、checkpoint/case 归属及 base/final 版本底账；38 项 / 122 checkpoints / 544 testcases 一一映射，输入与每个用例均记录摘要。',
           '这是契约层边界审查，不代表已逐一验证共享客户端生产装配、服务实现或原生回归。后续集成仍须核对实际调用路径，不能将允许 Mock 的服务扩大到客户端逻辑。历史接纳状态不变，agent_result 未启动。','',
           '明细：[task-boundaries.json](task-boundaries.json)。可编辑决策源：[mock-boundary-decisions.json](../../docs/mock-boundary-decisions.json)。再生成：`python scripts/audit_task_mock_boundaries.py`。','',
           '| 任务 | CP / cases | 可 Mock 的服务 | 必须真实执行 | 独立核验 |','|---|---:|---|---|---|']
    for row in rows:
        dec=row['decision']; path=row['inputs'][0]['path']
        lines.append(f"| [{row['projectId']}/{row['taskId']}](../../{path}) | {len(row['checkpoints'])} / {len(row['cases'])} | {dec['mock']} | {dec['real']} | {dec['proof']} |")
    lines += ['', '## 接续实施', '',
              '1. 优先复用 Wikipedia 已有 Mock，并补真实客户端 History/YIR 数据语义、ReadingLists 冲突/离线/切号和剩余文件回归。',
              '2. 新建或扩展服务前，按对应任务决策锁定服务契约；不以 case ID、平台或预期分数分支。',
              '3. 媒体/加密/设备凭据/权限/后台任务另有真实执行证据，状态夹具通过不能替代。',
              '4. 同版本双端原生证据和四向校准完成后才提升验收状态；本报告不会修改 verdict 或任务绑定。','']
    (OUT/'README.md').write_text('\n'.join(lines),encoding='utf-8')
    print(json.dumps({'mappingValidationPassed':True,**totals,'agentResult':False}))


if __name__ == '__main__':
    main()
