"""Bounded host-only checks of profile reading against actual APK output."""
from pathlib import Path
import argparse,hashlib,json,os,re,shutil,subprocess,time
import psutil
ROOT=Path(__file__).resolve().parents[3]
def digest(p):
    with p.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
    out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits') and not out.exists();out.mkdir()
    shutil.copy2(__file__,out/'executed-verifier.py')
    report=dict(passed=False,hostOnly=True,agentResult=False,harmonyNativeExecuted=False,fullProfileUiPassed=False,
                requiredAvailableMiB=2048,maxNodeHeapMiB=192,observations=[],subjects=[],originalSources=[])
    child=None
    try:
        owner=psutil.Process();owner.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);owner.cpu_affinity([14])
        report['availableBeforeMiB']=psutil.virtual_memory().available//1048576
        assert report['availableBeforeMiB']>=2048,'Resource deferred'
        original=ROOT/'work/signal-android-8300-20261216-v2';commit='d8d36376f480eb4669efe8bfee94b2c196a9f7bd'
        paths=['lib/libsignal-service/src/main/java/org/whispersystems/signalservice/api/crypto/ProfileCipher.java',
               'lib/libsignal-service/src/main/java/org/whispersystems/signalservice/api/profiles/ProfileApi.kt',
               'lib/libsignal-service/src/main/java/org/whispersystems/signalservice/api/profiles/SignalServiceProfile.kt']
        assert subprocess.check_output(['git','-C',str(original),'rev-parse','HEAD'],text=True).strip()==commit
        assert not subprocess.check_output(['git','-C',str(original),'diff','--name-only','HEAD','--',*paths],text=True).strip()
        for rel in paths:
            p=original/rel;report['originalSources'].append(dict(path=rel,commit=commit,sha256=digest(p)));shutil.copy2(p,out/p.name)
        for rel in ['harmony/entry/src/main/ets/platform/SignalProfile.ets','harmony/entry/src/main/ets/platform/SignalProfileRead.ets',
                    'harmony/entry/src/main/ets/platform/RegistrationTransport.ets','tests/profile_read.test.cjs','tests/profile_avatar_upload.test.cjs']:
            p=ROOT/'clients/signal-android'/rel;report['subjects'].append(dict(path=rel,sha256=digest(p)));shutil.copy2(p,out/p.name)
        reference=ROOT/'audits/native_dependency_migration_20261210/android-profile-reference-device-20261217-v4/native-result.json'
        report['originalApkOutput']=dict(path=str(reference.relative_to(ROOT)),sha256=digest(reference));shutil.copy2(reference,out/'original-apk-output.json')
        command=['node','--max-old-space-size=192','-e',"require('./clients/signal-android/tests/profile_read.test.cjs');require('./clients/signal-android/tests/profile_avatar_upload.test.cjs')"]
        report['command']=command
        with (out/'test.stdout').open('w',encoding='utf8') as stdout,(out/'test.stderr').open('w',encoding='utf8') as stderr:
            child=subprocess.Popen(command,cwd=ROOT,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
            proc=psutil.Process(child.pid);deadline=time.monotonic()+30
            while child.poll() is None:
                try:report['observations'].append(dict(pid=child.pid,rssMiB=proc.memory_info().rss//1048576,cpuAffinity=proc.cpu_affinity()))
                except psutil.Error:pass
                assert time.monotonic()<deadline,'Host deadline'
                time.sleep(.05)
        output=(out/'test.stdout').read_text(encoding='utf8')
        assert child.returncode==0 and re.search(r'\btests\s+11\b',output) and re.search(r'\bpass\s+11\b',output),'See archived test output'
        assert all(digest(ROOT/'clients/signal-android'/row['path'])==row['sha256'] for row in report['subjects'])
        report.update(passed=True,testCount=11)
    except BaseException as e:report.update(errorType=type(e).__name__,error=str(e))
    finally:
        if child and child.poll() is None:child.terminate();child.wait(10)
        report['ownedProcessesAbsent']=child is None or child.poll() is not None
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({k:report.get(k) for k in ['passed','testCount','error','ownedProcessesAbsent']}))
    return 0 if report['passed'] else 1
if __name__=='__main__':raise SystemExit(main())
