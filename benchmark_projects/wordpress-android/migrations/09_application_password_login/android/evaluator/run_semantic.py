#!/usr/bin/env python3
from __future__ import annotations
import argparse,base64,fcntl,hashlib,json,os,re,subprocess
from pathlib import Path
MIG=Path(__file__).resolve().parents[2]; CONTRACT=MIG/'canonical/transitions.json'
def sh(a,t=120): return subprocess.run(a,text=True,capture_output=True,timeout=t)
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def summary(rows): return {'passed':sum(r['status']=='pass' for r in rows),'failed':sum(r['status']=='fail' for r in rows),'notScored':sum(r['status']=='not_scored' for r in rows),'total':len(rows)}
def main():
 p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--role',required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--serial',default=os.getenv('ANDROID_SERIAL','emulator-5554'));a=p.parse_args(); contract=json.loads(CONTRACT.read_text()); project=a.project.resolve(); rows=[]; setup=''; sdk=Path(os.getenv('ANDROID_HOME',str(Path.home()/'Library/Android/sdk')));adb=str(sdk/'platform-tools/adb'); lock=Path('/tmp/long-term-benchmark-android-device.lock').open('a+');fcntl.flock(lock,fcntl.LOCK_EX);installed=[]
 try:
  try:
   text=(project/'build.gradle.kts').read_text();app=re.search(r'applicationId = "([^"]+)',text).group(1);test=app+'.test';apks=list((project/'build/outputs/apk/debug').glob('*-debug.apk'));tests=list((project/'build/outputs/apk/androidTest/debug').glob('*-androidTest.apk'))
   if len(apks)!=1 or len(tests)!=1: raise RuntimeError('expected built app and instrumentation APK')
   api=sh([adb,'-s',a.serial,'shell','getprop','ro.build.version.sdk']);
   if api.stdout.strip()!='37': raise RuntimeError('Android API37 device unavailable: '+api.stdout.strip())
   for x in (apks[0],tests[0]):
    q=sh([adb,'-s',a.serial,'install','-r','-t',str(x)]);
    if q.returncode or 'Success' not in q.stdout: raise RuntimeError(q.stderr or q.stdout)
   installed=[test,app]
   for c in contract['cases']:
    enc=base64.urlsafe_b64encode(json.dumps(c,separators=(',',':')).encode()).decode().rstrip('=');q=sh([adb,'-s',a.serial,'shell','am','instrument','-w','-r','-e','case_b64',enc,test+'/evaluator.wordpress.SemanticInstrumentation']);m=re.findall(r'runtime_state_transition_b64=([^\r\n]+)',q.stdout)
    if not m: rows.append({'caseId':c['caseId'],'key':c['key'],'traceDigest':c['traceDigest'],'status':'not_scored','observed':None,'diagnostic':q.stderr or q.stdout});continue
    ep=json.loads(base64.b64decode(m[-1]));checks=ep['invariantChecks'];ok=ep['observed']['state']==c['expected']['state'] and ep['observed']['effects']==c['expected']['effects'] and all(x['passed'] for x in checks);rows.append({'caseId':c['caseId'],'key':c['key'],'traceDigest':c['traceDigest'],'status':'pass' if ok else 'fail','checkpoints':[{'label':'before','state':ep['before']},{'label':'after','state':ep['after']}],'observed':ep['observed'],'effects':ep['observed']['effects'],'invariantChecks':checks,'runtimeEvidence':ep['runtimeEvidence'],'productionBodies':ep['invokedProductionMethods']})
  except Exception as e: setup=str(e);rows=[{'caseId':c['caseId'],'key':c['key'],'traceDigest':c['traceDigest'],'status':'not_scored','observed':None,'diagnostic':setup} for c in contract['cases']]
 finally:
  for x in installed:
   sh([adb,'-s',a.serial,'uninstall',x])
  fcntl.flock(lock,fcntl.LOCK_UN);lock.close()
 sources=[{'path':str(x.relative_to(project)),'bytes':x.stat().st_size,'sha256':sha(x)} for x in sorted((project/'src/main').rglob('*')) if x.is_file()]
 for row in rows: row['productionSources']=sources
 s=summary(rows);report={'schemaVersion':2,'taskId':contract['taskId'],'platform':'android','role':a.role,'observationMode':'runtime_state_transition','runtime':'Android API37 Activity page-owner instrumentation','codeGeneration':{'passed':bool(sources),'changedProductionFiles':sources},'compile':{'passed':bool(list((project/'build/outputs/apk/debug').glob('*.apk'))),'command':['bash','build.sh']},'semantic':{'summary':s,'cases':rows},'diagnostics':{'adapter':'ready' if not setup else 'unavailable','transport':'adb_instrumentation' if not setup else 'unavailable','sourceObserver':False,'setupError':setup or None}};a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(s));return 0 if s['notScored']==0 else 2
if __name__=='__main__':raise SystemExit(main())
