"""Verify and copy an existing compiled candidate under the original SDK lease."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import sys
import psutil

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path


def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--project',type=Path,required=True);parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args();project=args.project.resolve();out=args.evidence.resolve()
    assert project.is_relative_to(ROOT/'_sources') and out.is_relative_to(ROOT/'audits')
    build=json.loads((out/'report.json').read_text(encoding='utf8'))
    assert build['passed'] and build['resourceLimitsObservedMatch'] and build['ownedBuildProcessAbsent']
    report={'passed':False,'applicationInstalled':False,'nativeClientPassed':False,'deviceLockTaken':False,'project':str(project)}
    try:
        with lock_path('long-term-benchmark-full-build.lock').open('a+') as lease:
            flock(lease,LOCK_EX)
            freeze=json.loads((project/'source-freeze.json').read_text(encoding='utf8'))
            for name,sha in freeze['allInputSha256'].items():
                path=(project/name).resolve();assert path.is_relative_to(project) and digest(path)==sha,name
            receipt=json.loads((project/'.benchmark-build-receipt.json').read_text(encoding='utf8'));assert receipt['passed']
            for entry in receipt['sources']:
                path=(project/entry['path']).resolve();assert path.is_relative_to(project) and digest(path)==entry['sha256'],entry['path']
            subjects=[row for row in receipt['artifacts'] if row['path']=='entry/build/default/outputs/default/entry-default-unsigned.hap'];assert len(subjects)==1
            artifact=subjects[0];subject=(project/artifact['path']).resolve();assert subject.is_relative_to(project) and digest(subject)==artifact['sha256'] and subject.stat().st_size==artifact['bytes']
            owned_pids={row['pid'] for sample in json.loads((out/'resource-observations.json').read_text(encoding='utf8')) for row in sample['processes']}
            active=[]
            for pid in owned_pids:
                try:
                    process=psutil.Process(pid)
                    if any(str(project).lower() in part.lower() for part in process.cmdline()):active.append({'pid':pid,'name':process.name()})
                except psutil.NoSuchProcess:pass
            assert not active,'This candidate still has an owned build process'
            target=out/'frozen';target.mkdir(exist_ok=False)
            for source,name in [(subject,'subject.hap'),(project/'.benchmark-build-receipt.json','build-receipt.json'),(project/'source-freeze.json','source-freeze.json'),(project/'integration-source-binding.json','integration-binding.json')]:shutil.copy2(source,target/name)
            assert digest(target/'subject.hap')==artifact['sha256']
            bundle=re.findall(r'["\']?bundleName["\']?\s*:\s*["\']([^"\']+)',(project/'AppScope/app.json5').read_text(encoding='utf8'));assert len(bundle)==1
            report.update(passed=True,compiledSourceReceiptVerified=True,sourceFreezeAllInputsVerified=True,
                          sourceFreezeInputFiles=len(freeze['allInputSha256']),sourceFiles=len(receipt['sources']),
                          hapSha256=artifact['sha256'],bytes=artifact['bytes'],bundle=bundle[0],resourceLimitsObservedMatch=True,
                          ownedBuildProcessAbsent=True,observedOwnedCandidateProcessesAbsent=True)
            (target/'freeze.json').write_text(json.dumps(report,indent=2),encoding='utf8')
        shutil.copy2(__file__,out/Path(__file__).name)
    except BaseException as error:report.update(passed=False,errorType=type(error).__name__)
    (out/'source-freeze-postbuild.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report));raise SystemExit(0 if report['passed'] else 1)


if __name__=='__main__':main()
