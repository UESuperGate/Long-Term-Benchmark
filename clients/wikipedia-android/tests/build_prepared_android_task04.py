"""Build prepared exact roles under one shared heavy reservation and a RAM gate."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import time
import psutil

ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import flock,lock_path,LOCK_EX
parser=argparse.ArgumentParser();parser.add_argument('--preparation',type=Path,action='append',required=True);parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--min-available-mib',type=int,default=4096);args=parser.parse_args()
assert args.min_available_mib>=4096
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
shutil.copy2(Path(__file__),out/'build-source.py')
def stream_sha256(stream):
    digest=hashlib.sha256()
    while True:
        chunk=stream.read(1024*1024)
        if not chunk:break
        digest.update(chunk)
    return digest.hexdigest()

def file_sha256(path):
    with path.open('rb') as stream:return stream_sha256(stream)

plans=[]
for path in args.preparation:
    path=path.resolve();data=json.loads(path.read_text(encoding='utf8'));project=Path(data['project']).resolve()
    assert data['prepared'] and not data['buildStarted'] and project.is_relative_to(ROOT/'_sources')
    archive=path.with_name('source.tar');assert file_sha256(archive)==data['sourceArchiveSha256']
    last={change['file']:change['after'] for change in data['integrationBindings']}
    manifest=[]
    with tarfile.open(archive) as source_archive:
        for member in source_archive.getmembers():
            if not member.isfile():continue
            target=(project/member.name).resolve();assert target.is_relative_to(project)
            with source_archive.extractfile(member) as original:
                expected=last.get(member.name) or stream_sha256(original)
            assert file_sha256(target)==expected,member.name
            manifest.append({'path':member.name,'sha256':expected})
    if data.get('androidTestOnlyAddition'):
        addition=data['androidTestOnlyAddition'];assert file_sha256(project/addition['path'])==addition['sha256']
    role='base' if data['androidCommit']=='8b7427f178b619aeb585fbcbb8a02e5ea0f0b68c' else 'final'
    assert role=='base' or data['androidCommit']=='12d1dd2bffea3db7ead5a69b2025bcbf287fe64d'
    target_out=out/role;target_out.mkdir(exist_ok=False)
    shutil.copy2(path,target_out/'preparation.json')
    (target_out/'verified-source-hashes.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
    plans.append((role,data,project,target_out))
report={'passed':False,'requiredAvailableMiB':args.min_available_mib,'singleHeavyReservation':True,'roles':{},'historicalAcceptanceChanged':False,'fullClientParity':False}
started=time.monotonic();process=None;exit_code=1
try:
    with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lease:
        flock(lease,LOCK_EX)
        own=psutil.Process();own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);own.cpu_affinity([own.cpu_affinity()[0]])
        for role,data,project,target_out in plans:
            local=dict(data);local.update(passed=False,buildStarted=False,preparationReport=str(target_out/'preparation.json'))
            report['roles'][role]=local
            try:
                local['availableMiBBeforeLaunch']=psutil.virtual_memory().available//1048576
                if local['availableMiBBeforeLaunch']<args.min_available_mib:
                    local['resourceDeferred']=True;exit_code=75;break
                environment=dict(os.environ)
                environment.update(JAVA_HOME='D:/longterm_benchmark/.tools/temurin17/jdk-17.0.21.1+2',GRADLE_USER_HOME='D:/longterm_benchmark/.tools/gradle-cache')
                environment['PATH']=environment['JAVA_HOME']+'/bin;'+environment.get('PATH','')
                environment['JAVA_TOOL_OPTIONS']='-Xmx512m -Dfile.encoding=UTF-8 -XX:ActiveProcessorCount=1'
                for name in list(environment):
                    if name.lower() in ['http_proxy','https_proxy','all_proxy']:del environment[name]
                local['buildStarted']=True
                (target_out/'report.json').write_text(json.dumps(local,indent=2),encoding='utf8')
                with (target_out/'build.log').open('w',encoding='utf8') as log:
                    process=subprocess.Popen(data['command'],cwd=project,env=environment,stdout=log,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
                    process.wait()
                local['gradleExitCode']=process.returncode;assert process.returncode==0,'Gradle failed; see role build.log'
                apk=project/'app/build/outputs/apk/prod/debug/app-prod-debug.apk'
                local['artifact']={'path':str(apk),'sha256':file_sha256(apk),'bytes':apk.stat().st_size}
                if data.get('androidTestOnlyAddition'):
                    artifacts=list((project/'app/build/outputs/apk/androidTest').rglob('*.apk'));assert len(artifacts)==1
                    probe=artifacts[0]
                    probe_report={'passed':True,'androidCommit':data['androidCommit'],'productionApk':local['artifact'],
                                  'artifact':{'path':str(probe),'sha256':file_sha256(probe),'bytes':probe.stat().st_size},
                                  'testSourceSha256':data['androidTestOnlyAddition']['sha256'],'canonicalCaseVerdict':False,'nativeValidationPending':True,'historicalAcceptanceChanged':False}
                    (target_out/'subscription-probe-build-report.json').write_text(json.dumps(probe_report,indent=2),encoding='utf8')
                local['passed']=True
            finally:(target_out/'report.json').write_text(json.dumps(local,indent=2),encoding='utf8')
        else:
            report['passed']=True;exit_code=0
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
        except Exception as error:report['ownedProcessCleanupErrorType']=type(error).__name__
    report['ownedBuildProcessAbsent']=process is None or process.poll() is not None
    if not report['ownedBuildProcessAbsent']:report['passed']=False;exit_code=1
    report['seconds']=round(time.monotonic()-started,3)
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({'passed':report['passed'],'roles':{role:{key:data.get(key) for key in ['passed','buildStarted','resourceDeferred']} for role,data in report['roles'].items()}}))
raise SystemExit(exit_code)
