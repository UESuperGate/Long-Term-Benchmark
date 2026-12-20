"""Build a source-identical product's AndroidTest APK only in a coordinated RAM window."""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path
import psutil

ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path

parser=argparse.ArgumentParser();parser.add_argument('--preparation',type=Path,required=True);parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--min-available-mib',type=int,default=6144);args=parser.parse_args()
assert args.min_available_mib>=4096
preparation=args.preparation.resolve();data=json.loads((preparation/'preparation.json').read_text(encoding='utf8'))
project=Path(data['project']);out=args.evidence.resolve();assert project.is_relative_to(ROOT/'_sources')
out.mkdir(parents=True,exist_ok=False);shutil.copy2(preparation/'preparation.json',out/'preparation.json')
shutil.copy2(Path(__file__),out/'build-source.py')
report={'passed':False,'buildStarted':False,'nativeValidationPending':True,'canonicalCaseVerdict':False,
        'fullClientParity':False,'historicalAcceptanceChanged':False,'requiredAvailableMiB':args.min_available_mib,
        'gradleMaxHeapMiB':4096,'workerCount':1,'sourcePreparation':str(preparation)}
started=time.monotonic();exit_code=1;process=None
try:
    for row in json.loads((preparation/'production-main-source-hashes.json').read_text(encoding='utf8')):
        assert hashlib.sha256((project/row['path']).read_bytes()).hexdigest()==row['sha256'], row['path']
    test_source=project/data['androidTestOnlyAddition']
    assert hashlib.sha256(test_source.read_bytes()).hexdigest()==data['testSourceSha256']
    original_apk=Path(data['productionApk']['path'])
    assert hashlib.sha256(original_apk.read_bytes()).hexdigest()==data['productionApk']['sha256']
    environment=dict(os.environ)
    environment.update(JAVA_HOME='D:/longterm_benchmark/.tools/temurin17/jdk-17.0.21.1+2',GRADLE_USER_HOME='D:/longterm_benchmark/.tools/gradle-cache')
    environment['PATH']=environment['JAVA_HOME']+'/bin;'+environment.get('PATH','')
    environment['JAVA_TOOL_OPTIONS']='-Xmx512m -Dfile.encoding=UTF-8 -XX:ActiveProcessorCount=1'
    for name in list(environment):
        if name.lower() in ['http_proxy','https_proxy','all_proxy']:del environment[name]
    command=list(data['command']);command.insert(1,'-Dorg.gradle.jvmargs=-Xmx4g -XX:+UseParallelGC -XX:ActiveProcessorCount=1')
    report['command']=command
    with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lease:
        flock(lease,LOCK_EX)
        report['availableMiBBeforeLaunch']=psutil.virtual_memory().available//1048576
        if report['availableMiBBeforeLaunch']<args.min_available_mib:
            report['resourceDeferred']=True;exit_code=75
        else:
            own=psutil.Process();own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);own.cpu_affinity([own.cpu_affinity()[0]])
            report['buildStarted']=True
            with (out/'build.log').open('w',encoding='utf8') as log:
                process=subprocess.Popen(command,cwd=project,env=environment,stdout=log,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
                process.wait()
            report['gradleExitCode']=process.returncode;assert process.returncode==0,'AndroidTest build failed; see build.log'
            artifacts=list((project/'app/build/outputs/apk/androidTest').rglob('*.apk'))
            assert len(artifacts)==1,'Expected one isolated prodDebug AndroidTest APK'
            apk=artifacts[0]
            report['artifact']={'path':str(apk),'sha256':hashlib.sha256(apk.read_bytes()).hexdigest(),'bytes':apk.stat().st_size}
            report['androidCommit']=data['androidCommit'];report['productionApk']=data['productionApk']
            report['testSourceSha256']=data['testSourceSha256'];report['passed']=True;exit_code=0
except BaseException as error:
    report['errorType']=type(error).__name__;report['error']=str(error)
finally:
    if process is not None and process.poll() is None:
        try:
            parent=psutil.Process(process.pid);owned=parent.children(recursive=True)+[parent]
            for child in reversed(owned):
                try:child.terminate()
                except psutil.NoSuchProcess:pass
            _,alive=psutil.wait_procs(owned,timeout=10)
            for child in alive:
                try:child.kill()
                except psutil.NoSuchProcess:pass
            psutil.wait_procs(alive,timeout=10);process.wait(timeout=10)
        except Exception as cleanup_error:report['ownedProcessCleanupErrorType']=type(cleanup_error).__name__
    report['ownedBuildProcessAbsent']=process is None or process.poll() is not None
    if not report['ownedBuildProcessAbsent']:report['passed']=False;exit_code=1
    original=Path(data['productionApk']['path'])
    report['originalFrozenApkUnchanged']=hashlib.sha256(original.read_bytes()).hexdigest()==data['productionApk']['sha256']
    if not report['originalFrozenApkUnchanged']:report['passed']=False;exit_code=1
    report['seconds']=round(time.monotonic()-started,3)
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({key:report.get(key) for key in ['passed','buildStarted','resourceDeferred','errorType']}))
raise SystemExit(exit_code)
