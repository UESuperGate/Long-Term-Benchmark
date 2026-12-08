#!/usr/bin/env python3
from __future__ import annotations
import argparse,fcntl,hashlib,json,os,re,subprocess,time,uuid
from pathlib import Path
MIG=Path(__file__).resolve().parents[2];CONTRACT=MIG/'canonical/transitions.json';MARK='LTB_RUNTIME:'
def sh(a,t=90):return subprocess.run(a,text=True,capture_output=True,timeout=t)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--role',required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--target',default=os.getenv('HDC_TARGET','127.0.0.1:10178'));p.add_argument('--hdc',default=os.getenv('HDC','/Users/z1an/Library/OpenHarmony/Sdk/23/toolchains/hdc'));a=p.parse_args();contract=json.loads(CONTRACT.read_text());rows=[];setup='';project=a.project.resolve();lock=Path('/tmp/long-term-benchmark-arkts-device.lock').open('a+');fcntl.flock(lock,fcntl.LOCK_EX);bundle=re.search(r'"bundleName"\s*:\s*"([^"]+)',(project/'AppScope/app.json5').read_text()).group(1);installed=False
 try:
  try:
   build=sh(['bash',str(project/'build.sh')],t=180)
   if build.returncode:raise RuntimeError('ArkTS build failed under shared device lease: '+build.stdout+build.stderr)
   haps=list((project/'entry/build').rglob('*.hap'))
   if len(haps)!=1:raise RuntimeError('expected built HAP')
   if a.target not in sh([a.hdc,'list','targets']).stdout.split():raise RuntimeError('HDC target unavailable')
   api=sh([a.hdc,'-t',a.target,'shell','param','get','const.ohos.apiversion']).stdout.strip()
   if api!='23':raise RuntimeError('expected API23, got '+api)
   q=sh([a.hdc,'-t',a.target,'install','-r',str(haps[0])]);
   if q.returncode or 'successfully' not in (q.stdout+q.stderr):raise RuntimeError(q.stdout+q.stderr)
   installed=True
   for c in contract['cases']:
    token=uuid.uuid4().hex;sh([a.hdc,'-t',a.target,'shell','aa','force-stop',bundle]);sh([a.hdc,'-t',a.target,'shell','hilog','-r']);q=sh([a.hdc,'-t',a.target,'shell','aa','start','-a','EntryAbility','-b',bundle,'-m','entry','--ps','semanticCase',c['key'],'--ps','semanticToken',token]);deadline=time.time()+40;ep=None
    while time.time()<deadline:
     time.sleep(.35);raw=sh([a.hdc,'-t',a.target,'shell','hilog','-x','-T','LTBObserver']).stdout;chunks={};total=None;prefix=MARK+token+':'
     for line in raw.splitlines():
      at=line.find(prefix)
      if at>=0:
       m=re.match(r'(\d+):(\d+):(.*)',line[at+len(prefix):]);
       if m:chunks[int(m.group(1))]=m.group(3);total=int(m.group(2))
     if total is not None and len(chunks)==total:ep=json.loads(json.loads(''.join(chunks[i] for i in range(total)))['episodeJson']);break
    if ep is None:rows.append({'caseId':c['caseId'],'key':c['key'],'traceDigest':c['traceDigest'],'status':'not_scored','observed':None,'diagnostic':'runtime episode timeout'});continue
    obs=ep['observed'];names={x.get('name') for x in obs['effects']};absent=all(x not in names for x in c['expected'].get('absentEffects',[]));vals=[obs['state']==c['expected']['state'],obs['effects']==c['expected']['effects'],absent];checks=[{'invariant':x,'passed':vals[i]} for i,x in enumerate(c['invariants'])];ok=all(vals);rows.append({'caseId':c['caseId'],'key':c['key'],'traceDigest':c['traceDigest'],'status':'pass' if ok else 'fail','checkpoints':[{'label':'before','state':ep['before']},{'label':'after','state':ep['after']}],'observed':obs,'effects':obs['effects'],'invariantChecks':checks,'runtimeEvidence':ep['runtimeEvidence'],'productionBodies':ep['invokedProductionMethods']})
  except Exception as e:setup=str(e);rows=[{'caseId':c['caseId'],'key':c['key'],'traceDigest':c['traceDigest'],'status':'not_scored','observed':None,'diagnostic':setup} for c in contract['cases']]
 finally:
  if installed:sh([a.hdc,'-t',a.target,'shell','aa','force-stop',bundle]);sh([a.hdc,'-t',a.target,'uninstall',bundle]);fcntl.flock(lock,fcntl.LOCK_UN);lock.close()
 s={'passed':sum(x['status']=='pass' for x in rows),'failed':sum(x['status']=='fail' for x in rows),'notScored':sum(x['status']=='not_scored' for x in rows),'total':len(rows)};haps=list((project/'entry/build').rglob('*.hap'));sources=[{'path':str(x.relative_to(project)),'bytes':x.stat().st_size,'sha256':sha(x)} for x in sorted((project/'entry/src/main/ets').rglob('*.ets')) if 'evaluator' not in x.parts]
 for row in rows: row['productionSources']=sources
 report={'schemaVersion':2,'taskId':contract['taskId'],'platform':'arkts','role':a.role,'observationMode':'runtime_state_transition','runtime':'OpenHarmony API23 ArkUI page-owner runtime','codeGeneration':{'passed':bool(sources),'changedProductionFiles':sources},'compile':{'passed':len(haps)==1,'command':['bash','build.sh']},'semantic':{'summary':s,'cases':rows},'diagnostics':{'adapter':'ready' if not setup else 'unavailable','transport':'hdc' if installed else 'unavailable','sourceObserver':False,'setupError':setup or None}};a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(s));return 0 if s['notScored']==0 else 2
if __name__=='__main__':raise SystemExit(main())
