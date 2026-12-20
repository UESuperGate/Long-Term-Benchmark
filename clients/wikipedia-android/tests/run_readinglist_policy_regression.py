"""Bounded host regression; never a native/full-client acceptance verdict."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import time
import psutil

ROOT=Path(__file__).resolve().parents[3]


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args()
    out=args.evidence.resolve()
    assert out.is_relative_to(ROOT/'audits')
    out.mkdir(exist_ok=False)
    shutil.copy2(__file__,out/Path(__file__).name)
    tests=['core.test.cjs','readinglist_sync_demand.test.cjs',
           'readinglist_local_notifications.test.cjs','background_scheduler.test.cjs',
           'download_worker_lifecycle.test.cjs','remote_hybrid_policy.test.cjs',
           'readinglist_remote_kill_worker.test.cjs','readinglist_display_title.test.cjs',
           'readinglist_logout_lifecycle.test.cjs','connectivity_platform.test.cjs',
           'download_lifecycle.test.cjs','saved_downloads.test.cjs',
           'readinglist_saved_selection.test.cjs','offline.test.cjs',
           'article_resource_agent.test.cjs','saved_forced_downloads.test.cjs']
    sources=[]
    for source in sorted((ROOT/'clients/wikipedia-android/harmony/entry/src/main/ets').rglob('*')):
        if source.is_file():
            relative=source.relative_to(ROOT)
            target=out/'sources'/relative
            target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(source,target)
            sources.append({'path':relative.as_posix(),'sha256':hashlib.sha256(source.read_bytes()).hexdigest()})
    for name in tests:
        shutil.copy2(Path(__file__).with_name(name),out/name)
    command=['node','--max-old-space-size=128','--test','--experimental-test-isolation=none','--test-concurrency=1',
             *[str(Path(__file__).with_name(name)) for name in tests]]
    started=time.monotonic()
    report={'passed':False,'hostOnly':True,'nativeClientPassed':False,
            'canonicalCaseVerdict':False,'applicationInstalled':False,
            'productionClockModified':False,'sources':sources,'tests':tests}
    with (out/'stdout.log').open('wb') as stdout,(out/'stderr.log').open('wb') as stderr:
        environment=os.environ.copy();environment['LTB_AGENT_TEST_EVIDENCE']=str(out/'native-boundary-files')
        process=subprocess.Popen(command,cwd=ROOT,stdout=stdout,stderr=stderr,env=environment,
                                 creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            owned=psutil.Process(process.pid)
            owned.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
            owned.cpu_affinity([3])
            report.update(priority='BelowNormal',cpuAffinity=[3],nodeMaxOldSpaceMiB=128)
            report['exitCode']=process.wait(timeout=240)
            report['passed']=report['exitCode']==0
        except BaseException as error:
            report.update(errorType=type(error).__name__,passed=False)
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=15)
        report['ownedProcessAbsent']=process.poll() is not None
    report['durationSeconds']=round(time.monotonic()-started,3)
    report['passed']=report['passed'] and report['ownedProcessAbsent']
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','exitCode','durationSeconds','ownedProcessAbsent']}))
    raise SystemExit(0 if report['passed'] else 1)


if __name__=='__main__':main()
