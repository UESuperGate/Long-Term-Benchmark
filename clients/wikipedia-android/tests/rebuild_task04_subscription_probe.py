"""Transactional cached androidTest-only rebuild; preserve frozen product and old probe."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time
import psutil

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import flock,lock_path,LOCK_EX
from ltb_paths import android_sdk
from task04_apk_identity import apk_identity

parser=argparse.ArgumentParser()
parser.add_argument('--evidence',type=Path,required=True)
args=parser.parse_args()
out=args.evidence.resolve(); assert out.is_relative_to(ROOT/'audits'); out.mkdir(exist_ok=False)
shutil.copy2(__file__,out/'build-source.py')
source=Path(__file__).with_name('android_instrumentation')/'org/wikipedia/readinglist/Task04SubscriptionProbe.kt'
shutil.copy2(source,out/'Task04SubscriptionProbe.kt')
shutil.copy2(Path(__file__).with_name('task04_apk_identity.py'),out/'apk-identity-source.py')
reference=ROOT/'audits/wikipedia_full_migration_20261210/android-task04-french-final-build-20261217-v5/final'
prep=json.loads((reference/'preparation.json').read_text())
product=json.loads((reference/'report.json').read_text())
old=json.loads((reference/'subscription-probe-build-report.json').read_text())
project=Path(prep['project'])
test_source=project/prep['androidTestOnlyAddition']['path']
test_apk=Path(old['artifact']['path']); product_apk=Path(product['artifact']['path'])
def digest(path):
    with Path(path).open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
def production_sources():
    manifest=json.loads((reference/'verified-source-hashes.json').read_text())
    assert all(digest(project/row['path'])==row['sha256'] for row in manifest)
    return hashlib.sha256(json.dumps(manifest,sort_keys=True).encode()).hexdigest()
report={'passed':False,'buildStarted':False,'androidCommit':product['androidCommit'],
        'productionApk':product['artifact'],'testSourceSha256':digest(source),'canonicalCaseVerdict':False,
        'historicalAcceptanceChanged':False,'nativeValidationPending':True,'requiredAvailableMiB':4096,
        'jvmMaxMiB':2048,'workerCount':1,'testOnly':True}
process=None; changed=False; started=time.monotonic(); owned={}
with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lease:
    flock(lease,LOCK_EX)
    try:
        psutil.Process().nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
        psutil.Process().cpu_affinity([psutil.Process().cpu_affinity()[0]])
        report['availableMiBBeforeLaunch']=psutil.virtual_memory().available//1048576
        report['resourceDeferred']=report['availableMiBBeforeLaunch']<4096
        assert not report['resourceDeferred'],'Resource deferred before any source change or JVM start'
        assert digest(product_apk)==product['artifact']['sha256']==old['productionApk']['sha256']
        assert digest(test_source)==prep['androidTestOnlyAddition']['sha256']==old['testSourceSha256']
        assert digest(test_apk)==old['artifact']['sha256']
        report['productionSourceManifestBefore']=production_sources()
        shutil.copy2(test_source,out/'original-test-source.kt')
        shutil.copy2(test_apk,out/'original-test.apk')
        changed=True
        shutil.copy2(source,test_source)
        command=[part.replace('-Xmx4g','-Xmx2g') for part in prep['command'] if part!=':app:assembleProdDebug']
        command.insert(1,'--offline')
        assert command[-1]==':app:assembleProdDebugAndroidTest' and ':app:assembleProdDebug' not in command
        report['command']=command
        env=os.environ.copy()
        env.update(JAVA_HOME='D:/longterm_benchmark/.tools/temurin17/jdk-17.0.21.1+2',GRADLE_USER_HOME='D:/longterm_benchmark/.tools/gradle-cache')
        env['PATH']=env['JAVA_HOME']+'/bin;'+env.get('PATH','')
        env['JAVA_TOOL_OPTIONS']='-Xmx512m -Dfile.encoding=UTF-8 -XX:ActiveProcessorCount=1'
        for name in list(env):
            if name.lower() in ['http_proxy','https_proxy','all_proxy']:del env[name]
        report['buildStarted']=True
        (out/'status.json').write_text(json.dumps(report,indent=2),encoding='utf8')
        with (out/'build.log').open('w',encoding='utf8') as log:
            process=subprocess.Popen(command,cwd=project,env=env,stdout=log,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
            while process.poll() is None:
                try:
                    for child in psutil.Process(process.pid).children(recursive=True):
                        if child.pid not in owned:
                            owned[child.pid]=(child,child.create_time())
                            if child.name().lower()=='java.exe':
                                report.setdefault('jvmObservations',[]).append({'pid':child.pid,
                                    'heapArguments':[arg for arg in child.cmdline() if arg.startswith(('-Xmx','-XX:ActiveProcessorCount='))],
                                    'affinity':child.cpu_affinity(),'priority':child.nice()})
                except psutil.NoSuchProcess:pass
                time.sleep(.5)
        report['gradleExitCode']=process.returncode
        assert process.returncode==0,'androidTest-only cached build failed; retained build.log'
        artifact=out/'task04-subscription-probe.apk'; shutil.copy2(test_apk,artifact)
        report['artifact']={'path':str(artifact),'sha256':digest(artifact),'bytes':artifact.stat().st_size}
        report['compiledManifest']=apk_identity(artifact,android_sdk())
        assert report['compiledManifest']['package']=='org.wikipedia.test'
        assert report['compiledManifest']['targetPackage']=='org.wikipedia.integration'
        assert report['compiledManifest']['runner']=='androidx.test.runner.AndroidJUnitRunner'
        report['passed']=True
    except BaseException as error:
        report.update(errorType=type(error).__name__,error=str(error))
    finally:
        if process is not None and process.poll() is None:
            try:process.terminate();process.wait(timeout=10)
            except Exception as error:report['ownedBuildProcessCleanupErrorType']=type(error).__name__
        report['ownedBuildProcessAbsent']=process is None or process.poll() is not None
        # Only descendants observed from this invocation may be stopped. Keep
        # the shared reservation until they exit and frozen outputs are restored.
        active=[]
        for child,created in owned.values():
            try:
                if child.is_running() and child.create_time()==created:active.append(child)
            except psutil.NoSuchProcess:pass
        _,active=psutil.wait_procs(active,timeout=15)
        for child in active:
            try:child.terminate()
            except psutil.NoSuchProcess:pass
        _,active=psutil.wait_procs(active,timeout=10)
        report['ownedBuildDescendantsAbsent']=not active
        if changed:
            try:
                shutil.copy2(out/'original-test-source.kt',test_source)
                report['oldProbeSourceRestored']=digest(test_source)==old['testSourceSha256']
            except BaseException as error:report['sourceRestoreErrorType']=type(error).__name__
            try:
                shutil.copy2(out/'original-test.apk',test_apk)
                report['oldProbeApkRestored']=digest(test_apk)==old['artifact']['sha256']
            except BaseException as error:report['apkRestoreErrorType']=type(error).__name__
            try:
                report['productionSourceManifestAfter']=production_sources()
                report['productionSourcesUnchanged']=report['productionSourceManifestBefore']==report['productionSourceManifestAfter']
            except BaseException as error:report['sourceVerificationErrorType']=type(error).__name__
            try:
                report['productionApkUnchanged']=digest(product_apk)==product['artifact']['sha256']
            except BaseException as error:report['productionApkVerificationErrorType']=type(error).__name__
            report['passed']=report['passed'] and all(report.get(key) for key in ['oldProbeSourceRestored','oldProbeApkRestored','productionSourcesUnchanged','productionApkUnchanged'])
        report['passed']=report['passed'] and report['ownedBuildDescendantsAbsent'] and report['ownedBuildProcessAbsent']
        report['seconds']=round(time.monotonic()-started,3)
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({key:report.get(key) for key in ['passed','buildStarted','resourceDeferred','availableMiBBeforeLaunch','errorType']}))
raise SystemExit(0 if report['passed'] else 1)
