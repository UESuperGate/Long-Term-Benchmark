"""Archive bounded host-only version-policy checks; no SDK build or device IO."""
from pathlib import Path
import argparse,hashlib,json,os,re,shutil,subprocess,sys,time
import psutil
ROOT=Path(__file__).resolve().parents[3]
def digest(path):
    with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
    out=args.evidence.resolve();assert out.is_relative_to(ROOT/'audits') and not out.exists()
    out.mkdir(parents=True);shutil.copy2(__file__,out/'executed-verifier.py')
    report=dict(passed=False,hostOnly=True,agentResult=False,nativeCryptoExecuted=False,
                clientGatingIntegrated=False,requiredAvailableMiB=2048,maxNodeHeapMiB=192,
                originalSources=[],subjectSources=[],observations=[])
    originals=[('8.28.4','signal-android-8284-20261216-v1','d0b314d2d7197c38737c6189d1f6c294e76e247e'),
               ('8.30.0','signal-android-8300-20261216-v2','d8d36376f480eb4669efe8bfee94b2c196a9f7bd')]
    child=None
    try:
        process=psutil.Process()
        if os.name=='nt':process.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
        process.cpu_affinity([15])
        report['availableBeforeMiB']=psutil.virtual_memory().available//1048576
        assert report['availableBeforeMiB']>=2048,'Resource deferred before host-only validation'
        for version,directory,commit in originals:
            source=ROOT/'work'/directory;paths=[
                'app/src/main/java/org/thoughtcrime/securesms/jobmanager/impl/SealedSenderConstraint.kt',
                'app/src/main/java/org/thoughtcrime/securesms/jobs/RotateCertificateJob.java',
                'app/src/main/java/org/thoughtcrime/securesms/keyvalue/MiscellaneousValues.kt',
                'app/src/main/java/org/thoughtcrime/securesms/keyvalue/PhoneNumberPrivacyValues.java',
                'app/src/main/java/org/thoughtcrime/securesms/ApplicationContext.java']
            assert subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip()==commit
            assert not subprocess.check_output(['git','-C',str(source),'diff','--name-only','HEAD','--',*paths],text=True).strip()
            for relative in paths:
                path=source/relative;report['originalSources'].append(dict(version=version,commit=commit,path=relative,sha256=digest(path)))
                shutil.copy2(path,out/(version+'-'+path.name))
        subjects=['harmony/entry/src/main/ets/core/SenderCertificatePolicy.ts',
                  'harmony/entry/src/main/ets/platform/SenderCertificates.ets',
                  'harmony/entry/src/main/ets/platform/ProtocolProfile.ets',
                  'tests/sender_certificate_policy.test.cjs','tests/sender_certificates.test.cjs']
        for relative in subjects:
            path=ROOT/'clients/signal-android'/relative
            report['subjectSources'].append(dict(path=relative,sha256=digest(path)));shutil.copy2(path,out/path.name)
        command=['node','--max-old-space-size=192','-e',
            "require('./clients/signal-android/tests/sender_certificate_policy.test.cjs');require('./clients/signal-android/tests/sender_certificates.test.cjs')"]
        report['command']=command;environment=dict(os.environ);environment['NO_COLOR']='1';environment['FORCE_COLOR']='0'
        with (out/'test.stdout').open('w',encoding='utf8') as stdout,(out/'test.stderr').open('w',encoding='utf8') as stderr:
            child=subprocess.Popen(command,cwd=ROOT,env=environment,stdout=stdout,stderr=stderr,
                creationflags=subprocess.CREATE_NO_WINDOW if os.name=='nt' else 0)
            observed=psutil.Process(child.pid);deadline=time.monotonic()+30
            while child.poll() is None:
                try:report['observations'].append(dict(pid=child.pid,rssMiB=observed.memory_info().rss//1048576,cpuAffinity=observed.cpu_affinity()))
                except psutil.Error:pass
                if time.monotonic()>deadline:raise TimeoutError('Host policy validation exceeded 30 seconds')
                time.sleep(.05)
        output=(out/'test.stdout').read_text(encoding='utf8')
        assert child.returncode==0 and re.search(r'\btests\s+13\b',output) and re.search(r'\bpass\s+13\b',output)
        assert all(digest(ROOT/'clients/signal-android'/row['path'])==row['sha256'] for row in report['subjectSources'])
        report.update(passed=True,testCount=13,failures=0)
    except BaseException as error:report.update(passed=False,errorType=type(error).__name__,error=str(error))
    finally:
        if child is not None and child.poll() is None:
            child.terminate()
            try:child.wait(10)
            except subprocess.TimeoutExpired:child.kill();child.wait(10)
        report['ownedProcessesAbsent']=child is None or child.poll() is not None
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','testCount','failures','ownedProcessesAbsent','error']}))
    return 0 if report['passed'] else 1
if __name__=='__main__':raise SystemExit(main())
