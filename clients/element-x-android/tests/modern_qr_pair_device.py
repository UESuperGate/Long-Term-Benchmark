"""Real SDK OAuth/Asset/SQLite milestone with controlled authorization transport.
No full callback query, code, token or serialized session is written to public audits.
"""
import psutil
from pathlib import Path
import argparse,hashlib,json,re,shlex,shutil,sqlite3,ssl,subprocess,sys,time,traceback,urllib.request,urllib.parse,urllib.error,secrets
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'));sys.path.insert(0,str(Path(__file__).parent/'fixtures'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
from oauth_gateway import Backend
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');p.add_argument('--initialize-recovery',action='store_true');p.add_argument('--verify-pin',action='store_true');p.add_argument('--require-image',action='store_true');p.add_argument('--verify-rooms',action='store_true');p.add_argument('--verify-native-sync',action='store_true');p.add_argument('--runtime',type=Path,default=ROOT/'work/elementx-oauth-runtime-private');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();hdc=str(hdc_bin());bundle=json.loads((project/'AppScope/app.json5').read_text())['app']['bundleName'];assert bundle.startswith('io.element.x.harmony.modern.qr')
runtime=a.runtime.resolve();assert runtime.is_relative_to((ROOT/'work').resolve()) and runtime.name.startswith('elementx-oauth-') and runtime.name.endswith('-private');private=runtime/('device-run-'+secrets.token_hex(8));private.mkdir();(private/'.gitignore').write_text('*\n');account=json.loads((runtime/'device-account.json').read_text());assert account['owned'] and re.fullmatch(r'ltboauthdevice[a-f0-9]{12}',account['username']) and not account.get('deactivated',False) and bool(account['password'])
origin=urllib.parse.urlsplit(account['origin']);assert origin.hostname=='127.0.0.1' and origin.scheme in ['http','https'] and origin.port and not origin.path and not origin.query and not origin.fragment;port_name='tcp:'+str(origin.port)
startup=json.loads((runtime/'server.stdout.jsonl').read_text().splitlines()[0]);native_room_transport=startup.get('nativeSyncScope')=='controlled_real_matrix_rooms'
assert not(a.verify_native_sync and a.verify_rooms) or native_room_transport,'Real native rooms require the explicit implemented room transport'
report={'passed':False,'kind':'modern-sdk-real-qr-grant-login-component','agentResult':False,'fullClientParity':False,'completeTaskPass':False,'protocolOnlyNoRoomSync':True,'transport':'loopback_http' if origin.scheme=='http' else 'verified_https','tlsTransportClaim':origin.scheme=='https','sdkOAuthLoginPass':False,'sdkOAuthColdRestorePass':False,'sdkSecretsInitializationPass':False,'bundle':bundle,'actions':[],'testSourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest()};(out/'test-source.py').write_bytes(Path(__file__).read_bytes());phase='freeze'

def command(*args):
 if args and args[0]=='shell':args=('shell',' '.join(shlex.quote(str(x)) for x in args[1:]))
 result=subprocess.run([hdc,'-t',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=120)
 if result.returncode:raise RuntimeError('Device command failed')
 return result.stdout

def installed():return bool(re.search(r'^\s*'+re.escape(bundle)+r'\s*$',command('shell','bm','dump','-a'),re.M))
def walk(node):
 yield node.get('attributes',{})
 for child in node.get('children',[]):yield from walk(child)
def text(tree,control):return next((x.get('text','') for x in walk(tree) if x.get('id')==control),'')
def sanitize(tree):
 value=json.loads(json.dumps(tree))
 for attrs in walk(value):
  for field in ['text','originalText','description']:
   raw=attrs.get(field,'')
   if attrs.get('id') in ['qr-owner-state','qr-peer-state','qr-check-input','application-pin-input','sdk-room-create','sdk-room-input','sdk-event-input','sdk-message-input','sdk-room-result'] and raw:attrs[field]='<private protocol state sha256='+hashlib.sha256(raw.encode()).hexdigest()+'>'
   elif attrs.get('id')=='oauth-url' and raw:attrs[field]='<OAuth URL sha256='+hashlib.sha256(raw.encode()).hexdigest()+'>'
   elif raw.startswith('FAIL '):attrs[field]='FAIL (details retained privately)'
   elif '://oidc/callback?' in raw:attrs[field]='<OAuth callback query redacted>'
 return value

def dump(name):
 remote=re.search(r'/data/\S+\.json',command('shell','uitest','dumpLayout'));assert remote,'Layout path unavailable'
 raw=command('shell','cat',remote.group());(private/(name+'.json')).write_text(raw,encoding='utf8');tree=json.loads(raw);(out/(name+'.json')).write_text(json.dumps(sanitize(tree)),encoding='utf8');return tree

def terminal_failure(tree):
 return text(tree,'sdk-native-sync-status').startswith('FAIL ') or text(tree,'sdk-room-status').startswith('FAIL ') or text(tree,'oauth-result').startswith('FAIL ') or text(tree,'qr-result').startswith('FAIL ') or json.loads(text(tree,'qr-owner-state') or '{}').get('step')=='error' or json.loads(text(tree,'qr-peer-state') or '{}').get('step')=='error'

CONTROL_ORDER=['system-auth-check','system-auth-availability','oauth-start','oauth-restore','oauth-recovery','oauth-result','oauth-identity','oauth-kind','oauth-recovery-status','sdk-native-sync-start','sdk-native-sync-status','sdk-native-sync-preference','qr-owner-start','qr-owner-cancel','qr-peer-scan','qr-check-input','qr-check-submit','qr-auth-continue','qr-peer-restore','qr-image','qr-image-status','qr-peer-identity','qr-owner-gate','qr-result','oauth-url','qr-owner-state','qr-peer-state','qr-peer-recovery','application-pin-input','application-pin-configure','application-pin-status','application-pin-signout','application-pin-review','application-pin-remaining','application-pin-concurrent','application-pin-submit','qr-desktop-start','qr-camera-open','qr-camera-cancel','qr-camera-status','qr-camera-frames','sdk-room-create','sdk-room-input','sdk-event-input','sdk-message-input','sdk-room-sync','sdk-room-send','sdk-room-fetch','sdk-room-status','sdk-room-result','qr-codec-fixtures','qr-codec-fixture-status']
def swipe_viewport(tree,down):
 # Keep touch input inside the real Scroll viewport when the IME crops it.
 areas=[]
 for node in walk(tree):
  if node.get('type')=='Scroll' and node.get('visible')!='false':
   values=list(map(int,re.findall(r'-?\d+',node.get('bounds',''))))
   if len(values)==4 and values[2]>values[0] and values[3]-values[1]>200:areas.append(values)
 if len(areas)!=1:raise AssertionError('Expected one application scroll viewport')
 left,top,right,bottom=areas[0];x=left+min(40,(right-left)//4);upper=top+(bottom-top)//5;lower=bottom-(bottom-top)//5
 command('shell','uitest','uiInput','swipe',x,upper if down else lower,x,lower if down else upper,'1200')

def reveal(control):
 # Choose the direction from actual visible controls, without resetting to the
 # top on every action. All movement is genuine UiTest touch input.
 for index in range(14):
  tree=dump('locate-'+control)
  if terminal_failure(tree):return
  visible=[x for x in walk(tree) if x.get('visible')!='false' and x.get('id') in CONTROL_ORDER]
  if any(x.get('id')==control for x in visible):return
  ranks=[CONTROL_ORDER.index(x['id']) for x in visible]
  target=CONTROL_ORDER.index(control)
  down=bool(ranks) and (target<min(ranks) or (target<=max(ranks) and target<sum(ranks)/len(ranks)))
  direction='down' if down else 'up'
  report.setdefault('navigation',[]).append({'targetId':control,'direction':direction,'mode':'real_ui_swipe'})
  swipe_viewport(tree,down)

def wait(name,predicate):
 targets={'oauth-started':'oauth-result','authorize':'oauth-url','logged-in':'oauth-result','restored':'oauth-result','recovered':'oauth-result','owner-qr':'qr-owner-state','check-code':'qr-peer-state','device-authorization':'qr-owner-state','sdk-paired':'qr-result','peer-restored':'qr-result','pin-configured':'application-pin-status','pin-concurrent':'application-pin-status','pin-first-count':'application-pin-remaining','pin-count-2':'application-pin-remaining','pin-count-1':'application-pin-remaining','pin-second-wrong':'application-pin-status','pin-third-locked':'application-pin-status','pin-signout-confirmed':'application-pin-status','pin-count-0':'application-pin-remaining','native-sync-started':'sdk-native-sync-status','room-created':'sdk-room-status','room-synced':'sdk-room-status','room-sent':'sdk-room-status','room-fetched':'sdk-room-status'}
 if name in targets:reveal(targets[name])
 deadline=time.monotonic()+160
 while time.monotonic()<deadline:
  tree=dump(name)
  if predicate(tree):return tree
  if terminal_failure(tree):raise AssertionError('Native SDK operation failed; details private')
  time.sleep(1)
 raise AssertionError('Native milestone timeout')

def tap(control,name,value=None):
 # Scroll using real touch input; all unsanitized layouts remain private.
 reveal(control)
 for index in range(18):
  action=tap_control(hdc,a.serial,control,name,private/(name+'-before.json'),action_type='inputText' if value is not None else 'click',text_value=value or '',replace_text=value is not None,hide_keyboard=value is not None)
  if action['performed']:
   report['actions'].append({k:action[k] for k in ['step','mode','targetId','found','performed']});return
  swipe_viewport(dump('retry-'+control),False)
 raise AssertionError('Visible control operation failed')

from freeze_component import freeze
report['artifactSha256'],receipt=freeze(project,out)

class NoRedirect(urllib.request.HTTPRedirectHandler):
 def redirect_request(self,*args,**kwargs):return None
handlers=[urllib.request.ProxyHandler({}),NoRedirect()]
if origin.scheme=='https':handlers.append(urllib.request.HTTPSHandler(context=ssl.create_default_context(cafile=str(runtime/'tls/root.pem'))))
opener=urllib.request.build_opener(*handlers)
backend=Backend(account['backend']);existed=None;attempted=False;mapping_created=False
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 try:
  phase='memory-before-install';report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576;report['minimumAvailableMiB']=2048;assert report['availableMiBBeforeInstall']>=2048,'Insufficient memory before installation'
  phase='preinstall';existed=installed();report['packageExistedBefore']=existed;assert not existed,'Pre-existing application is protected'
  mappings=command('fport','ls');mapping_created=port_name not in mappings
  if mapping_created:command('rport',port_name,port_name)
  attempted=True;result=command('install','-r',out/'subject.hap');assert 'success' in result.lower(),'Component installation failed';report['installed']=True
  phase='launch';report['launch']=command('shell','aa','start','-a','EntryAbility','-b',bundle);wait('ready',lambda tree:'Ready'==text(tree,'oauth-result'))
  phase='sdk-oauth-start';tap('oauth-start','start');wait('oauth-started',lambda tree:text(tree,'oauth-result')=='Waiting for authorization');tree=wait('authorize',lambda tree:bool(text(tree,'oauth-url')));url=text(tree,'oauth-url');assert url.startswith(account['origin']+'/oauth/authorize?'),'Unexpected authorization origin';report['authorizationRequestSha256']=hashlib.sha256(url.encode()).hexdigest()
  phase='controlled-real-authorization'
  with opener.open(url,timeout=45) as response:page=response.read().decode()
  nonce=re.search(r'name="request" value="([^"]+)"',page).group(1)
  payload=urllib.parse.urlencode({'request':nonce,'username':account['username'],'password':account['password']}).encode();request=urllib.request.Request(account['origin']+'/oauth/authorize',data=payload,headers={'Content-Type':'application/x-www-form-urlencoded'})
  try:response=opener.open(request,timeout=45)
  except urllib.error.HTTPError as error:response=error
  with response:status=response.status;callback=response.headers.get('Location','')
  assert status==302 and callback.startswith(bundle+'://oidc/callback?'),'Authorization failed'
  phase='sdk-oauth-callback';command('shell','aa','start','-a','EntryAbility','-b',bundle,'-U',callback);callback='';tree=wait('logged-in',lambda tree:text(tree,'oauth-result')=='PASS SDK OAuth login');assert text(tree,'oauth-kind')=='oauth','SDK session type mismatch';report['sdkOAuthLoginPass']=True
  identity=text(tree,'oauth-identity');report['identitySha256']=hashlib.sha256(identity.encode()).hexdigest()
  db=sqlite3.connect(runtime/'oauth.sqlite')
  try:records=[json.loads(row[0]) for row in db.execute("SELECT value FROM oauth_state WHERE bucket='access'")]
  finally:db.close()
  owned=[row for row in records if row['user_id'].startswith('@'+account['username']+':')];assert len(owned)==1,'Expected one actual token issuance'
  status,_,body=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+owned[0]['access_token']});who=json.loads(body);assert status==200 and identity==who['user_id']+' '+who['device_id'],'Independent backend identity differs';report['independentBackendIdentityVerified']=True
  phase='cold-restore';command('shell','aa','force-stop',bundle);command('shell','aa','start','-a','EntryAbility','-b',bundle);wait('cold-ready',lambda tree:text(tree,'oauth-result')=='Ready');tap('oauth-restore','restore');tree=wait('restored',lambda tree:text(tree,'oauth-result')=='PASS SDK OAuth restored');assert text(tree,'oauth-kind')=='oauth' and text(tree,'oauth-identity')==identity,'Cold restored SDK session mismatch';report['sdkOAuthColdRestorePass']=True
  if a.verify_native_sync:
   phase='actual-sdk-native-sync-start';tap('sdk-native-sync-start','start-owner-native-sync');tree=wait('native-sync-started',lambda t:text(t,'sdk-native-sync-status')=='Requested actual SDK native sync');assert text(tree,'sdk-native-sync-preference')=='native','SDK did not discover genuine native sync version'
   phase='actual-sdk-native-sync-response-consumption';token=owned[0]['access_token'];deadline=time.monotonic()+40;acknowledged=0;coverage=set()
   while time.monotonic()<deadline:
    database=sqlite3.connect(runtime/'oauth.sqlite')
    try:rows=database.execute('SELECT binding,value,acknowledged FROM empty_native_sync_pos WHERE acknowledged>0').fetchall()
    finally:database.close()
    acknowledged=0;coverage=set()
    for binding,serialized,count in rows:
     value=json.loads(serialized);connection=value.get('connection_id','')
     if hashlib.sha256(('Bearer '+token+'\0'+connection).encode()).hexdigest()!=binding:continue
     acknowledged+=count;coverage.update(name for name,config in value.get('extensions',{}).items() if config.get('enabled') is True)
    if acknowledged>=2 and {'e2ee','to_device'}.issubset(coverage):break
    time.sleep(0.5)
   assert acknowledged>=2 and {'e2ee','to_device'}.issubset(coverage),'Real SDK did not consume and continue native sync responses'
   report['actualSdkDiscoveredNativeSync']=True;report['actualSdkConsumedNativeSyncResponses']=True;report['nativeSyncAcknowledgedRequests']=acknowledged;report['nativeSyncRequestedExtensions']=sorted(coverage);report['nativeSyncScope']='controlled_real_matrix_rooms' if native_room_transport else 'controlled_empty_real_matrix_accounts';report['nativeSyncBaseAdapterSha256']=startup.get('nativeSyncBaseAdapterSha256');report['nativeSyncFixtureSourceSha256']=startup['sourceSha256'];report['nativeSyncAdapterSha256']=startup['nativeSyncAdapterSha256'];report['protocolOnlyNoRoomSync']=False
  if a.initialize_recovery:
   phase='sdk-secret-initialization';tap('oauth-recovery','recovery');tree=wait('recovered',lambda tree:text(tree,'oauth-result')=='PASS SDK recovery initialized');state=json.loads(text(tree,'oauth-recovery-status'));report['recoveryStates']=state;assert state['recoveryState']=='ENABLED','SDK recovery state is not enabled';report['sdkSecretsInitializationPass']=True
  phase='owner-gate-and-sdk-qr';tap('qr-owner-start','owner-start')
  tree=wait('owner-qr',lambda t:json.loads(text(t,'qr-owner-state') or '{}').get('step')=='qr_ready' and (not a.require_image or text(t,'qr-image-status')=='PASS SDK QR pixels rendered and decoded'))
  assert text(tree,'qr-owner-gate')=='no_security_configured','Unexpected owner authentication configuration'
  report['sdkQrImageBytesRoundTripPass']=a.require_image;report['cameraScanClaim']=False;report['ownerVerificationMode']='no_security_configured';report['authenticationPerformed']=False
  phase='sdk-new-device-scan';tap('qr-peer-scan','peer-scan')
  tree=wait('check-code',lambda t:json.loads(text(t,'qr-peer-state') or '{}').get('checkCode','')!='')
  peer=json.loads(text(tree,'qr-peer-state'));code=peer['checkCode'];assert re.fullmatch(r'\d{2}',code),'SDK check code must contain two digits'
  phase='sdk-code-confirmation';tap('qr-check-input','check-input',code);code='';tap('qr-check-submit','check-submit')
  tree=wait('device-authorization',lambda t:json.loads(text(t,'qr-owner-state') or '{}').get('step')=='waiting_for_auth')
  owner=json.loads(text(tree,'qr-owner-state'));verification=owner['verificationUri'];parts=urllib.parse.urlsplit(verification)
  assert verification.startswith(account['origin']+'/oauth/device'),'Unexpected device authorization endpoint'
  usercode=urllib.parse.parse_qs(parts.query).get('user_code',[''])[0];assert usercode,'SDK supplied no authorization user code'
  payload=urllib.parse.urlencode({'user_code':usercode,'username':account['username'],'password':account['password'],'decision':'approve'}).encode()
  with opener.open(urllib.request.Request(account['origin']+'/oauth/device',data=payload,headers={'Content-Type':'application/x-www-form-urlencoded'}),timeout=45) as response:assert response.status==200
  verification='';usercode='';payload=b''
  phase='sdk-encrypted-secrets-transfer';tap('qr-auth-continue','auth-continue')
  tree=wait('sdk-paired',lambda t:text(t,'qr-result')=='PASS SDK QR grant and login')
  peer_identity=text(tree,'qr-peer-identity');assert peer_identity and peer_identity!=identity;report['peerIdentitySha256']=hashlib.sha256(peer_identity.encode()).hexdigest();report['sdkQrGrantLoginPass']=True;report['peerRecoveryStates']=json.loads(text(tree,'qr-peer-recovery'))
  db=sqlite3.connect(runtime/'oauth.sqlite')
  try:records=[json.loads(row[0]) for row in db.execute("SELECT value FROM oauth_state WHERE bucket='access'")]
  finally:db.close()
  owned=[row for row in records if row['user_id'].startswith('@'+account['username']+':')]
  assert len(owned)==2 and len({row['device'] for row in owned})==2,'Actual distinct Matrix devices required'
  for row in owned:
   status,_,body=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+row['access_token']});actual=json.loads(body);assert status==200 and actual['device_id']==row['device']
  report['twoIndependentBackendDevicesVerified']=True
  phase='independent-device-key-signatures'
  import base64
  from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey
  user_id=owned[0]['user_id'];headers={'Authorization':'Bearer '+owned[0]['access_token'],'Content-Type':'application/json'}
  status,_,body=backend.request('POST','/_matrix/client/v3/keys/query',json.dumps({'device_keys':{user_id:[]}}).encode(),headers);keys=json.loads(body);assert status==200
  def decode(value):return base64.b64decode(value+'='*((-len(value))%4))
  def verify_record(record,signer,public,keyid):
   signature=record['signatures'][signer][keyid];canonical={k:v for k,v in record.items() if k not in ['signatures','unsigned']}
   Ed25519PublicKey.from_public_bytes(decode(public)).verify(decode(signature),json.dumps(canonical,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode())
  master=keys['master_keys'][user_id];self_signing=keys['self_signing_keys'][user_id]
  masterid,masterpub=next(iter(master['keys'].items()));selfid,selfpub=next(iter(self_signing['keys'].items()));verify_record(self_signing,user_id,masterpub,masterid)
  device_keys=keys['device_keys'][user_id]
  for row in owned:
   device=row['device'];record=device_keys[device];keyid='ed25519:'+device;verify_record(record,user_id,record['keys'][keyid],keyid)
  owner_device=identity.split(' ',1)[1];verify_record(master,user_id,device_keys[owner_device]['keys']['ed25519:'+owner_device],'ed25519:'+owner_device)
  peer_device=peer_identity.split(' ',1)[1];verify_record(device_keys[peer_device],user_id,selfpub,selfid)
  report['independentDeviceSelfSignaturesVerified']=True;report['linkedPeerCrossSigningVerified']=True

  phase='linked-peer-cold-restore';command('shell','aa','force-stop',bundle);command('shell','aa','start','-a','EntryAbility','-b',bundle);wait('peer-cold-ready',lambda t:text(t,'oauth-result')=='Ready');tap('qr-peer-restore','peer-restore');tree=wait('peer-restored',lambda t:text(t,'qr-result')=='PASS linked SDK peer restored')
  assert text(tree,'qr-peer-identity')==peer_identity,'Cold linked peer identity changed';report['linkedPeerColdRestorePass']=True
  if a.verify_rooms:
   phase='owner-cold-restore-for-room-sync';tap('oauth-restore','owner-restore-for-rooms');wait('restored',lambda t:text(t,'oauth-result')=='PASS SDK OAuth restored')
   phase='real-encrypted-room-fixture';owner_record=next(row for row in owned if row['device']==identity.split(' ',1)[1]);headers={'Authorization':'Bearer '+owner_record['access_token'],'Content-Type':'application/json'}
   tap('sdk-room-create','owner-sdk-create-encrypted-room');tree=wait('room-created',lambda t:text(t,'sdk-room-status')=='PASS SDK encrypted room created');room_id=json.loads(text(tree,'sdk-room-result'))['roomId'];assert room_id.startswith('!'),'SDK returned no actual room ID'
   path='/_matrix/client/v3/rooms/'+urllib.parse.quote(room_id,safe='')+'/state/m.room.encryption';status,_,body=backend.request('GET',path,headers=headers);assert status==200 and json.loads(body)['algorithm']=='m.megolm.v1.aes-sha2','Backend encryption state differs from SDK creation';report['realSdkEncryptedRoomCreationPass']=True;report['encryptedRoomIdSha256']=hashlib.sha256(room_id.encode()).hexdigest()
   tap('sdk-room-input','owned-room-input',room_id);tap('sdk-room-sync','sync-both-sdk-room-clients');tree=wait('room-synced',lambda t:text(t,'sdk-room-status')=='PASS SDK room sync');lists=json.loads(text(tree,'sdk-room-result'))
   for role in ['owner','peer']:assert any(row['id']==room_id and row['encrypted'] for row in lists[role]),'SDK encrypted room cache differs'
   report['twoSdkEncryptedRoomCachesPass']=True
   phase='sdk-encrypted-message-send';message='Owned SDK encryption fixture '+secrets.token_hex(16);tap('sdk-message-input','owned-sdk-message-input',message);tap('sdk-room-send','owner-sdk-send');wait('room-sent',lambda t:text(t,'sdk-room-status')=='PASS SDK message sent')
   path='/_matrix/client/v3/rooms/'+urllib.parse.quote(room_id,safe='')+'/messages?dir=b&limit=30';status,_,body=backend.request('GET',path,headers=headers);assert status==200
   events=json.loads(body)['chunk'];cipher=next(row for row in events if row['type']=='m.room.encrypted' and row.get('sender')==owner_record['user_id'])
   assert cipher['content']['algorithm']=='m.megolm.v1.aes-sha2' and bool(cipher['content']['ciphertext']) and message not in json.dumps(cipher),'Actual backend did not store SDK ciphertext';report['independentBackendCiphertextVerified']=True
   if a.verify_native_sync:
    phase='peer-native-cipher-event-consumption';peer_record=next(row for row in owned if row['device']==peer_identity.split(' ',1)[1]);deadline=time.monotonic()+40;event_acknowledged=0
    while time.monotonic()<deadline:
     database=sqlite3.connect(runtime/'oauth.sqlite')
     try:rows=database.execute('SELECT binding,value,acknowledged FROM empty_native_sync_pos WHERE acknowledged>0').fetchall()
     finally:database.close()
     event_acknowledged=0
     for binding,serialized,count in rows:
      value=json.loads(serialized);connection=value.get('connection_id','')
      if hashlib.sha256(('Bearer '+peer_record['access_token']+'\0'+connection).encode()).hexdigest()!=binding:continue
      if cipher['event_id'] in value.get('native_rooms',{}).get(room_id,{}).get('delivered',[]):event_acknowledged+=count
     if event_acknowledged:break
     time.sleep(0.5)
    assert event_acknowledged,'Peer SDK did not continue from a native response carrying the real ciphertext event'
    report['actualSdkNativeCipherEventResponseAcknowledged']=True;report['nativeCipherEventAcknowledgedRequests']=event_acknowledged
   phase='peer-sdk-event-decryption';tap('sdk-event-input','actual-backend-event-id',cipher['event_id']);tap('sdk-room-fetch','peer-sdk-fetch-text');tree=wait('room-fetched',lambda t:text(t,'sdk-room-status')=='PASS SDK peer text fetched');event=json.loads(text(tree,'sdk-room-result'));assert event['eventId']==cipher['event_id'] and event['body']==message,'SDK peer text differs from actual encrypted message';report['actualSdkPeerTextDecryptionPass']=True;report['encryptedMessageBodySha256']=hashlib.sha256(message.encode()).hexdigest();report['protocolOnlyNoRoomSync']=False

  if a.verify_pin:
   phase='protected-pin-configuration';tap('oauth-restore','owner-restore-for-pin');wait('restored',lambda t:text(t,'oauth-result')=='PASS SDK OAuth restored')
   pin='5827';wrong='5816';tap('application-pin-input','configure-pin-input',pin);tap('application-pin-configure','configure-pin');wait('pin-configured',lambda t:text(t,'application-pin-status')=='Configured in protected storage')
   phase='protected-pin-cancel';tap('qr-owner-start','configured-owner-start-cancel');tree=wait('owner-qr',lambda t:json.loads(text(t,'qr-owner-state') or '{}').get('step')=='application_pin');assert not json.loads(text(tree,'qr-owner-state')).get('qrCodeHex');tap('qr-owner-cancel','cancel-application-pin');tree=wait('owner-qr',lambda t:json.loads(text(t,'qr-owner-state') or '{}').get('step')=='cancelled');assert not json.loads(text(tree,'qr-owner-state')).get('qrCodeHex');report['configuredPinCancelNoQrGenerated']=True
   phase='protected-pin-correct';tap('qr-owner-start','configured-owner-start-correct');wait('owner-qr',lambda t:json.loads(text(t,'qr-owner-state') or '{}').get('step')=='application_pin');tap('application-pin-input','correct-owner-pin-input',pin);tap('application-pin-submit','correct-owner-pin-submit');tree=wait('owner-qr',lambda t:json.loads(text(t,'qr-owner-state') or '{}').get('step')=='qr_ready' and (not a.require_image or text(t,'qr-image-status')=='PASS SDK QR pixels rendered and decoded'));assert text(tree,'qr-owner-gate')=='application_pin';report['actualProtectedPinOwnerVerificationPass']=True;tap('qr-owner-cancel','cancel-correct-pin-qr');wait('owner-qr',lambda t:json.loads(text(t,'qr-owner-state') or '{}').get('step')=='cancelled')
   phase='concurrent-pin-attempts';tap('application-pin-input','concurrent-pin-input',wrong);tap('application-pin-concurrent','concurrent-pin');wait('pin-concurrent',lambda t:text(t,'application-pin-status')=='rejected,wrong');tap('application-pin-review','review-first-attempt');wait('pin-first-count',lambda t:text(t,'application-pin-remaining')=='2');report['concurrentPinAttemptSerialized']=True
   for remaining in ['2','1']:
    phase='pin-counter-cold-restore-'+remaining;command('shell','aa','force-stop',bundle);command('shell','aa','start','-a','EntryAbility','-b',bundle);wait('pin-cold-ready',lambda t:text(t,'oauth-result')=='Ready');tap('oauth-restore','pin-owner-restore-'+remaining);wait('restored',lambda t:text(t,'oauth-result')=='PASS SDK OAuth restored');tap('application-pin-review','pin-review-'+remaining);wait('pin-count-'+remaining,lambda t:text(t,'application-pin-remaining')==remaining)
    tap('qr-owner-start','pin-owner-start-'+remaining);tree=wait('owner-qr',lambda t:json.loads(text(t,'qr-owner-state') or '{}').get('step')=='application_pin');assert not json.loads(text(tree,'qr-owner-state')).get('qrCodeHex'),'SDK QR generated before PIN verification'
    tap('application-pin-input','wrong-pin-input-'+remaining,wrong);tap('application-pin-submit','wrong-pin-submit-'+remaining)
    if remaining=='2':wait('pin-second-wrong',lambda t:text(t,'application-pin-status')=='wrong')
    else:wait('pin-third-locked',lambda t:text(t,'application-pin-status')=='locked_out')
   phase='pin-lockout-awaits-confirmation';owner_record=next(row for row in owned if row['device']==identity.split(' ',1)[1]);status,_,_=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+owner_record['access_token']});assert status==200,'PIN lockout revoked a session before explicit confirmation';report['thirdWrongPinAwaitsExplicitLogoutConfirmation']=True
   command('shell','aa','force-stop',bundle);command('shell','aa','start','-a','EntryAbility','-b',bundle);wait('pin-locked-cold-ready',lambda t:text(t,'oauth-result')=='Ready');tap('oauth-restore','locked-owner-restore');wait('restored',lambda t:text(t,'oauth-result')=='PASS SDK OAuth restored');tap('application-pin-review','locked-pin-review');wait('pin-count-0',lambda t:text(t,'application-pin-remaining')=='0');tap('qr-owner-start','locked-owner-start');tree=wait('owner-qr',lambda t:json.loads(text(t,'qr-owner-state') or '{}').get('step')=='pin_locked_out');assert not json.loads(text(tree,'qr-owner-state')).get('qrCodeHex');report['pinLockoutSurvivesColdRestart']=True
   tap('application-pin-signout','confirm-pin-lockout-logout');wait('pin-signout-confirmed',lambda t:text(t,'application-pin-status')=='Signed out after confirmation')
   phase='pin-third-real-logout';owner_record=next(row for row in owned if row['device']==identity.split(' ',1)[1]);status=200
   for retry in range(30):
    status,_,_=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+owner_record['access_token']})
    if status==401:break
    time.sleep(1)
   assert status==401,'Third failed PIN did not revoke real owner session'
   peer_record=next(row for row in owned if row['device']==peer_identity.split(' ',1)[1]);status,_,_=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+peer_record['access_token']});assert status==200,'Owner logout crossed into peer session'
   phase='owner-session-cleared-after-pin-lockout';command('shell','aa','force-stop',bundle);command('shell','aa','start','-a','EntryAbility','-b',bundle);wait('pin-logout-cold-ready',lambda t:text(t,'oauth-result')=='Ready');tap('oauth-restore','pin-logout-owner-restore');wait('restored',lambda t:text(t,'oauth-result').startswith('FAIL '));report['ownerSessionAbsentAfterPinLogoutColdRestart']=True
   report['protectedPinCounterSurvivedTwoColdRestarts']=True;report['confirmedPinLockoutRealOwnerLogout']=True;report['peerSessionIsolationAfterOwnerLogout']=True

  report['passed']=True
 except BaseException as error:
  (private/'failure.txt').write_text(traceback.format_exc(),encoding='utf8');report['errorType']=type(error).__name__;report['failedPhase']=phase
  try:(private/'system-log.txt').write_text(command('shell','hilog','-z','10000'),encoding='utf8')
  except BaseException as diagnostic_error:report['diagnosticCollectionErrorType']=type(diagnostic_error).__name__
 finally:
  if existed is False:
   try:
    if attempted and installed():command('shell','aa','force-stop',bundle);command('uninstall',bundle)
    report['absenceVerified']=not installed()
    if not report['absenceVerified']:report['passed']=False
   except BaseException:report['absenceVerified']=False;report['passed']=False
  else:report['absenceVerified']=False
  if mapping_created:
   try:command('fport','rm',port_name,port_name)
   except Exception:report['portMappingCleanupFailed']=True
  (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
try:
 session=backend.login(account['username'],account['password'],'LtbOAuthDeviceCleanup'+secrets.token_hex(4));headers={'Content-Type':'application/json','Authorization':'Bearer '+session['access_token']};payload={'erase':False}
 status,_,body=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
 if status==401:
  payload['auth']={'type':'m.login.password','identifier':{'type':'m.id.user','user':account['username']},'password':account['password'],'session':json.loads(body).get('session','')};status,_,_=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
 report['temporaryAccountDeactivated']=status==200
 if status==200:
  account['password']='';account['deactivated']=True;(runtime/'device-account.json').write_text(json.dumps(account),encoding='utf8')
 else:report['passed']=False
except Exception:report['temporaryAccountDeactivated']=False;report['passed']=False
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
