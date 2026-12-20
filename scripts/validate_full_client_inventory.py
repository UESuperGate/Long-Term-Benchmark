"""Validate inventory coverage, provenance and links; never execute apps/agents."""
from pathlib import Path
import collections, gzip, hashlib, json, re, subprocess
from build_full_client_inventory import ROOT, OUT, read, dump, ENV

def main():
    accepted=read(ROOT/'accepted_tasks.json');summary=read(OUT/'summary.json')
    locks=read(OUT/'shared-baseline-lock.plan.json')['snapshots'];tasks=read(OUT/'task-upgrade-matrix.json')['tasks']
    assert len(locks)==64 and len(tasks)==38
    assert {(t['projectId'],t['taskId']) for t in tasks}=={(t['projectId'],t['taskId']) for t in accepted['tasks']}
    assert all(t['taskRelatedUnits'] for t in tasks),'Every accepted task needs at least one source-domain association'
    assert accepted['totals']['realUiComplete']==38 and accepted['totals']['dualPlatformCalibrationComplete']==38
    rolekeys=[(l['projectId'],c['taskId'],c['role']) for l in locks for c in l['consumers']]
    assert len(rolekeys)==76 and len(set(rolekeys))==76
    refs={(l['projectId'],l['androidRef']):l for l in locks}
    counts=collections.Counter();versionrows=0;unitrows=0;mainrows=0
    for project in summary['projects']:
        pid=project['projectId'];vlist=read(OUT/pid/'versions.json')['versions'];source=read(OUT/(pid+'-sources.json'));repo=ROOT/source['cachePath']
        assert all(v['status']=='verified' for v in source['versions'])
        for v in vlist:
            p=OUT/v['path'];inv=read(p)
            assert inv['commit']==refs[(pid,v['ref'])]['androidCommit']
            tree=subprocess.run(['git','-C',str(repo),'rev-parse',v['commit']+'^{tree}'],env=ENV,check=True,capture_output=True,text=True).stdout.strip()
            assert tree==inv['tree']==refs[(pid,v['ref'])]['androidTree']
            with gzip.open(p.parent/'git-tree.jsonl.gz','rt',encoding='utf-8') as f:allrows=[json.loads(x) for x in f]
            assert len(allrows)==inv['totalTrackedEntries'] and len({x['path'] for x in allrows})==len(allrows)
            actual=collections.Counter(x['classification'] for x in allrows);assert actual==inv['scopeCounts'];counts.update(actual)
            expected={x['path']:x['blob'] for x in allrows if x['classification']=='production_source'}
            with gzip.open(p.parent/'production-source-index.jsonl.gz','rt',encoding='utf-8') as f:main=[json.loads(x) for x in f]
            assert {x['path']:x['blob'] for x in main}==expected and len(main)==len(expected)
            assert all(not x['gitLfsPointer'] for x in main),'Production-source LFS pointer requires hydration'
            grouped=[x for u in inv['capabilityUnits'] for x in u['sourceFiles']]
            assert {x['path']:x['blob'] for x in grouped}==expected and len(grouped)==len(main)
            assert len(inv['manifests'])==actual['production_manifest']
            assert not any('parseError' in x for x in inv['manifests']+inv['versionCatalogs'])
            versionrows+=1;unitrows+=len(inv['capabilityUnits']);mainrows+=len(main)
        gaps=read(OUT/pid/'migration-gaps.json')['units'];units=read(OUT/pid/'capability-units.json')['units']
        assert {x['unitId'] for x in gaps}=={x['id'] for x in units}
        for gap in gaps:
            for ev in gap['harmonyEvidence']:
                assert all((ROOT/p).exists() for p in ev['paths'])
    assert versionrows==64 and mainrows==counts['production_source']
    assert summary['uniqueSourceUnits']==sum(p['uniqueSourceUnits'] for p in summary['projects'])
    for p in list(OUT.glob('**/*.md'))+[ROOT/'docs/full-client-migration-plan.md']:
        for link in re.findall(r'\]\(([^)]+)\)',p.read_text(encoding='utf-8')):
            if not link.startswith(('http:','https:','#')):
                target=(p.parent/link.split('#')[0]).resolve()
                assert target.exists() or target==(OUT/'validation.json').resolve(),(p,link)
    files=[]
    for p in sorted(OUT.rglob('*')):
        if p.is_file() and p.name!='validation.json' and p.suffix!='.log':files.append({'path':p.relative_to(OUT).as_posix(),'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()})
    result={'status':'passed','date':'2026-12-10','tasks':38,'roleBindings':76,'versions':versionrows,'versionUnitRows':unitrows,'sourceEntriesAcrossVersions':mainrows,
            'uniqueSourceUnits':summary['uniqueSourceUnits'],'sourceScopeCounts':dict(counts),
            'checks':['64 commit/tree identities','76 unique role bindings','38 accepted task coverage','Git-tree/index/unit bijection','No source LFS pointers','Manifest/TOML parse completeness','Harmony evidence paths','All report links','Accepted calibration status unchanged'],
            'agentResult':'not_started','artifactHashes':files}
    dump(OUT/'validation.json',result)
    print(json.dumps({k:v for k,v in result.items() if k!='artifactHashes'},ensure_ascii=False,indent=2))

if __name__=='__main__':main()
