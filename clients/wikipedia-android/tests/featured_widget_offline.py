"""OS-denied network regression for an already-added real featured card."""
from __future__ import annotations
import argparse,hashlib,json,re,shutil,subprocess,sys,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control

def main():
 p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--denied-project',type=Path,required=True);p.add_argument('--proof',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');a=p.parse_args()
 out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);hdc=str(hdc_bin());bundle='org.wikipedia.harmony.baseline';report={'passed':False,'agentResult':False,'steps':[]}
 source=Path(__file__).read_bytes();(out/'test-source.py').write_bytes(source);report['testSourceSha256']=hashlib.sha256(source).hexdigest()
 with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
  flock(lock,LOCK_EX)
  suffix='entry/build/default/outputs/default/entry-default-unsigned.hap'
  production=out/'production.hap';shutil.copyfile(ROOT/'clients/wikipedia-android/harmony'/suffix,production)
  denied=out/'denied.hap';shutil.copyfile(a.denied_project.resolve()/suffix,denied)
  proof=json.loads(a.proof.read_text('utf8'));assert proof['productionCodeIdentical'] and proof['differences']==['entry/src/main/module.json5'] and proof['artifact']['sha256']==hashlib.sha256(denied.read_bytes()).hexdigest()
  shutil.copyfile(a.proof,out/'network-denied-build.json');report['artifact']=proof['artifact'];report['productionSha256']=hashlib.sha256(production.read_bytes()).hexdigest()
 def cmd(*v):
  r=subprocess.run([hdc,'-t',a.serial,*v],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
  if r.returncode or '[Fail]' in r.stdout:raise RuntimeError(r.stdout+r.stderr)
  return r.stdout
 def dump(name):
  for attempt in range(5):
   m=re.search(r'/data/\S+\.json',cmd('shell','uitest','dumpLayout'))
   if m:break
   time.sleep(1)
  assert m,'No native UI hierarchy';raw=cmd('shell','cat',m.group());(out/(name+'.json')).write_text(raw,'utf8')
  def walk(n):return [n.get('attributes',{})]+sum([walk(c) for c in n.get('children',[])],[])
  return walk(json.loads(raw))
 def capture(name):
  cmd('shell','uitest','screenCap','-p','/data/local/tmp/wiki-featured-offline.png');cmd('file','recv','/data/local/tmp/wiki-featured-offline.png',str(out/(name+'.png')))
 def home(name):
  cmd('shell','uitest','uiInput','keyEvent','1');time.sleep(1)
  for page in range(8):
   rows=dump(name+'-'+str(page))
   if any(r.get('id')=='wikipedia-featured-widget' and r.get('visible')=='true' for r in rows):return rows
   cmd('shell','uitest','uiInput','swipe','900','1200','180','1200','600');time.sleep(.5)
  raise AssertionError('Existing featured card not visible')
 def title(rows):
  values=[r['text'] for r in rows if r.get('id')=='featured-widget-title' and r.get('visible')=='true'];assert len(values)==1;return values[0]
 def refresh(name):
  result=tap_control(hdc,a.serial,'featured-widget-refresh',name,out/(name+'-before.json'));report['steps'].append(result);assert result['performed'];time.sleep(1)
 with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
  flock(lock,LOCK_EX)
  try:
   cmd('install','-r',str(production));cmd('shell','aa','start','-b',bundle,'-a','EntryAbility');rows=home('online');report['titleBefore']=title(rows);assert report['titleBefore']!='Featured article';capture('online')
   cmd('shell','aa','force-stop',bundle);cmd('install','-r',str(denied));info=cmd('shell','bm','dump','-n',bundle);(out/'installed-bundle.json').write_text(info,'utf8');assert 'ohos.permission.INTERNET' not in info;report['osInternetPermissionAbsent']=True
   cmd('shell','aa','start','-b',bundle,'-a','EntryAbility');home('denied');refresh('offline-refresh')
   deadline=time.monotonic()+100
   while time.monotonic()<deadline:
    rows=dump('offline-refreshed')
    if any(r.get('text')=='Saved article' for r in rows):break
    time.sleep(1)
   assert any(r.get('text')=='Saved article' for r in rows),'Refresh did not expose the failed-network cached state'
   assert title(rows)==report['titleBefore'];capture('offline');report['staleArticleRetained']=True
   cmd('shell','aa','force-stop',bundle);home('cold');refresh('cold-offline-refresh');time.sleep(3);rows=dump('cold-offline');assert title(rows)==report['titleBefore'];assert any(r.get('text')=='Saved article' for r in rows);capture('cold-offline');report['coldCacheRetained']=True;report['passed']=True
  except Exception as e:
   report['error']=str(e)
   try:dump('failure');capture('failure')
   except Exception:pass
   raise
  finally:
   cmd('shell','aa','force-stop',bundle)
   try:cmd('install','-r',str(production));report['productionPackageRestored']=True
   finally:(out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),'utf8')
 print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__':main()
