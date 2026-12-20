"""Read-only native onboarding of the complete, pinned Android reference app."""
from pathlib import Path
import argparse,hashlib,json,os,re,subprocess,sys,time,xml.etree.ElementTree as ET
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import android_sdk
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--probe',action='store_true');p.add_argument('--manual',action='store_true');p.add_argument('--continue-provider',action='store_true');a=p.parse_args()
out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
adb=str(android_sdk()/'platform-tools/adb.exe');package='io.element.android.x.debug'
receipt=json.loads((ROOT/'audits/native_dependency_migration_20261210/elementx-android-v1/report.json').read_text());artifact=next(item for item in receipt['artifacts'] if 'x86_64' in item['path']);apk=Path(artifact['path']);assert hashlib.sha256(apk.read_bytes()).hexdigest()==artifact['sha256']
report={'passed':False,'agentResult':False,'fullClientParity':False,'artifact':artifact,'steps':[]}
def command(*args):
 r=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90)
 if r.returncode:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout
def dump(name):
 remote='/data/local/tmp/elementx-'+str(os.getpid())+'.xml'
 for attempt in range(3):
  try:
   command('shell','rm','-f',remote)
   try:
    diagnostic=command('shell','uiautomator','dump',remote);(out/(name+'-dump-'+str(attempt)+'.txt')).write_text(diagnostic,encoding='utf8')
   except RuntimeError as error:(out/(name+'-dump-warning.txt')).write_text(str(error),encoding='utf8')
   text=command('shell','cat',remote);tree=ET.fromstring(text);(out/(name+'.xml')).write_text(text,encoding='utf8');return tree
  except Exception:
   if attempt==2:raise
   time.sleep(2)
def capture(name):
 command('shell','screencap','-p','/data/local/tmp/elementx-reference.png');command('pull','/data/local/tmp/elementx-reference.png',out/(name+'.png'))
def tap_text(text,name):
 tree=dump(name+'-before');matches=[n for n in tree.iter('node') if n.get('text')==text and n.get('enabled')=='true'];assert len(matches)==1,(text,len(matches))
 x1,y1,x2,y2=map(int,re.findall(r'\d+',matches[0].get('bounds')));command('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2));report['steps'].append({'text':text,'bounds':matches[0].get('bounds'),'realUi':True});time.sleep(3)
with lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 try:
  report['install']=command('install','-r',apk);assert 'Success' in report['install']
  command('shell','am','force-stop',package)
  report['launch']=command('shell','monkey','-p',package,'-c','android.intent.category.LAUNCHER','1');time.sleep(4)
  deadline=time.monotonic()+120;tree=None
  while time.monotonic()<deadline:
   try:tree=dump('welcome')
   except Exception:
    if time.monotonic()>=deadline:raise
    time.sleep(2);continue
   if any(n.get('package')==package and n.get('text') for n in tree.iter('node')):break
   time.sleep(2)
  capture('welcome')
  assert tree is not None,'No native UI tree'
  assert any(n.get('package')==package for n in tree.iter('node')),'Reference application did not launch'
  report['visibleTexts']=[n.get('text') for n in tree.iter('node') if n.get('text')]
  assert report['visibleTexts'],'Reference application did not finish initial loading'
  if a.manual:
   tap_text('Sign in manually','manual-sign-in');tree=dump('manual-entry');capture('manual-entry');report['manualTexts']=[n.get('text') for n in tree.iter('node') if n.get('text')]
   if a.continue_provider:
    tap_text('Continue','provider-continue');time.sleep(4);tree=dump('provider-login');capture('provider-login');report['loginTexts']=[n.get('text') for n in tree.iter('node') if n.get('text')]
  report['probe']=a.probe
  if not a.probe:
   assert a.manual and a.continue_provider
   assert any('support sliding sync' in text for text in report['loginTexts'])
   tap_text('Cancel','unsupported-cancel');command('shell','input','keyevent','4');time.sleep(2)
   tree=dump('unsupported-return');capture('unsupported-return');assert any(n.get('text')=='Sign in manually' for n in tree.iter('node'))
   report['scenarios']=['original-manual-onboarding','live-homeserver-compatibility-check','unsupported-sliding-sync-rejected','native-return'];report['signedIn']=False;report['passed']=True
 except Exception as error:
  report['error']=str(error)
  try:dump('failure');capture('failure')
  except Exception:pass
  raise
 finally:
  command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report))
