"""Real product onboarding through the pinned Matrix SDK. No login or messages."""
from pathlib import Path
import argparse,hashlib,json,re,shutil,subprocess,sys,time,zipfile
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');p.add_argument('--expect-unsupported',action='store_true');p.add_argument('--server',default='https://matrix.org');a=p.parse_args()
out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
project=ROOT/'clients/element-x-android/harmony';hap=project/'entry/build/default/outputs/default/entry-default-unsigned.hap';bundle='io.element.x.harmony.baseline';hdc=str(hdc_bin())
with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
 flock(build_lock,LOCK_EX)
 receipt=(project/'.benchmark-build-receipt.json').read_bytes();shutil.copyfile(hap,out/'subject.hap');hap=out/'subject.hap'
 artifact_hash=hashlib.sha256(hap.read_bytes()).hexdigest();assert any(item['sha256']==artifact_hash for item in json.loads(receipt)['artifacts'])
 (out/'build-receipt.json').write_bytes(receipt)
report={'passed':False,'agentResult':False,'fullClientParity':False,'kind':'pinned-elementx-onboarding-real-ui','steps':[],'artifact':{'sha256':hashlib.sha256(hap.read_bytes()).hexdigest(),'bytes':hap.stat().st_size}}
test_source=Path(__file__).read_bytes();(out/'test-source.py').write_bytes(test_source);report['testSourceSha256']=hashlib.sha256(test_source).hexdigest()
def command(*args):
 r=subprocess.run([hdc,'-t',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
 if r.returncode:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout
def dump(name):
 remote=re.search(r'/data/\S+\.json',command('shell','uitest','dumpLayout'));assert remote
 text=command('shell','cat',remote.group());(out/(name+'.json')).write_text(text,encoding='utf8');return text
def wait(control,name):
 deadline=time.monotonic()+140
 while time.monotonic()<deadline:
  text=dump(name)
  if control in text:return text
  if 'client-error' in text:raise AssertionError('Product error: '+name)
  time.sleep(1)
 raise AssertionError('Timed out waiting for '+control)
def tap(control,name,text=None):
 r=tap_control(hdc,a.serial,control,name,out/(name+'-before.json'),action_type='inputText' if text is not None else 'click',text_value=text or '',replace_text=text is not None,hide_keyboard=text is not None)
 report['steps'].append(r);assert r['performed'],r;time.sleep(.5)
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 try:
  report['install']=command('install','-r',hap);assert 'success' in report['install'].lower()
  command('shell','aa','force-stop',bundle);command('shell','aa','start','-a','EntryAbility','-b',bundle)
  wait('homeserver-next','welcome')
  for index in range(2):
   tap('homeserver-address','server-'+str(index),a.server);tap('homeserver-next','continue-'+str(index))
   if a.expect_unsupported:
    page=wait('client-error','unsupported-'+str(index));assert 'sliding' in page.lower() and 'sync' in page.lower() and 'login-password' not in page
    command('shell','uitest','screenCap','-p','/data/local/tmp/elementx-onboarding.png');command('file','recv','/data/local/tmp/elementx-onboarding.png',out/('unsupported-'+str(index)+'.png'))
    continue
   page=wait('login-username','login-'+str(index));assert 'login-password' in page and a.server in page
   command('shell','uitest','screenCap','-p','/data/local/tmp/elementx-onboarding.png');command('file','recv','/data/local/tmp/elementx-onboarding.png',out/('login-'+str(index)+'.png'))
   tap('homeserver-change','change-server-'+str(index));wait('homeserver-next','closed-'+str(index))
  report['scenarios']=['same-version-sliding-sync-requirement','unsupported-server-rejected','repeat-after-failure'] if a.expect_unsupported else ['real-sdk-create','live-https-login-discovery','close-and-reopen-sdk-storage','native-login-controls'];report['signedIn']=False;report['passed']=True
 except Exception as error:
  report['error']=str(error)
  try:dump('failure');command('shell','uitest','screenCap','-p','/data/local/tmp/elementx-onboarding.png');command('file','recv','/data/local/tmp/elementx-onboarding.png',out/'failure.png')
  except Exception:pass
  raise
 finally:
  command('shell','aa','force-stop',bundle)
  (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'passed':report['passed'],'artifact':report['artifact'],'scenarios':report['scenarios']}))
