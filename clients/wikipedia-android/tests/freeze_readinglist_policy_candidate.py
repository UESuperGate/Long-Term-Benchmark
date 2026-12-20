"""Source-only binding to an actual passing host suite; no SDK or device work."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[3]


def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--project',type=Path,required=True)
    parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--suite',type=Path,required=True)
    args=parser.parse_args();project=args.project.resolve();out=args.evidence.resolve();suite_path=args.suite.resolve()
    assert project.is_relative_to(ROOT/'_sources') and out.is_relative_to(ROOT/'audits') and suite_path.is_relative_to(ROOT/'audits')
    assert not (project/'source-freeze.json').exists() and not (project/'.benchmark-build-receipt.json').exists()
    suite=json.loads(suite_path.read_text(encoding='utf8'));assert suite['passed'] and suite['exitCode']==0 and suite['ownedProcessAbsent']
    for source in suite['sources']:assert digest(ROOT/source['path'])==source['sha256'],source['path']
    stdout=suite_path.with_name('stdout.log').read_text(encoding='utf8');counts=re.findall(r'\b(?:tests|pass|fail) (\d+)',stdout)
    tests=int(re.search(r'\btests (\d+)',stdout).group(1));passed=int(re.search(r'\bpass (\d+)',stdout).group(1));failed=int(re.search(r'\bfail (\d+)',stdout).group(1));assert tests==passed and failed==0
    result=subprocess.run([sys.executable,str(Path(__file__).with_name('audit_full_runtime_candidate.py')),'--project',str(project),'--evidence',str(out)],cwd=ROOT,capture_output=True,text=True,encoding='utf8')
    assert result.returncode==0,'Candidate shared source audit failed'
    audit=json.loads((out/'report.json').read_text(encoding='utf8'));assert audit['passed']
    shutil.copy2(__file__,out/Path(__file__).name);shutil.copy2(suite_path,out/'host-suite-report.json')
    inputs={path.relative_to(project).as_posix():digest(path) for path in sorted(project.rglob('*')) if path.is_file() and not any(part in ['build','.hvigor','.git','__pycache__'] for part in path.relative_to(project).parts)}
    binding=json.loads((project/'integration-source-binding.json').read_text(encoding='utf8'))
    freeze={'passed':True,'sourceFrozen':True,'hapBuilt':False,'applicationInstalled':False,'nativeClientPassed':False,
            'project':str(project),'runtimeFiles':audit['runtimeFileCount'],'identicalRuntimeFiles':audit['exactSharedRuntimeFiles'],
            'declaredRuntimeConfigDifferences':[row['path'] for row in audit['declaredRuntimeExceptions']],
            'allInputSha256':inputs,'hostSuite':{'path':suite_path.relative_to(ROOT).as_posix(),'sha256':digest(suite_path),'stdoutSha256':digest(suite_path.with_name('stdout.log')),'tests':tests,'passed':passed},
            'contains':['durable demand and interrupted claims','default-false Search with real remote/AB policy',
                        'remote ReadingLists kill consumer','durable teardown intent','Saved display-title identity separation',
                        'confirmed logout and signed-out account eligibility','original login tombstone reset',
                        'legacy display-title sorting and global search',
                        'native default-network listener and INTERNET capability probe',
                        'foreground network recovery with queue lease ownership boundary',
                        'explicit network-deferred metadata and resource wake without touching HTTP backoff',
                        'Saved selected-article collection picker with default-list View',
                        'confirmed per-intent forced offline policy across metadata and native resource owners',
                        'automatic-download-independent forced recovery and Wi-Fi policy revocation'],
            'pending':['ArkTS/HAP build','new policy native UI regression','actual OS redelivery'],
            'networkMockOnly':True,'canonicalCaseVerdict':False,'historicalAcceptanceChanged':False,
            'originConfig':binding.get('projectOrigins'),'frozenOlderCandidatesModified':False}
    (project/'source-freeze.json').write_text(json.dumps(freeze,indent=2),encoding='utf8');shutil.copy2(project/'source-freeze.json',out/'source-freeze.json')
    audit.update(sourceFrozen=True,hapBuilt=False,applicationInstalled=False,hostSuiteTests=tests,sourceFreezeSha256=digest(project/'source-freeze.json'))
    (out/'report.json').write_text(json.dumps(audit,indent=2),encoding='utf8')
    print(json.dumps({key:audit[key] for key in ['passed','runtimeFileCount','exactSharedRuntimeFiles','hostSuiteTests','sourceFrozen','hapBuilt']}))


if __name__=='__main__':main()
