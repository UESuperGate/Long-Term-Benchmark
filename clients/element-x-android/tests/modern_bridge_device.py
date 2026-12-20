"""Real modern product native adapter component; not complete task evidence."""
from pathlib import Path
import argparse,hashlib,json,re,subprocess,sys,time,shutil
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();hdc=str(hdc_bin());bundle=json.loads((project/'AppScope/app.json5').read_text(encoding='utf8'))['app']['bundleName']
assert bundle.startswith('io.element.x.harmony.modern.'), 'Use a separate modern SDK component bundle'
(out/'test-source.py').write_bytes(Path(__file__).read_bytes())
report={'bundle':bundle,'testSourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'passed':False,'agentResult':False,'fullClientParity':False,'kind':'modern-product-native-bridge-component','completeTaskPass':False}
def command(*args):
 r=subprocess.run([hdc,'-t',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=120);assert r.returncode==0,r.stdout+r.stderr;return r.stdout
with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
 flock(lock,LOCK_EX)
 receipt=json.loads((project/'.benchmark-build-receipt.json').read_text());hap=project/'entry/build/default/outputs/default/entry-default-unsigned.hap';digest=hashlib.sha256(hap.read_bytes()).hexdigest();assert any(x['sha256']==digest for x in receipt['artifacts']);shutil.copy2(hap,out/'subject.hap');report['artifactSha256']=digest
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 existed_before=None
 attempted=False
 def installed():return bool(re.search(r'^\s*'+re.escape(bundle)+r'\s*$',command('shell','bm','dump','-a'),re.M))
 try:
  existed_before=installed();report['packageExistedBefore']=existed_before
  assert not existed_before,'Refusing to replace a pre-existing application'
  attempted=True
  report['install']=command('install','-r',out/'subject.hap');assert 'success' in report['install'].lower(),report['install'];command('shell','aa','force-stop',bundle);report['launch']=command('shell','aa','start','-a','EntryAbility','-b',bundle);time.sleep(3)
  action=tap_control(hdc,a.serial,'modern-run','run',out/'before.json',action_type='click');report['action']=action;assert action['performed']
  deadline=time.monotonic()+150
  while time.monotonic()<deadline:
   remote=re.search(r'/data/\S+\.json',command('shell','uitest','dumpLayout'));assert remote
   text=command('shell','cat',remote.group());(out/'result.json').write_text(text,encoding='utf8')
   if 'PASS product bridge' in text:report['passed']=True;break
   if 'FAIL ' in text:raise AssertionError(text)
   time.sleep(1)
  assert report['passed'],'Component timeout'
 except Exception as e:report['error']=str(e)
 finally:
  if existed_before is False:
   try:
    present=installed();report['presentAfterTest']=present
    if present and attempted:
     command('shell','aa','force-stop',bundle);report['cleanup']=command('uninstall',bundle)
    report['absenceVerified']=not installed()
    if not report['absenceVerified']:report['passed']=False;report['cleanupError']='Package remains installed after cleanup'
   except Exception as e:report['absenceVerified']=False;report['passed']=False;report['cleanupError']=str(e)
  else:report['absenceVerified']=False;report['cleanupScope']='Pre-existing or unknown package status; no uninstall authorized'
  (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
