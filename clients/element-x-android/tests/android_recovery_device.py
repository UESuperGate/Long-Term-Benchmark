"""Original Android app restores alice cross-signing with Harmony recovery key."""
import argparse,hashlib,json,pathlib,re,subprocess,sys,time,xml.etree.ElementTree as ET
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import android_sdk
p=argparse.ArgumentParser();p.add_argument('--handoff',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--handoff-timeout',type=int,default=600);a=p.parse_args()
out=a.evidence.resolve()
if out.exists():
    if any(out.iterdir()) and not (out/'test-source.py').exists():
        raise SystemExit('Evidence directory already has content: '+str(out))
else:
    out.mkdir(parents=True)
adb=str(android_sdk()/'platform-tools/adb.exe');package='io.element.android.x.debug'
report={'passed':False,'agentResult':False,'fullClientParity':False,'feature':'android-dual-recovery-restore','steps':[]}
password=(ROOT/'_sources/integration-services/private/matrix-alice-password.txt').read_text().strip();redactions=[password]
def safe(text):
 for secret in redactions:
  if secret:text=text.replace(secret,'[redacted]')
 return text
def command(*args):
 r=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90)
 if r.returncode:raise RuntimeError(safe(r.stdout+r.stderr))
 return r.stdout
def dump(name):
 remote='/data/local/tmp/element-dual-recovery.xml'
 for attempt in range(4):
  try:
   command('shell','uiautomator','dump',remote);text=command('shell','cat',remote);tree=ET.fromstring(text);(out/(name+'.xml')).write_text(safe(text),encoding='utf8');return tree
  except Exception:
   if attempt==3:raise
   time.sleep(1)
def capture(name):
 command('shell','screencap','-p','/data/local/tmp/element-dual-recovery.png');command('pull','/data/local/tmp/element-dual-recovery.png',out/(name+'.png'))
def click(node,name):
 x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds')));assert x2>x1 and y2>y1
 command('shell','input','tap',(x1+x2)//2,(y1+y2)//2);report['steps'].append({'action':name,'bounds':node.get('bounds'),'realUi':True});time.sleep(2)
def tap_text(text,name):
 tree=dump(name+'-before');matches=[n for n in tree.iter('node') if n.get('text')==text and n.get('enabled')=='true']
 assert matches,(text,'missing')
 # Prefer the clickable parent/button when Compose nests Text inside a clickable View.
 target=matches[0]
 parents={child:parent for parent in tree.iter() for child in parent}
 cur=target
 while cur is not None:
  if cur.get('clickable')=='true':
   target=cur;break
  cur=parents.get(cur)
 click(target,name)
def fill(identifier,value,name):
 tree=dump(name+'-before');node=next(n for n in tree.iter('node') if n.get('resource-id')==identifier)
 x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds')))
 command('shell','input','tap',(x1+x2)//2,(y1+y2)//2);time.sleep(.4)
 command('shell','input','keycombination','113','29');command('shell','input','keyevent','67')
 # adb input text uses %s for spaces.
 encoded=value.replace(' ','%s').replace('&','\\&')
 command('shell','input','text',encoded);command('shell','input','keyevent','4');time.sleep(1)
 report['steps'].append({'field':identifier,'realUi':True})
def texts(tree):
 return [n.get('text') for n in tree.iter('node') if n.get('text')]
def wait_any(candidates,name,timeout=180):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump(name);found=[t for t in texts(tree) if t in candidates]
  if found:return tree,found[0]
  time.sleep(2)
 raise AssertionError('None of native texts appeared: '+','.join(candidates))
def foreground():
 try:command('shell','am','start','-n',package+'/io.element.android.x.MainActivity')
 except Exception:command('shell','monkey','-p',package,'-c','android.intent.category.LAUNCHER','1')
 time.sleep(4)
def on_app(tree):
 return any(n.get('package')==package for n in tree.iter('node'))
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
try:
 deadline=time.monotonic()+a.handoff_timeout
 while not a.handoff.exists():
  parent=a.handoff.with_name('report.json')
  if parent.exists():
   completed=json.loads(parent.read_text(encoding='utf8'));assert not completed.get('error'),'Harmony run ended before handoff: '+str(completed.get('error'))
  assert time.monotonic()<deadline,'Harmony handoff not available';time.sleep(2)
 handoff=json.loads(a.handoff.read_text(encoding='utf8'));report['handoffFeature']=handoff.get('feature');report['handoffUserId']=handoff.get('userId')
 recovery_key=handoff.get('recoveryKey') or ''
 assert recovery_key and len(recovery_key.replace(' ',''))>=20,'Recovery key missing from handoff'
 redactions.append(recovery_key)
except Exception as error:
 report['error']=safe(str(error));(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8');raise
with lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 try:
  receipt=json.loads((ROOT/'audits/native_dependency_migration_20261210/elementx-android-v1/report.json').read_text());artifact=next(x for x in receipt['artifacts'] if 'x86_64' in x['path']);assert hashlib.sha256(pathlib.Path(artifact['path']).read_bytes()).hexdigest()==artifact['sha256'];report['artifact']=artifact
  for port in ['18769','18770']:command('reverse','tcp:'+port,'tcp:'+port)
  try:command('shell','pm','enable',package)
  except Exception:pass
  # Same-account restore requires a clean alice session (Bob dual sessions must not linger).
  report['clear']=command('shell','pm','clear',package)
  command('shell','am','force-stop',package);foreground();time.sleep(4)
  deadline=time.monotonic()+120;tree=None
  while time.monotonic()<deadline:
   try:tree=dump('welcome')
   except Exception:
    if time.monotonic()>=deadline:raise
    time.sleep(2);continue
   if any(n.get('package')==package and n.get('text') for n in tree.iter('node')):break
   foreground();time.sleep(2)
  capture('welcome');assert tree is not None and on_app(tree),'Reference application did not launch'
  tap_text('Sign in manually','manual-sign-in')
  tap_text('Change account provider','change-provider')
  tap_text('Other','custom-provider')
  tree=dump('provider-form');capture('provider-form')
  field=next(n for n in tree.iter('node') if n.get('resource-id')=='change_server-server')
  x1,y1,x2,y2=map(int,re.findall(r'\d+',field.get('bounds')))
  command('shell','input','tap',(x1+x2)//2,(y1+y2)//2);command('shell','input','text','http://127.0.0.1:18769');command('shell','input','keyevent','4');time.sleep(3)
  dump('provider-entered');capture('provider-entered')
  tap_text('127.0.0.1:18769','provider-result');tap_text('Continue','provider-continue');time.sleep(8)
  dump('provider-login');capture('provider-login')
  fill('login-email_username','alice','username');fill('login-password',password,'password');tap_text('Continue','sign-in');time.sleep(12)
  # Drain optional FTUE sheets, then take recovery-key path (do not Skip verification).
  deadline=time.monotonic()+240;entered_recovery=False;confirmed=False
  while time.monotonic()<deadline:
   tree=dump('post-login-flow')
   if not on_app(tree):foreground();continue
   labels=set(texts(tree))
   if 'Device verified' in labels:
    tap_text('Continue','verified-continue');continue
   if 'Allow notifications and never miss a message' in labels:
    tap_text('OK','enable-notifications');tree=dump('notification-permission')
    if any(n.get('text')=='Allow' for n in tree.iter('node')):tap_text('Allow','allow-notifications')
    continue
   if any(t.startswith('Help improve Element X') for t in labels if t):
    tap_text('Not now','decline-analytics');continue
   if "Confirm that it's you" in labels and 'Enter recovery key' in labels and not entered_recovery:
    tap_text('Enter recovery key','enter-recovery-key');entered_recovery=True;continue
   if 'Enter your recovery key' in labels or any(n.get('resource-id')=='verification-recovery_key' for n in tree.iter('node')):
    field=next((n for n in tree.iter('node') if n.get('resource-id')=='verification-recovery_key'),None)
    if field is None:
     field=next((n for n in tree.iter('node') if n.get('class')=='android.widget.EditText'),None)
    assert field is not None,'Recovery key field missing'
    x1,y1,x2,y2=map(int,re.findall(r'\d+',field.get('bounds')))
    command('shell','input','tap',(x1+x2)//2,(y1+y2)//2);time.sleep(.4)
    command('shell','input','keycombination','113','29');command('shell','input','keyevent','67')
    encoded=recovery_key.replace(' ','%s')
    command('shell','input','text',encoded);time.sleep(1)
    dump('recovery-key-entered');capture('recovery-key-entered')
    # Continue may be disabled until key validates length; tap when enabled.
    cont=None
    for _ in range(10):
     tree=dump('recovery-continue-poll')
     cont=[n for n in tree.iter('node') if n.get('text')=='Continue' and n.get('enabled')=='true']
     if cont:break
     time.sleep(1)
    assert cont,'Continue not enabled after entering recovery key'
    # Click the clickable ancestor of Continue text.
    parents={child:parent for parent in tree.iter() for child in parent}
    target=cont[0];cur=target
    while cur is not None:
     if cur.get('clickable')=='true':
      target=cur;break
     cur=parents.get(cur)
    click(target,'recovery-continue')
    report['androidEnteredRecoveryKey']=True
    # Success surfaces: "Recovery key confirmed", or identity FTUE "Device verified"
    # (Element X v0.5.0 after recover), then optional notifications/analytics → Chats.
    for _ in range(40):
     tree=dump('recovery-result');labels=set(texts(tree));descs={(n.get('content-desc') or '') for n in tree.iter('node')};capture('recovery-result')
     if 'Incorrect recovery key' in labels:
      report['recoveryResultTexts']=sorted(labels)
      raise AssertionError('Android rejected Harmony recovery key')
     if 'Recovery key confirmed' in labels or 'Device verified' in labels or 'Success' in descs:
      report['recoveryResultTexts']=sorted(labels)
      report['androidRecoverySuccessUi']=True
      if 'Device verified' in labels:report['androidDeviceVerified']=True
      if 'Continue' in labels:
       tap_text('Continue','recovery-success-continue')
      confirmed=True;break
     if 'Chats' in labels and 'Setting up your account.' not in labels:
      confirmed=True;report['reachedChatsAfterRecovery']=True;break
     if 'Allow notifications and never miss a message' in labels:
      tap_text('OK','enable-notifications-after');continue
     if any(t.startswith('Help improve Element X') for t in labels if t):
      tap_text('Not now','decline-analytics-after');continue
     time.sleep(2)
    else:
     raise AssertionError('Recovery confirmation UI did not settle')
    break
   if 'Chats' in labels and 'Setting up your account.' not in labels and entered_recovery:
    confirmed=True;break
   time.sleep(2)
  assert entered_recovery,'Identity confirmation Enter recovery key path missing'
  assert confirmed,'Android recovery restore did not complete'
  def drain_ftue(tree,prefix):
   labels=set(texts(tree))
   # In-app Element notification opt-in → then OS runtime permission.
   if 'Allow notifications and never miss a message' in labels:
    if 'Not now' in labels:tap_text('Not now',prefix+'-notifications-skip')
    else:tap_text('OK',prefix+'-notifications-ok')
    return True
   if any('send you notifications' in (t or '') for t in labels) or 'Allow Element X dbg to send you notifications?' in labels:
    if 'Don’t allow' in labels or "Don't allow" in labels:
     deny=next(n for n in tree.iter('node') if n.get('text') in ["Don’t allow","Don't allow"] and n.get('enabled')=='true')
     click(deny,prefix+'-notifications-deny');return True
    if 'Allow' in labels:tap_text('Allow',prefix+'-notifications-allow');return True
   if any(t.startswith('Help improve Element X') for t in labels if t):
    tap_text('Not now',prefix+'-analytics');return True
   if 'Device verified' in labels and 'Continue' in labels:
    tap_text('Continue',prefix+'-device-verified');return True
   return False
  # Settle on Chats as the restore success surface.
  deadline=time.monotonic()+180
  while time.monotonic()<deadline:
   tree=dump('authenticated')
   if not on_app(tree):foreground();continue
   if drain_ftue(tree,'auth'):continue
   labels=set(texts(tree))
   if 'Chats' in labels and 'Setting up your account.' not in labels:
    capture('authenticated');report['signedIn']=True;break
   time.sleep(2)
  else:
   raise AssertionError('Authenticated Chats screen missing after recovery')
  # Cold restart should keep the restored session without re-prompting for the recovery key.
  command('shell','am','force-stop',package);foreground();time.sleep(8)
  deadline=time.monotonic()+180
  while time.monotonic()<deadline:
   tree=dump('cold-restored')
   if not on_app(tree):foreground();continue
   if drain_ftue(tree,'cold'):continue
   labels=set(texts(tree))
   if "Confirm that it's you" in labels and 'Enter recovery key' in labels:
    raise AssertionError('Cold start still demands recovery key after restore')
   if 'Chats' in labels and 'Setting up your account.' not in labels:
    capture('cold-restored');report['androidColdSessionAfterRecovery']=True;break
   time.sleep(2)
  else:
   raise AssertionError('Cold restored Chats missing')
  report['passed']=True
  a.handoff.with_name('android-ready.json').write_text(json.dumps({'passed':True,'androidEnteredRecoveryKey':True,'androidColdSessionAfterRecovery':True,'agentResult':False}),encoding='utf8')
 except Exception as error:
  report['error']=safe(str(error))
  try:dump('failure');capture('failure')
  except Exception:pass
  raise
 finally:
  command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
