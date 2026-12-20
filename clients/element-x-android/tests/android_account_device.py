"""Native UI regressions of the complete, pinned Android reference app."""
from pathlib import Path
from contextlib import ExitStack
import argparse,base64,hashlib,json,os,re,shlex,subprocess,sys,time,urllib.request,xml.etree.ElementTree as ET
from urllib.error import HTTPError
from urllib.parse import quote
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import android_sdk
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--probe',action='store_true');p.add_argument('--manual',action='store_true');p.add_argument('--continue-provider',action='store_true');p.add_argument('--resume',action='store_true');p.add_argument('--build-report',type=Path,default=ROOT/'audits/native_dependency_migration_20261210/elementx-android-v1/report.json');p.add_argument('--isolated-install',action='store_true');p.add_argument('--identity-reset-user')
p.add_argument('--pinned',action='store_true',help='Check the v0.5.3 native pinned messages UI against a private Matrix room')
p.add_argument('--pinned-base',action='store_true',help='Check v0.5.1 opens the same pinned room without the v0.5.3 controls')
p.add_argument('--deactivation-user',help='Use only a dedicated ltbdeact test account for account deactivation')
p.add_argument('--deactivation-base',action='store_true',help='Verify v0.6.1 keeps sign-out but hides deactivation')
p.add_argument('--legacy-sliding-sync',action='store_true',help='Set the original developer preference in a fresh test install for the private legacy-only server')
p.add_argument('--read-status',action='store_true',help='Check the original v0.5.0 unread room context menu and opening a marked room')
p.add_argument('--receipt-privacy',action='store_true',help='Check the original Share presence switch and a private room receipt')
p.add_argument('--presence-indicators',action='store_true',help='Also compare displayed receipts and incoming typing across the native setting')
p.add_argument('--group-presence',action='store_true',help='Compare the original receipt details with three room members')
p.add_argument('--receipt-profile-actions',action='store_true',help='Focus the original receipt profile scenario on server-backed block and direct room actions')
p.add_argument('--profile-avatar',action='store_true',help='Compare the frozen Android profile with a room-only avatar')
p.add_argument('--profile-block-filter',action='store_true',help='Compare the original filtering of actual messages after block and unblock')
p.add_argument('--wrong-password',action='store_true',help='Verify one deliberate login rejection before valid sign-in')
a=p.parse_args()
if a.presence_indicators and not a.receipt_privacy:p.error('--presence-indicators requires --receipt-privacy')
if a.group_presence and not a.presence_indicators:p.error('--group-presence requires --presence-indicators')
if a.receipt_profile_actions and (not a.group_presence or a.read_status):p.error('--receipt-profile-actions requires --group-presence and runs separately from --read-status')
if a.profile_avatar and not a.receipt_profile_actions:p.error('--profile-avatar requires --receipt-profile-actions')
if a.profile_block_filter and (not a.receipt_profile_actions or a.profile_avatar):
 p.error('--profile-block-filter requires --receipt-profile-actions and runs separately from the avatar comparison')
read_fixture=a.read_status or a.receipt_privacy
if a.wrong_password and (not a.isolated_install or not a.manual or not a.continue_provider or
                         a.resume or a.probe or a.identity_reset_user or a.deactivation_user or
                         a.pinned or a.pinned_base or read_fixture):
 p.error('--wrong-password requires a fresh isolated manual login with the default test account')
if a.resume and a.isolated_install:p.error('--resume requires an existing test installation')
if a.identity_reset_user and (not a.isolated_install or not re.fullmatch(r'ltbreset[a-f0-9]{8}',a.identity_reset_user)):
 p.error('--identity-reset-user requires an isolated installation and a dedicated ltbreset test account')
if a.pinned and a.pinned_base:p.error('Select the pinned feature or the base comparison')
if (a.pinned or a.pinned_base) and (not a.isolated_install or not a.manual or not a.continue_provider or a.probe or a.identity_reset_user):
 p.error('Pinned regression requires the isolated manual sign-in flow')
if a.deactivation_base and not a.deactivation_user:p.error('--deactivation-base requires a disposable account')
if a.deactivation_user and (not re.fullmatch(r'ltbdeact[a-f0-9]{8}',a.deactivation_user) or not a.isolated_install or not a.manual or not a.continue_provider or a.probe or a.identity_reset_user or a.pinned or a.pinned_base):
 p.error('Account deactivation regression requires the isolated manual sign-in flow and a dedicated ltbdeact account')
if a.legacy_sliding_sync and not a.deactivation_user:
 p.error('--legacy-sliding-sync requires a dedicated isolated v0.6.1 or v0.6.3 comparison')
if read_fixture and (not a.isolated_install or not a.manual or not a.continue_provider or a.probe or a.identity_reset_user or
                      a.deactivation_user or a.pinned or a.pinned_base):
 p.error('Read-state tests require the standalone isolated manual login flow')
out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
sdk=android_sdk();adb=str(sdk/'platform-tools/adb.exe');package='io.element.android.x.debug'
receipt=json.loads(a.build_report.read_text());assert receipt['passed'] and receipt['variant']=='gplayDebug'
if a.pinned:assert receipt['androidCommit']=='eff868ddf9e1caef8182e55ac59054e81526a68f','Use the frozen v0.5.3 reference'
if a.pinned_base:assert receipt['androidCommit']=='4ecc9f46b6627f89184d66b758094a7c4a24c258','Use the frozen v0.5.1 reference'
if read_fixture or a.wrong_password:assert receipt['androidCommit']=='5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6','Use the frozen v0.5.0 reference'
if a.deactivation_user:
 expected='da57b0416b2cac420116ca995fdb4b835d8e80f7' if a.deactivation_base else 'cec945cd07c639f8bbae886d76817f750d414709'
 assert receipt['androidCommit']==expected,'Use the frozen original Android deactivation reference'
artifact=next(item for item in receipt['artifacts'] if 'x86_64' in item['path']);apk=Path(artifact['path']);assert hashlib.sha256(apk.read_bytes()).hexdigest()==artifact['sha256']
aapt=sorted((sdk/'build-tools').glob('*/aapt.exe'))[-1]
badging=subprocess.check_output([str(aapt),'dump','badging',str(apk)],encoding='utf8',errors='replace')
assert re.search(r"^package: name='"+re.escape(package)+r"'",badging,re.MULTILINE), 'Unexpected reference package'
launcher=re.search(r"^launchable-activity: name='([^']+)'",badging,re.MULTILINE)
assert launcher,'The reference APK does not declare a launcher activity'
component=package+'/'+launcher.group(1)
report={'passed':False,'agentResult':False,'fullClientParity':False,'androidCommit':receipt['androidCommit'],'artifact':artifact,'launcherComponent':component,'steps':[]}
(out/'build-receipt.json').write_bytes(a.build_report.read_bytes())
(out/'test-source.py').write_bytes(Path(__file__).read_bytes())
account=a.identity_reset_user or a.deactivation_user or 'bob'
password=(ROOT/f'_sources/integration-services/private/matrix-{account}-password.txt').read_text().strip()
def safe(text):return text.replace(password,'[redacted]')
def command(*args):
 r=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90)
 if r.returncode:raise RuntimeError(safe(r.stdout+r.stderr))
 return r.stdout
def seed_legacy_sliding_sync():
 # Generated with PreferencesProto from the frozen client's DataStore 1.0.0 dependency.
 payload=bytes.fromhex('0a1e0a1875736553696d706c6966696564536c6964696e6753796e6312020800')
 destination='files/datastore/elementx_preferences.preferences_pb'
 inner='mkdir -p files/datastore && test ! -e '+destination+' && cat > '+destination
 encoded=base64.b64encode(payload).decode('ascii')
 command('shell','printf %s '+shlex.quote(encoded)+' | base64 -d | run-as '+package+' sh -c '+shlex.quote(inner))
 readback=subprocess.check_output([adb,'-s',a.serial,'exec-out','run-as',package,'cat',destination],timeout=30)
 assert readback==payload,f'The fresh original DataStore preference did not match the {len(payload)}-byte fixture (read {len(readback)} bytes)'
 report['androidConfigurationFixture']={'originalPreference':'useSimplifiedSlidingSync','value':False,
  'dataStoreVersion':'1.0.0','onDeviceSha256':hashlib.sha256(readback).hexdigest(),'scope':'private legacy-only homeserver'}
def launch_reference():
 command('shell','am','force-stop',package)
 result=command('shell','am','start','-W','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-n',component)
 report.setdefault('launchAttempts',[]).append(result)
 assert 'Status: ok' in result and package+'/' in result, 'Android did not activate the reference launcher activity'
 return result
def dump(name):
 remote='/data/local/tmp/elementx-'+str(os.getpid())+'.xml'
 for attempt in range(3):
  try:
   command('shell','rm','-f',remote)
   try:
    diagnostic=command('shell','uiautomator','dump',remote);(out/(name+'-dump-'+str(attempt)+'.txt')).write_text(diagnostic,encoding='utf8')
   except RuntimeError as error:(out/(name+'-dump-warning.txt')).write_text(str(error),encoding='utf8')
   text=command('shell','cat',remote);tree=ET.fromstring(text);(out/(name+'.xml')).write_text(safe(text),encoding='utf8');return tree
  except Exception:
   if attempt==2:raise
   time.sleep(2)
def capture(name):
 command('shell','screencap','-p','/data/local/tmp/elementx-reference.png');command('pull','/data/local/tmp/elementx-reference.png',out/(name+'.png'))
def tap_text(text,name,timeout=0):
 deadline=time.monotonic()+timeout
 while True:
  tree=dump(name+'-before');matches=[n for n in tree.iter('node') if n.get('text')==text and n.get('enabled')=='true']
  if len(matches)==1 or time.monotonic()>=deadline:break
  time.sleep(1)
 assert len(matches)==1,(text,len(matches))
 x1,y1,x2,y2=map(int,re.findall(r'\d+',matches[0].get('bounds')));command('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2));report['steps'].append({'text':text,'bounds':matches[0].get('bounds'),'realUi':True});time.sleep(3)
def wait_field(identifier,name,timeout=45):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump(name)
  node=next((n for n in tree.iter('node') if n.get('resource-id')==identifier and n.get('enabled')=='true'),None)
  if node is not None:return tree,node
  time.sleep(1)
 raise AssertionError('Missing enabled Android input: '+identifier)

def fill(identifier,value,name,verify_text=False,verify_password_length=False):
 _,node=wait_field(identifier,name+'-before');x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds')))
 command('shell','input','tap',(x1+x2)//2,(y1+y2)//2);time.sleep(.8)
 for _ in range(3):
  if verify_password_length:
   _,field=wait_field(identifier,name+'-before-clear')
   assert field.get('password')=='true','Expected a masked native password input'
   previous_length=len(field.get('text') or '')
   if previous_length:command('shell','input','keyevent','123',*(['67']*previous_length))
  else:
   command('shell','input','keycombination','113','29');command('shell','input','keyevent','67')
  if verify_text or verify_password_length:
   for offset in range(0,len(value),5):
    command('shell','input','text',value[offset:offset+5])
    time.sleep(.15)
  else:
   command('shell','input','text',value)
  if not verify_text and not verify_password_length:break
  _,typed=wait_field(identifier,name+'-typed')
  if verify_text and typed.get('text')==value:break
  if verify_password_length and typed.get('password')=='true' and len(typed.get('text') or '')==len(value):break
 else:raise AssertionError('Android did not enter the complete field: '+identifier)
 command('shell','input','keyevent','4');time.sleep(1);report['steps'].append({'field':identifier,'realUi':True})
def identity_reset():
 opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
 uid='@'+account+':127.0.0.1:18769';token=''
 def api(path,body):
  headers={'Content-Type':'application/json'}
  if token:headers['Authorization']='Bearer '+token
  request=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,json.dumps(body).encode(),headers)
  with opener.open(request,timeout=15) as response:return json.load(response)
 def key():
  result=api('/keys/query',{'device_keys':{uid:[]}})
  return next(iter(result.get('master_keys',{}).get(uid,{}).get('keys',{}).values()),'')
 def password_screen(name):
  tree=dump(name)
  assert any(n.get('text')=='Enter your account password to continue' for n in tree.iter('node'))
  return tree
 def submit_password(value,name):
  tree=password_screen(name+'-password')
  fields=[n for n in tree.iter('node') if n.get('class')=='android.widget.EditText' and n.get('password')=='true']
  assert len(fields)==1,'Expected one native identity reset password field'
  x1,y1,x2,y2=map(int,re.findall(r'\d+',fields[0].get('bounds')))
  command('shell','input','tap',(x1+x2)//2,(y1+y2)//2)
  command('shell','input','keycombination','113','29');command('shell','input','keyevent','67')
  command('shell','input','text',value);command('shell','input','keyevent','4');tap_text('Reset identity',name)
 token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':account},'password':password,
                     'initial_device_display_name':'Private reset regression observer'})['access_token']
 try:
  before=key();assert before,'Seed the one-time account with an encryption identity before Android reset'
  tap_text("Can't confirm?",'identity-reset-recovery-entry')
  tap_text('Continue','open-reset-warning');tap_text('Cancel','cancel-reset-warning');assert key()==before
  report['cancelledBeforeMutation']=True
  tap_text('Continue','reopen-reset-warning');tap_text('Yes, reset now','confirm-identity-reset')
  password_screen('password-before-cancel');command('shell','input','keyevent','4')
  tree=dump('returned-from-password');assert any((n.get('text') or '').startswith('Reset your identity in case') for n in tree.iter('node'))
  assert key()==before;report['cancelledDuringAuthentication']=True
  tap_text('Continue','open-warning-after-auth-cancel');tap_text('Yes, reset now','reconfirm-identity-reset')
  submit_password('incorrect-private-password','submit-incorrect-reset-password')
  deadline=time.monotonic()+30
  while time.monotonic()<deadline:
   tree=dump('incorrect-reset-password-rejected')
   if any('Please check your account password' in (n.get('text') or '') for n in tree.iter('node')):break
   time.sleep(.5)
  else:raise AssertionError('The reset screen did not show the native password error')
  assert key()==before;report['incorrectPasswordPreservedIdentity']=True
  submit_password(password,'submit-identity-reset')
  deadline=time.monotonic()+50
  while time.monotonic()<deadline:
   after=key()
   if after and after!=before:break
   time.sleep(1)
  else:raise AssertionError('The private homeserver did not publish a new cross-signing master key')
  report['serverMasterKeyChanged']=True
 finally:
  for attempt in range(3):
   try:
    api('/logout',{});report['observerLoggedOut']=True;break
   except HTTPError as error:
    if error.code==401 and json.load(error).get('errcode')=='M_UNKNOWN_TOKEN':
     report['observerLoggedOut']=True;break
    raise
   except ConnectionResetError:
    if attempt==2:raise
    time.sleep(.5)
def wait_chats(name):
 deadline=time.monotonic()+180
 while time.monotonic()<deadline:
  tree=dump(name);texts=[n.get('text') for n in tree.iter('node') if n.get('text')]
  if 'Incorrect username and/or password' in texts:raise AssertionError('The original Android client rejected the local test sign-in')
  if 'Chats' in texts and 'Setting up your account.' not in texts:return tree
  time.sleep(3)
 raise AssertionError('Authenticated account did not finish initial sync')
def bounds(node):
 return tuple(map(int,re.findall(r'\d+',node.get('bounds',''))))

def find(label,name,scroll=False,timeout=45):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump(name+'-before')
  for node in tree.iter('node'):
   if label in (node.get('text'),node.get('content-desc'),node.get('resource-id')) and node.get('enabled')=='true':
    box=bounds(node)
    if len(box)==4 and box[0]<box[2] and box[1]<box[3]:return tree,node
  if scroll:
   surface=next((node for node in tree.iter('node') if node.get('scrollable')=='true'),None)
   if surface is not None:
    left,top,right,bottom=bounds(surface);x=(left+right)//2
    command('shell','input','swipe',x,bottom-(bottom-top)//5,x,top+(bottom-top)//5,450)
  time.sleep(1)
 raise AssertionError('Missing Android UI control: '+label)

def press(node,name,hold=False):
 left,top,right,bottom=bounds(node);x=(left+right)//2;y=(top+bottom)//2
 if hold:command('shell','input','swipe',x,y,x,y,700)
 else:command('shell','input','tap',x,y)
 report['steps'].append({'name':name,'bounds':node.get('bounds'),'realUi':True,'longPress':hold});time.sleep(1)

def click(label,name,scroll=False):
 _,node=find(label,name,scroll);press(node,name)

def open_settings():
 tree=dump('settings-onboarding-state')
 if any(node.get('text')=='Set up recovery' for node in tree.iter('node')):
  click('Close','dismiss-recovery-education-in-isolated-fixture')
  report['recoveryEducationDismissedInIsolatedFixture']=True
 click('home_screen-settings','open-settings')

def pinned_messages(base):
 def turn_on(label):
  tree,node=find(label,'find-'+label.replace(' ','-'),True)
  parent={child:row for row in tree.iter() for child in row}
  while node is not None and node.get('clickable')!='true':
   node=parent.get(node)
  assert node is not None and node.get('enabled')=='true','No enabled feature row associated with '+label
  switches=[row for row in node.iter('node') if row.get('checkable')=='true']
  assert len(switches)<=1,'Ambiguous feature row for '+label
  # The pinned debug flag defaults off in this fresh installation. Its checkbox
  # is decorative on this version, so activate the native preference row.
  if not switches or switches[0].get('checked')!='true':press(node,label)

 if not base:
  open_settings()
  click('Developer options','pinned-developer',True);turn_on('Pinned Events')
  command('shell','input','keyevent','4');command('shell','input','keyevent','4');wait_chats('pinned-settings-closed')

 opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));token='';room_path=''
 def api(path,body=None,method=None):
  headers={'Content-Type':'application/json'}
  if token:headers['Authorization']='Bearer '+token
  request=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,data=None if body is None else json.dumps(body).encode(),headers=headers,method=method)
  with opener.open(request,timeout=25) as response:return json.load(response)
 token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':account},'password':password,'initial_device_display_name':'Pinned reference observer'})['access_token']
 try:
  stamp=str(time.time_ns());name='Pinned reference '+stamp;text='Pinned fixture '+stamp
  room=api('/createRoom',{'name':name,'preset':'private_chat','visibility':'private'})['room_id']
  report['fixtureRoomId']=room;room_path='/rooms/'+quote(room,safe='')
  event=api(room_path+'/send/m.room.message/'+stamp,{'msgtype':'m.text','body':text},'PUT')['event_id']
  pins=room_path+'/state/m.room.pinned_events/'
  api(pins,{'pinned':[event]},'PUT')
  assert api(pins)['pinned']==[event]
  click(name,'open-pinned-room')
  if base:
   tree,_=find(text,'base-message-visible')
   assert not any(n.get('text')=='View All' for n in tree.iter('node'))
   click(name,'base-room-details');tree,_=find('People','base-room-info-visible',True)
   assert not any(n.get('text')=='Pinned messages' for n in tree.iter('node'))
   assert api(pins)['pinned']==[event]
   capture('base-room-info');report['fixtureMessageVisible']=True;report['nativePinnedControlsAbsent']=True
   return
  click('View All','open-pinned-banner');_,pinned_message=find(text,'pinned-item')
  capture('pinned-list');report['nativePinnedCollection']=True
  press(pinned_message,'native-pinned-item-menu',True)
  click('View in timeline','jump-from-pinned-list');find(name,'pinned-room-returned');report['nativePinnedJump']=True
  _,message=find(text,'reference-pinned-item');press(message,'reference-unpin-menu',True)
  click('Unpin','reference-unpin')
  deadline=time.monotonic()+45
  while time.monotonic()<deadline:
   if api(pins)['pinned']==[]:break
   time.sleep(1)
  assert api(pins)['pinned']==[],'The real homeserver did not remove the pin'
  report['nativeUnpinReadFromHomeserver']=True
  deadline=time.monotonic()+45
  while time.monotonic()<deadline:
   tree=dump('pinned-banner-after-unpin')
   if not any(n.get('text')=='View All' for n in tree.iter('node')):break
   time.sleep(1)
  else:raise AssertionError('The pinned banner stayed visible after the homeserver removed the pin')
  report['pinnedBannerRemoved']=True
  click(name,'reference-open-room-details-after-unpin')
  click('Pinned messages','reference-open-empty-pins',True)
  find('Pin important messages so that they can be easily discovered','reference-pinned-empty')
  report['nativePinnedEmpty']=True
  command('shell','input','keyevent','4');command('shell','input','keyevent','4')
  _,message=find(text,'reference-repin-item');press(message,'reference-repin-menu',True)
  click('Pin','reference-repin')
  deadline=time.monotonic()+45
  while time.monotonic()<deadline:
   if api(pins)['pinned']==[event]:break
   time.sleep(1)
  else:raise AssertionError('The real homeserver did not retain the native pin')
  report['nativePinReadFromHomeserver']=True
  try:
   find('View All','reference-pinned-restored-banner',timeout=15)
   report['bannerRestoredWithoutReopening']=True
  except AssertionError:
   report['bannerRestoredWithoutReopening']=False
   click(name,'reference-repinned-room-details');click('Pinned messages','reference-repinned-room-collection',True)
   try:
    find(text,'reference-repinned-item-through-details',timeout=15)
    report['repinnedMessageVisibleThroughRoomDetails']=True
   except AssertionError:
    report['repinnedMessageVisibleThroughRoomDetails']=False
   command('shell','input','keyevent','4');command('shell','input','keyevent','4');command('shell','input','keyevent','4')
   wait_chats('reference-repinned-return-to-chats');click(name,'reference-repinned-open-room')
   try:
    find('View All','reference-pinned-banner-after-reopen',timeout=15)
    report['bannerRestoredAfterReopening']=True
   except AssertionError:
    report['bannerRestoredAfterReopening']=False
   launch_reference()
   wait_chats('reference-repinned-cold-chats');click(name,'reference-repinned-cold-room')
   click(name,'reference-repinned-cold-details');click('Pinned messages','reference-repinned-cold-list',True)
   find(text,'reference-repinned-cold-item')
   assert api(pins)['pinned']==[event]
   report['repinnedMessageVisibleAfterColdRestart']=True
   assert report['bannerRestoredAfterReopening'] and report['repinnedMessageVisibleAfterColdRestart'], 'The repinned event did not restore after reopening or persist across cold restart'
 finally:
  try:
   if room_path:
    api(room_path+'/leave',{});report['fixtureRoomLeft']=True
  finally:
   try:api('/logout',{})
   except HTTPError:pass
   except (urllib.error.URLError,ConnectionError,TimeoutError) as error:
    report['observerCleanupTransportError']=type(error).__name__

def verify_private_receipt(api,room,room_path,name,account_id):
 peer_id='@alice:127.0.0.1:18769'
 peer_password=(ROOT/'_sources/integration-services/private/matrix-alice-password.txt').read_text().strip()
 peer_token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':'alice'},'password':peer_password},auth='')['access_token']
 peer_joined=False
 def peer(path,body=None,method=None):
  return api(path,body,method,auth=peer_token)
 def receipt_kinds(sync,event):
  updates=sync.get('rooms',{}).get('join',{}).get(room,{}).get('ephemeral',{}).get('events',[])
  return {kind for update in updates if update.get('type')=='m.receipt'
          for kind,users in update.get('content',{}).get(event,{}).items() if account_id in users}
 def submit_receipt(token,event):
  receipt_path=room_path+'/receipt/m.read/'+quote(event,safe='')
  for attempt in range(3):
   try:
    api(receipt_path,{},auth=token)
    return
   except ConnectionResetError:
    if attempt==2:raise
    report['peerReceiptTransportRetries']=report.get('peerReceiptTransportRetries',0)+1
    time.sleep(.5)

 def observe_peer_indicators(enabled):
  stamp=str(time.time_ns());body='Reference presence markers '+stamp
  event=api(room_path+'/send/m.room.message/'+stamp,{'msgtype':'m.text','body':body},'PUT')['event_id']
  find(body,'read-receipt-indicator-fixture')
  member=api(room_path+'/state/m.room.member/'+quote(peer_id,safe=''))
  peer_name=member.get('displayname') or peer_id
  cursor=api('/sync?timeout=0')['next_batch']
  submit_receipt(peer_token,event)
  typing_path=room_path+'/typing/'+quote(peer_id,safe='')
  peer(typing_path,{'typing':True,'timeout':20000},'PUT')
  seen_receipt=seen_typing=False
  delivered=set()
  deadline=time.monotonic()+(16 if enabled else 6)
  try:
   while time.monotonic()<deadline:
    sync=api('/sync?timeout=0&since='+quote(cursor,safe=''))
    cursor=sync['next_batch']
    for update in sync.get('rooms',{}).get('join',{}).get(room,{}).get('ephemeral',{}).get('events',[]):
     kind=update.get('type'); content=update.get('content',{})
     if kind=='m.typing' and peer_id in content.get('user_ids',[]):delivered.add(kind)
     if kind=='m.receipt' and peer_id in content.get(event,{}).get('m.read',{}):delivered.add(kind)
    tree=dump('original-presence-'+('enabled' if enabled else 'disabled'))
    for node in tree.iter('node'):
     text=node.get('text',''); description=node.get('content-desc','')
     seen_receipt=seen_receipt or description=='Read by '+peer_name
     seen_typing=seen_typing or text.rstrip('… .')==peer_name+' is typing'
    if seen_receipt and seen_typing and len(delivered)==2:break
   assert delivered=={'m.typing','m.receipt'},('Homeserver did not send the exact presence fixtures',sorted(delivered))
   assert (seen_receipt,seen_typing)==(enabled,enabled),('Original peer indicators',seen_receipt,seen_typing,enabled)
  finally:peer(typing_path,{'typing':False},'PUT')
 def observe_draft_typing(enabled):
  def editor(name):
   fields=[node for node in dump(name).iter('node') if node.get('class')=='android.widget.EditText' and node.get('enabled')=='true']
   assert len(fields)==1,'Expected one editable native room composer'
   return fields[0]
  press(editor('reference-typing-composer'),'focus-original-typing-composer')
  draft='PresenceFixture'+str(time.time_ns())
  cursor=peer('/sync?timeout=0')['next_batch']
  command('shell','input','text',draft)
  seen=False
  deadline=time.monotonic()+(8 if enabled else 6)
  while time.monotonic()<deadline:
   sync=peer('/sync?timeout=0&since='+quote(cursor,safe=''))
   cursor=sync['next_batch']
   events=sync.get('rooms',{}).get('join',{}).get(room,{}).get('ephemeral',{}).get('events',[])
   if any(event.get('type')=='m.typing' and account_id in event.get('content',{}).get('user_ids',[]) for event in events):
    seen=True
    break
   time.sleep(.3)
  assert draft in editor('reference-typing-draft-entered').get('text',''),'Native composer did not contain the fixture draft'
  command('shell','input','keycombination','113','29');command('shell','input','keyevent','67')
  assert draft not in editor('reference-typing-draft-cleared').get('text',''),'Native composer did not clear the fixture draft'
  command('shell','input','keyevent','4')
  assert seen is enabled,'The peer typing event did not match the original Share presence setting'

 def verify_original_profile_actions(user,group_token,room_name,member_name):
  base='/user/'+quote(account_id,safe='')+'/account_data/'
  ignored=base+'m.ignored_user_list'; direct=base+'m.direct'
  def account_data(path):
   try:return api(path)
   except HTTPError as exc:
    if exc.code==404:return {}
    raise
  def blocked_users():return account_data(ignored).get('ignored_users',{})
  before=account_data(ignored)
  assert user not in before.get('ignored_users',{}),'Profile fixture must start unblocked'
  try:
   click('Block user','android-profile-request-block')
   click('Cancel','android-profile-cancel-block')
   assert user not in blocked_users()
   click('Block user','android-profile-request-block-again')
   click('Block','android-profile-confirm-block')
   find('Unblock user','android-profile-blocked')
   assert user in blocked_users(),'The original Block action must update server account data'
   if a.profile_block_filter:
    from profile_block_fixture import private_direct_invite, send_verified_message
    source=Path(__file__).with_name('profile_block_fixture.py')
    (out/source.name).write_bytes(source.read_bytes())
    command('shell','input','keyevent','4')
    find(room_name,'original-blocked-group-chat')
    def sender_request(path,body=None,method=None):return api(path,body,method,auth=group_token)
    blocked=send_verified_message(sender_request,room_path,'Blocked peer',user)
    control=send_verified_message(api,room_path,'Visible control',account_id)
    find(control['body'],'original-visible-unblocked-control')
    for sample in range(3):
     tree=dump('original-blocked-message-visibility-'+str(sample))
     assert all(node.get('text')!=blocked['body'] and node.get('content-desc')!=blocked['body'] for node in tree.iter('node')), 'The original showed a blocked member message'
     time.sleep(.5)
    report['blockedGroupMessage']={'hidden':True,'peer':blocked,'control':control}
    with private_direct_invite(sender_request,account_id,'Blocked DM',api) as hidden_invite, \
         private_direct_invite(peer,account_id,'Visible DM',api) as control_invite:
     command('shell','input','keyevent','4')
     wait_chats('original-chats-for-direct-invites')
     find(control_invite['name'],'original-unblocked-direct-invite-visible',True,timeout=30)
     for sample in range(3):
      tree=dump('original-hidden-direct-invite-'+str(sample))
      assert all(node.get('text')!=hidden_invite['name'] and node.get('content-desc')!=hidden_invite['name'] for node in tree.iter('node')), 'Original listed an invite from the blocked member'
      time.sleep(.5)
     report['blockedDirectInvite']={'hidden':True,'peer':hidden_invite,'control':control_invite}
     click(room_name,'return-to-original-group-after-invites',True)
    click(room_name,'open-original-room-details-to-unblock')
    click('People','open-original-members-to-unblock',True)
    click(member_name,'choose-original-blocked-member',True)
    if any(node.get('text')=='View profile' for node in dump('original-blocked-profile-menu').iter('node')):
     click('View profile','open-original-blocked-member-profile')
    find(user,'original-reopened-blocked-member-profile')
   click('Unblock user','android-profile-request-unblock')
   click('Unblock','android-profile-confirm-unblock')
   find('Block user','android-profile-unblocked')
   assert user not in blocked_users(),'The original Unblock action must restore server account data'
   report['originalReceiptProfileBlockCancelAndServerRoundtrip']=True
  finally:
   if user in blocked_users():api(ignored,before,'PUT')
  if a.profile_block_filter:
   for _ in range(3):command('shell','input','keyevent','4')
   find(room_name,'original-timeline-after-unblock')
   restored=send_verified_message(sender_request,room_path,'Restored peer',user)
   find(restored['body'],'original-unblocked-peer-message-visible')
   report['restoredGroupMessage']={'visible':True,**restored}
   return
  existing=set(account_data(direct).get(user,[]))
  dm=''
  try:
   click('Message','android-profile-start-direct')
   deadline=time.monotonic()+45
   while time.monotonic()<deadline:
    candidates=set(account_data(direct).get(user,[]))-existing
    ui=dump('android-profile-direct-conversation')
    if len(candidates)==1 and any(node.get('class')=='android.widget.EditText' for node in ui.iter('node')):
     dm=candidates.pop();break
    time.sleep(.5)
   assert dm,'Original profile must open a composer for a new direct room'
   path='/rooms/'+quote(dm,safe='')+'/state/'
   actual=api(path+'m.room.member/'+quote(user,safe=''))
   assert actual['membership']=='invite' and actual.get('is_direct') is True
   assert api(path+'m.room.encryption/')['algorithm']=='m.megolm.v1.aes-sha2'
   report['originalReceiptProfileCreatedEncryptedDirectInvite']=True
  finally:
   if not dm:
    candidates=set(account_data(direct).get(user,[]))-existing
    if len(candidates)==1:dm=candidates.pop()
   if dm:
    leave='/rooms/'+quote(dm,safe='')+'/leave'
    try:api(leave,{},auth=group_token)
    finally:api(leave,{})

 def observe_group_presence(name_for_room=''):
  member=api(room_path+'/state/m.room.member/'+quote(peer_id,safe=''))
  names={peer_id:member.get('displayname') or peer_id}
  tokens={peer_id:peer_token}
  joined=[]
  try:
   for username,name in [('ltbpresenceaster','Aster Receipt Fixture'),('ltbpresencecedar','Cedar Receipt Fixture')]:
    user='@'+username+':127.0.0.1:18769'
    password=(ROOT/'_sources/integration-services/private'/f'matrix-{username}-password.txt').read_text().strip()
    token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':username},'password':password},auth='')['access_token']
    tokens[user]=token
    api(room_path+'/invite',{'user_id':user})
    api(room_path+'/join',{},auth=token)
    joined.append(user)
    member={'membership':'join','displayname':name}
    if a.profile_avatar and username=='ltbpresencecedar':
     from profile_avatar_fixture import publish_room_avatar
     fixture=Path(__file__).with_name('profile_avatar_fixture.py')
     (out/fixture.name).write_bytes(fixture.read_bytes())
     avatar_opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
     report['roomAvatarFixture']=publish_room_avatar(avatar_opener,token,out)
     member['avatar_url']=report['roomAvatarFixture']['mxc']
    api(room_path+'/state/m.room.member/'+quote(user,safe=''),member,'PUT',auth=token)
    names[user]=name
   if a.receipt_profile_actions:click(name_for_room,'android-profile-open-isolated-room',True)
   stamp=str(time.time_ns());body='Android group readback '+stamp
   event=api(room_path+'/send/m.room.message/'+stamp,{'msgtype':'m.text','body':body},'PUT')['event_id']
   find(body,'android-group-receipt-event')
   for user,token in tokens.items():
    submit_receipt(token,event)
    time.sleep(.2)
    api(room_path+'/typing/'+quote(user,safe=''),{'typing':True,'timeout':25000},'PUT',auth=token)
   newest=list(names)[-1]
   summary='Read by '+names[newest]+' and 2 others'
   fallback_summary='Read by '+newest+' and 2 others'
   deadline=time.monotonic()+20
   while time.monotonic()<deadline:
    tree=dump('original-group-presence-summary')
    descriptions={node.get('content-desc') for node in tree.iter('node')}
    if a.receipt_profile_actions:
     chosen_summary=next((label for label in (summary,fallback_summary) if label in descriptions),None)
     if chosen_summary:break
    else:
     typing=[n.get('text','') for n in tree.iter('node') if n.get('text','').endswith(' and 1 other are typing')]
     if summary in descriptions and any(sum(name in text for name in names.values())==2 for text in typing):
      chosen_summary=summary
      report['originalGroupTypingAndReceiptAggregate']=True
      break
    time.sleep(.5)
   else:raise AssertionError('Original group summary did not display the fixture receipts'+('' if a.receipt_profile_actions else ' and typing members'))
   click(chosen_summary,'open-original-group-seen-by')
   find('Seen by','original-group-receipt-title')
   if a.receipt_profile_actions:
    # A newly joined member may still be labeled by Matrix ID in the receipt list.
    # The profile below still verifies the room nickname and Matrix ID independently.
    detail=dump('isolated-receipt-profile-reader-labels')
    labels={node.get('text') for node in detail.iter('node')}
    reader_name=names[newest] if names[newest] in labels else newest
   else:
    observed=[]
    for index,user in enumerate(reversed(list(names)),1):
     _,row=find(names[user],f'original-group-receipt-reader-{index}')
     observed.append(bounds(row)[1])
    assert observed==sorted(observed) and len(set(observed))==3,'Original group receipt details did not show newest members first'
    report['originalGroupReceiptDetailsMatchedNamesAndOrder']=True
    reader_name=names[newest]
   click(reader_name,'open-original-receipt-member-profile')
   find(newest,'original-receipt-member-matrix-id')
   profile=api(room_path+'/state/m.room.member/'+quote(newest,safe=''))
   if profile.get('displayname'):find(profile['displayname'],'original-receipt-member-profile-name')
   report['originalReceiptProfileMatchedMatrixAccount']=True
   if a.profile_avatar:
    from profile_avatar_fixture import capture_room_avatar
    assert profile['avatar_url']==report['roomAvatarFixture']['mxc']
    assert api('/profile/'+quote(newest,safe='')).get('avatar_url')!=profile['avatar_url']
    _,avatar=find('member_detail-avatar','original-room-avatar-layout',timeout=20)
    report['roomAvatarProfilePixels']=capture_room_avatar(out,capture,'original-room-avatar',bounds(avatar))
   if a.receipt_profile_actions:
    verify_original_profile_actions(newest,tokens[newest],name_for_room,profile.get('displayname') or newest)
   else:
    command('shell','input','keyevent','4');find(body,'original-group-returned-to-room')
  finally:
   for user,token in tokens.items():
    try:api(room_path+'/typing/'+quote(user,safe=''),{'typing':False},'PUT',auth=token)
    finally:
     if user!=peer_id:
      try:
       if user in joined:api(room_path+'/leave',{},auth=token)
      finally:api('/logout',{},auth=token)

 def assert_presence_persisted(enabled):
  # Compose exposes the clickable row rather than a checkable accessibility node.
  # Read only the isolated original DataStore to verify every key affected by the UI action.
  session_hash=hashlib.sha512(account_id.encode()).hexdigest()[:16]
  store=f'files/datastore/session_{session_hash}_preferences.preferences_pb'
  expected=[]
  for key in ('sharePresence','sendPublicReadReceipts','renderReadReceipts','sendTypingNotifications','renderTypingNotifications'):
   name=key.encode('ascii')
   # AndroidX PreferenceMap map entry with an explicitly persisted bool Value.
   entry=b'\x0a'+bytes([len(name)])+name+b'\x12\x02\x08'+bytes([enabled])
   expected.append(b'\x0a'+bytes([len(entry)])+entry)
  deadline=time.monotonic()+15
  while time.monotonic()<deadline:
   result=subprocess.run([adb,'-s',a.serial,'exec-out','run-as',package,'cat',store],capture_output=True,timeout=15)
   if result.returncode==0 and all(entry in result.stdout for entry in expected):return
   time.sleep(1)
  raise AssertionError(f'The original Share presence action did not persist all five preferences as {enabled}')
 try:
  api(room_path+'/invite',{'user_id':peer_id})
  peer(room_path+'/join',{})
  peer_joined=True
  if a.receipt_profile_actions:
   observe_group_presence(name)
   return
  if a.presence_indicators:
   click(name,'reference-presence-enabled-room',True)
   observe_peer_indicators(True)
   report['originalDisplayedPeerReceiptAndTyping']=True
   observe_draft_typing(True)
   report['originalDraftTypingReachedOtherMember']=True
   command('shell','input','keyevent','4');wait_chats('return-from-reference-presence-room')
  open_settings()
  click('Advanced settings','open-advanced-presence-settings',True)
  click('Share presence','disable-share-presence',True)
  assert_presence_persisted(False)
  report['sharePresenceDisabledAllPreferences']=True
  launch_reference();wait_chats('private-receipt-cold-chats')
  assert_presence_persisted(False)
  report['sharePresenceStayedDisabledAfterRestart']=True
  own_cursor=api('/sync?timeout=0')['next_batch']
  peer_cursor=peer('/sync?timeout=0')['next_batch']
  stamp=str(time.time_ns());body='Private receipt reference '+stamp
  event=peer(room_path+'/send/m.room.message/'+stamp,{'msgtype':'m.text','body':body},'PUT')['event_id']
  click(name,'private-receipt-room',True);find(body,'native-private-receipt-message')
  deadline=time.monotonic()+40
  while time.monotonic()<deadline:
   sync=api('/sync?timeout=0&since='+quote(own_cursor,safe=''))
   kinds=receipt_kinds(sync,event)
   if kinds & {'m.read','m.read.private'}:break
   own_cursor=sync['next_batch'];time.sleep(1)
  else:raise AssertionError('Original Android did not send a receipt for the visible fixture message')
  # Dendrite labels the same-account sync result m.read even for private receipts.
  psql=ROOT.parent/'.tools/postgresql-17.12-4/pgsql/bin/psql.exe'
  secret=(ROOT/'_sources/integration-services/private/matrix-postgres-password.txt').read_text().strip()
  env=dict(os.environ,PGPASSWORD=secret,PGHOST='127.0.0.1',PGPORT='18768',PGUSER='ltb_matrix')
  sql="SELECT receipt_type FROM syncapi_receipts WHERE room_id = :'room' AND user_id = :'actor' AND event_id = :'event';\n"
  result=subprocess.run([str(psql),'-X','-A','-t','-d','dendrite','-v','ON_ERROR_STOP=1',
                         '-v','room='+room,'-v','actor='+account_id,'-v','event='+event],
                        input=sql,capture_output=True,text=True,timeout=8,env=env)
  assert result.returncode==0 and result.stdout.strip()=='m.read.private','Private receipt type was not confirmed by Dendrite storage'
  assert not receipt_kinds(peer('/sync?timeout=0&since='+quote(peer_cursor,safe='')),event),'The other member received the private receipt'
  report['privateReceiptTypeConfirmedInDendriteStore']=True
  report['privateReceiptVisibleOnlyToAccount']=True
  if a.presence_indicators:
   observe_peer_indicators(False)
   report['originalHiddenPeerReceiptAndTyping']=True
   observe_draft_typing(False)
   report['originalDraftTypingSuppressed']=True
   command('shell','input','keyevent','4');wait_chats('return-from-original-private-room')
   open_settings();click('Advanced settings','open-advanced-presence-again',True)
   click('Share presence','reenable-original-share-presence',True)
   assert_presence_persisted(True)
   command('shell','input','keyevent','4');command('shell','input','keyevent','4');wait_chats('original-presence-reenabled-chats')
   click(name,'reference-presence-reenabled-room',True)
   observe_peer_indicators(True)
   observe_draft_typing(True)
   report['originalReenableRestoredTypingAndReceipts']=True
   if a.group_presence:observe_group_presence()
 finally:
  try:
   if peer_joined:peer(room_path+'/leave',{})
  finally:peer('/logout',{})

def read_status():
 opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));token='';room_path=''
 def api(path,body=None,method=None,*,auth=None):
  headers={'Content-Type':'application/json'}
  session_token=token if auth is None else auth
  if session_token:headers['Authorization']='Bearer '+session_token
  req=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,
                             data=None if body is None else json.dumps(body).encode(),headers=headers,method=method)
  with opener.open(req,timeout=25) as response:return json.load(response)
 def assert_marker(path,unread):
  deadline=time.monotonic()+30
  while time.monotonic()<deadline:
   try:
    if api(path).get('unread') is unread:return
   except HTTPError as error:
    if error.code!=404:raise
   time.sleep(1)
  raise AssertionError(f'Private homeserver did not return unread={unread}')

 token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':account},'password':password,
                    'initial_device_display_name':'Read status observer'})['access_token']
 try:
  stamp=str(time.time_ns());name='Read status reference '+stamp;body='Read status fixture '+stamp
  room=api('/createRoom',{'name':name,'preset':'private_chat','visibility':'private'})['room_id']
  room_path='/rooms/'+quote(room,safe='');report['fixtureRoomId']=room
  api(room_path+'/send/m.room.message/'+stamp,{'msgtype':'m.text','body':body},'PUT')
  account_id='@'+account+':127.0.0.1:18769'
  if not a.read_status:
   verify_private_receipt(api,room,room_path,name,account_id)
   return
  marker='/user/'+quote(account_id,safe='')+room_path+'/account_data/com.famedly.marked_unread'
  _,node=find(name,'read-status-room',True);press(node,'open-room-context-menu',hold=True)
  click('Mark as unread','mark-as-unread');assert_marker(marker,True)
  report['serverMarkedUnread']=True
  launch_reference();wait_chats('read-status-cold-chats')
  _,node=find(name,'read-status-cold-room',True);press(node,'open-cold-room-context-menu',hold=True)
  find('Mark as read','cold-room-still-unread');report['manualUnreadSurvivedRestart']=True
  click('Mark as read','mark-as-read');assert_marker(marker,False)
  report['manualMarkReadClearedServerFlag']=True
  _,node=find(name,'read-status-room-again',True);press(node,'reopen-room-context-menu',hold=True)
  click('Mark as unread','mark-as-unread-again');assert_marker(marker,True)
  click('Unreads','filter-for-unread');find(name,'marked-room-in-filter',True)
  report['markedRoomAppearedUnderUnreads']=True
  click(name,'open-marked-unread-room',True);find(body,'opened-fixture-message');assert_marker(marker,False)
  report['openingClearedManualUnread']=True
  command('shell','input','keyevent','4')
  wait_chats('return-to-filtered-chats')
  deadline=time.monotonic()+30
  while time.monotonic()<deadline:
   tree=dump('unread-filter-after-read')
   if not any(n.get('text')==name for n in tree.iter('node')):break
   time.sleep(1)
  else:raise AssertionError('The read fixture room remained visible under Unreads')
  click('Unreads','clear-unread-filter')
  find(name,'restored-in-all-chats',True)
  report['readRoomRemovedFromUnreadsAndRestoredInAllChats']=True
  if a.receipt_privacy:verify_private_receipt(api,room,room_path,name,account_id)
 finally:
  try:
   if room_path:api(room_path+'/leave',{});report['fixtureRoomLeft']=True
  finally:api('/logout',{})

def account_deactivation(base):
 open_settings()
 if base:
  tree,_=find('Sign out','base-sign-out-visible',True)
  assert not any(node.get('text')=='Deactivate account' for node in tree.iter('node'))
  report['nativeDeactivationEntryAbsent']=True
  return

 opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));token='';deactivated=False
 def api(path,body=None,authenticated=True):
  headers={'Content-Type':'application/json'}
  if authenticated and token:headers['Authorization']='Bearer '+token
  request=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,data=None if body is None else json.dumps(body).encode(),headers=headers)
  with opener.open(request,timeout=25) as response:return json.load(response)

 login={'type':'m.login.password','identifier':{'type':'m.id.user','user':account},'password':password}
 token=api('/login',login)['access_token']; user_id='@'+account+':127.0.0.1:18769'
 confirmation='Please confirm that you want to deactivate your account. This action cannot be undone.'
 try:
  click('Deactivate account','native-deactivation-open',True)
  fill('login-password','wrong-disposable-password','native-deactivation-wrong-password',verify_password_length=True)
  click('Delete all my messages','native-deactivation-erase-on',True)
  click('Deactivate','native-deactivation-start');find(confirmation,'native-deactivation-confirmation')
  click('Cancel','native-deactivation-cancel')
  assert api('/account/whoami')['user_id']==user_id
  report['accountActiveAfterConfirmationCancel']=True

  click('Deactivate','native-deactivation-reopen');find(confirmation,'native-deactivation-confirmation-reopened')
  click('Deactivate','native-deactivation-submit-wrong');find('Sorry, an error occurred','native-deactivation-wrong-password-rejected')
  click('Retry','native-deactivation-retry-wrong');find('Sorry, an error occurred','native-deactivation-retry-rejected')
  assert api('/account/whoami')['user_id']==user_id
  report['wrongPasswordKeptSessionAndNativeRetry']=True
  command('shell','input','keyevent','4')

  fill('login-password',password,'native-deactivation-correct-password',verify_password_length=True)
  report['correctPasswordInputLengthVerified']=True
  click('Deactivate','native-deactivation-confirm-correct');find(confirmation,'native-deactivation-confirmation-correct')
  click('Deactivate','native-deactivation-submit-correct')
  def assert_signed_out(stage, dismiss):
   deadline=time.monotonic()+50
   while time.monotonic()<deadline:
    tree=dump(stage)
    texts={node.get('text') for node in tree.iter('node')}
    if 'Sign in manually' in texts:return
    if 'You’re signed out' in texts and 'Sign in again' in texts:
     if dismiss:
      click('Sign in again',stage+'-acknowledge')
      find('Sign in manually',stage+'-welcome')
     return
    time.sleep(1)
   raise AssertionError('The original app did not reach a signed-out state: '+stage)
  assert_signed_out('native-deactivation-session-exited',False)
  try:api('/login',login,authenticated=False)
  except HTTPError as error:
   if error.code not in (401,403) or json.load(error).get('errcode') not in ('M_USER_DEACTIVATED','M_FORBIDDEN'):raise
  else:raise AssertionError('The private homeserver accepted fresh login after native Android deactivation')
  deactivated=True
  report['serverDeniedFreshLoginAfterDeactivation']=True
  launch_reference()
  assert_signed_out('native-deactivation-cold-signed-out',True)
  report['accountStayedSignedOutAfterRestart']=True
 finally:
  if not deactivated:
   try:api('/logout',{})
   except HTTPError:pass
   except (urllib.error.URLError,ConnectionError,TimeoutError) as error:
    report['observerCleanupTransportError']=type(error).__name__

with ExitStack() as locks:
 if a.receipt_privacy:
  peer_lock=locks.enter_context(lock_path('ltb-matrix-test-account-alice').open('a+'))
  flock(peer_lock,LOCK_EX)
 if a.identity_reset_user or a.pinned or a.pinned_base or a.deactivation_user or read_fixture:
  account_lock=locks.enter_context(lock_path('ltb-matrix-test-account-'+account).open('a+'))
  flock(account_lock,LOCK_EX)
 device_lock=locks.enter_context(lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+'))
 flock(device_lock,LOCK_EX)
 installed=False
 added_ports=[]
 try:
  if a.isolated_install:
   assert 'package:'+package not in command('shell','pm','list','packages',package).splitlines(),'Choose a device without an existing Element X installation'
  report['install']=command('install','-r',apk);assert 'Success' in report['install']
  installed=True
  if a.legacy_sliding_sync:seed_legacy_sliding_sync()
  tree=None
  for attempt in range(2):
   started_at=int(command('shell','date','+%s').strip())
   report['launch']=launch_reference()
   deadline=time.monotonic()+120
   while time.monotonic()<deadline:
    try:tree=dump('welcome')
    except Exception:
     if time.monotonic()>=deadline:raise
     time.sleep(2);continue
    if any(n.get('package')==package and n.get('text') for n in tree.iter('node')):break
    time.sleep(2)
   else:
    events=command('logcat','-d','-b','events','-v','epoch','-t','300')
    crashes=[line for line in events.splitlines()
             if re.match(r'^\d+\.\d+\s',line) and float(line.split(maxsplit=1)[0])>=started_at
             and package in line and any(kind in line for kind in ('am_anr','am_crash','am_proc_died'))]
    (out/('startup-events-'+str(attempt+1)+'.txt')).write_text(safe('\n'.join(crashes)),encoding='utf8')
    if attempt==0 and any('failed to complete startup' in line for line in crashes):
     continue
   break
  capture('welcome')
  assert tree is not None,'No native UI tree'
  assert any(n.get('package')==package for n in tree.iter('node')),'Reference application did not launch'
  report['visibleTexts']=[n.get('text') for n in tree.iter('node') if n.get('text')]
  assert report['visibleTexts'],'Reference application did not finish initial loading'
  if a.manual:
   for port in ('18769','18770'):
    if 'tcp:'+port+' tcp:'+port not in command('reverse','--list'):
     command('reverse','tcp:'+port,'tcp:'+port);added_ports.append(port)
   tap_text('Sign in manually','manual-sign-in');tap_text('Change account provider','change-provider');tap_text('Other','custom-provider');tree=dump('provider-form');capture('provider-form');report['providerTexts']=[n.get('text') for n in tree.iter('node') if n.get('text')]
   if a.continue_provider:
    fill('change_server-server','http://127.0.0.1:18769','provider',verify_text=True)
    tree=dump('provider-entered');capture('provider-entered')
    tap_text('127.0.0.1:18769','provider-result',timeout=45);tap_text('Continue','provider-continue',timeout=45)
    tree,_=wait_field('login-email_username','provider-login');capture('provider-login');report['loginTexts']=[n.get('text') for n in tree.iter('node') if n.get('text')]
  report['probe']=a.probe
  if not a.probe:
   assert a.resume or (a.manual and a.continue_provider)
   if not a.resume:
    fill('login-email_username',account,'username',verify_text=True)
    if a.wrong_password:
     incorrect='ltb-deliberately-invalid-password'
     assert incorrect!=password
     fill('login-password',incorrect,'incorrect-password',verify_password_length=True)
     tap_text('Continue','sign-in-with-incorrect-password')
     find('Incorrect username and/or password','show-native-credential-error')
     tap_text('OK','dismiss-native-credential-error')
     tree,_=wait_field('login-email_username','remain-on-sign-in')
     assert not any(n.get('text')=='Chats' for n in tree.iter('node'))
     report['incorrectPasswordRejectedOnLogin']=True
    fill('login-password',password,'password',verify_password_length=True)
    tap_text('Continue','sign-in');time.sleep(20)
   if a.identity_reset_user:identity_reset()
   tree=dump('post-login')
   if (a.pinned or a.pinned_base or a.deactivation_user or read_fixture or a.wrong_password) and any(n.get('text') in ("Confirm that it's you",'Confirm your identity') for n in tree.iter('node')):
    tap_text('Skip','skip-verification-for-plaintext-room-fixture',timeout=45)
    report['verificationSkippedInIsolatedFixture']=True
   if any(n.get('text')=='Device verified' for n in tree.iter('node')):tap_text('Continue','verified-continue');time.sleep(6)
   tree=dump('notification-setup')
   if any(n.get('text')=='Allow notifications and never miss a message' for n in tree.iter('node')):
    tap_text('OK','enable-notifications');tree=dump('notification-permission')
    if any(n.get('text')=='Allow' for n in tree.iter('node')):tap_text('Allow','allow-notifications')
   tree=dump('privacy-setup')
   if any(n.get('text','').startswith('Help improve Element X') for n in tree.iter('node')):tap_text('Not now','decline-analytics')
   tree=wait_chats('authenticated');capture('authenticated');report['authenticatedTexts']=[n.get('text') for n in tree.iter('node') if n.get('text')]
   report['signedIn']=any(n.get('text')=='Chats' for n in tree.iter('node'))
   assert report['signedIn'],'Inspect post-login screen before extending the regression'
   launch_reference();time.sleep(12);tree=wait_chats('cold-restored');capture('cold-restored');report['coldRestartSession']=True
   if a.pinned or a.pinned_base:pinned_messages(a.pinned_base)
   if a.deactivation_user:account_deactivation(a.deactivation_base)
   if read_fixture:read_status()
   report['passed']=True
 except Exception as error:
  report['error']=str(error)
  try:dump('failure');capture('failure')
  except Exception:pass
  raise
 finally:
  try:
   if installed:
    command('shell','am','force-stop',package)
    if a.isolated_install:report['uninstall']=command('uninstall',package)
   if a.isolated_install:
    for port in added_ports:command('reverse','--remove','tcp:'+port)
  except Exception as error:
   report['passed']=False;report['cleanupError']=safe(str(error));raise
  finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report))
