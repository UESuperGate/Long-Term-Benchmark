"""Real full-product OAuth/Security/Link UI; controlled external OIDC transport.

No callback query, password, recovery key or QR payload enters public evidence.
The optional external peer performs real SDK pairing; camera/full-task claims remain separate.
"""
from pathlib import Path
from datetime import datetime,timezone
import argparse,hashlib,json,re,secrets,shlex,sqlite3,subprocess,sys,time,traceback,urllib.request,urllib.parse,urllib.error,psutil
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'));sys.path.insert(0,str(Path(__file__).parent/'fixtures'))
from ltb_filelock import LOCK_EX,LOCK_UN,flock,lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
from freeze_component import freeze
from oauth_gateway import Backend
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--runtime',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');p.add_argument('--peer-project',type=Path);p.add_argument('--verify-natural-timeout',action='store_true');p.add_argument('--verify-sdk-invalid-qr',action='store_true');p.add_argument('--verify-product-timeline',action='store_true');p.add_argument('--verify-product-profile',action='store_true');p.add_argument('--verify-product-members',action='store_true');p.add_argument('--verify-product-presence',action='store_true');p.add_argument('--verify-sign-out-only',action='store_true');p.add_argument('--cleanup-deadline-utc');p.add_argument('--allow-unconditional-experimental-link-profile',action='store_true');a=p.parse_args()
assert not a.verify_sign_out_only or not any([a.peer_project,a.verify_natural_timeout,a.verify_sdk_invalid_qr,a.verify_product_timeline,a.verify_product_profile,a.verify_product_members,a.verify_product_presence]),'Sign-out probe is an independent single-product diagnostic'
device_deadline=None
if a.cleanup_deadline_utc:
 assert a.verify_sign_out_only,'A maintenance deadline is restricted to the small independent diagnostic'
 instant=datetime.fromisoformat(a.cleanup_deadline_utc.replace('Z','+00:00'));assert instant.tzinfo is not None and instant.utcoffset().total_seconds()==0;device_deadline=instant.timestamp();assert device_deadline>time.time()
assert not a.verify_sdk_invalid_qr or a.peer_project,'SDK rejection checks require the actual external peer'
assert not a.verify_product_timeline or a.peer_project,'Real timeline round requires an independent linked SDK peer'
assert not a.verify_product_profile or a.verify_product_timeline,'Profile increment round requires the full product SDK sync and completed timeline round'
assert not a.verify_product_members or a.verify_product_timeline,'Member round requires the actual product encrypted room and Timeline round'
assert not a.verify_product_presence or a.verify_product_timeline,'Presence round requires the actual product encrypted room and Timeline round'
if a.verify_product_members:
 assert '#include "matrix_members_modern.inc"' in (a.project/'entry/src/main/cpp/matrix_bridge.cpp').read_text(encoding='utf8'),'Candidate lacks the actual member adapter'
 assert ".id('member-role-'+member.id)" in (a.project/'entry/src/main/ets/pages/Index.ets').read_text(encoding='utf8'),'Candidate lacks explicit member role projection'
if a.verify_product_presence:
 assert (a.project/'entry/src/main/cpp/matrix_typing_modern.inc').is_file(),'Candidate lacks the actual SDK typing callback adapter'
 assert 'modern_room_read_state_from_room(*room,id)' in (a.project/'entry/src/main/cpp/matrix_rooms_modern.inc').read_text(encoding='utf8'),'Candidate lacks actual SDK room-list read states'
project=a.project.resolve();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
runtime=a.runtime.resolve();assert runtime.is_relative_to((ROOT/'work').resolve()) and runtime.name.startswith('elementx-oauth-') and runtime.name.endswith('-private')
account=json.loads((runtime/'device-account.json').read_text());assert account['owned'] and not account.get('deactivated')
origin=urllib.parse.urlsplit(account['origin']);assert origin.scheme=='http' and origin.hostname=='127.0.0.1' and origin.port and not origin.path
private=runtime/('product-ui-'+secrets.token_hex(10));private.mkdir();(private/'.gitignore').write_text('*\n')
bundle=json.loads((project/'AppScope/app.json5').read_text())['app']['bundleName'];assert bundle.startswith('io.element.x.harmony.modern.product')
target=json.loads((project/'target-version.json').read_text());assert target['sdkVersion'] in ['26.05.6','26.08.19'];final_policy=target['sdkVersion']=='26.08.19'
expected_target=('3ea75416287ed2ba9ef741f86cbd470943014a4e','136d7cd7df1b08e9cf0dd1047a7ee6ec673b21f6') if final_policy else ('cc65a0f114fbfc5ef706527eeeceb6b105e5274d','d0cb6648ecd92023afdc10f6213e2bbc8077a169')
assert (target['androidCommit'],target['sdkCommit'])==expected_target,'Version-specific expectations require the exact frozen source pair'
report={'passed':False,'kind':'modern-full-product-security-link-ui','agentResult':False,'fullClientParity':False,'completeTaskPass':False,'peerPairingClaim':False,'cameraScanClaim':False,'tlsTransportClaim':False,'externalAuthorizationTransport':'controlled_real_matrix_backend','bundle':bundle,'actions':[],'observations':[]}
if a.verify_sign_out_only:report['kind']='modern-product-cold-owner-sdk-signout-probe'
if device_deadline is not None:report['cleanupDeadlineUtc']=a.cleanup_deadline_utc
report['targetVersion']=target;report['expectedDesktopPolicy']='application_two_minute_deadline' if final_policy else 'no_application_deadline_in_frozen_base'
page=(project/'entry/src/main/ets/pages/Index.ets').read_text(encoding='utf8')
unconditional="Text('Security').id('security-title').fontSize(28)\n        Button('Link a new device')" in page
gated="@State qrLoginExperimentEnabled: boolean = false;" in page and 'if(this.qrLoginExperimentEnabled)' in page and ".id('developer-qr-code-login')" in page
assert unconditional or gated,'Unknown product QR feature-gate source profile'
report['originalQrExperimentDefaultEnabled']=False;report['sutUnconditionalLinkEntryTestProfile']=unconditional;report['experimentalFeatureGateParityClaim']=False
assert not unconditional or a.allow_unconditional_experimental_link_profile,'Unconditional QR entry is an explicitly opted-in test profile, not original default visibility'
report['explicitExperimentalLinkProfileAccepted']=bool(unconditional and a.allow_unconditional_experimental_link_profile)
report['testSourceSha256']=hashlib.sha256(Path(__file__).read_bytes()).hexdigest();(out/'test-source.py').write_bytes(Path(__file__).read_bytes());report['artifactSha256'],receipt=freeze(project,out);startup=json.loads((runtime/'server.stdout.jsonl').read_text().splitlines()[0]);report['fixtureSourceSha256']=startup['sourceSha256'];report['fixtureNativeAdapterSha256']=startup['nativeSyncAdapterSha256'];report['fixtureRevocationOrigin']=startup.get('revocationOrigin');report['fixtureRevocationTlsTransportClaim']=startup.get('revocationTlsTransportClaim',False)
report['fixtureNativeBaseAdapterSha256']=startup.get('nativeSyncBaseAdapterSha256');report['fixtureNativeProfilesAdapterSha256']=startup.get('nativeProfilesAdapterSha256');(out/'fixture-startup.json').write_text(json.dumps(startup,indent=2)+'\n',encoding='utf8')
assert startup['origin']==account['origin'],'Frozen fixture origin mismatch'
for field,name in [('sourceSha256','oauth_gateway.py'),('nativeSyncAdapterSha256','native_room_sync.py'),('nativeSyncBaseAdapterSha256','empty_native_sync.py'),('nativeProfilesAdapterSha256','native_profiles.py')]:
 source=Path(__file__).parent/'fixtures'/name;assert startup[field]==hashlib.sha256(source.read_bytes()).hexdigest(),'Frozen fixture source mismatch';(out/('fixture-'+name)).write_bytes(source.read_bytes())
if startup.get('revocationAuditEnabled'):
 source=Path(__file__).parent/'fixtures/revocation_audit.py';assert startup['revocationAuditAdapterSha256']==hashlib.sha256(source.read_bytes()).hexdigest();(out/'fixture-revocation_audit.py').write_bytes(source.read_bytes());report['fixtureRevocationAuditEnabled']=True;report['fixtureRevocationAuditSourceSha256']=startup['revocationAuditAdapterSha256']
peer_bundle=None;peer_existed=None;peer_attempted=False
if a.peer_project:
 peer_project=a.peer_project.resolve();peer_bundle=json.loads((peer_project/'AppScope/app.json5').read_text())['app']['bundleName'];assert peer_bundle=='io.element.x.harmony.modern.externalpeer'
 peer_out=out/'external-peer';peer_out.mkdir();report['externalPeerArtifactSha256'],_=freeze(peer_project,peer_out)
 from product_peer_round import run_peer_round
 report['peerRunnerSourceSha256']=hashlib.sha256((Path(__file__).parent/'product_peer_round.py').read_bytes()).hexdigest();(out/'peer-source.py').write_bytes((Path(__file__).parent/'product_peer_round.py').read_bytes())
hdc=str(hdc_bin());port='tcp:'+str(origin.port);backend=Backend(account['backend']);phase='device-lock';existed=None;attempted=False;created_mappings=[];cleanup_mode=False
def bounded_http_timeout(timeout):
 if device_deadline is None or cleanup_mode:return timeout
 remaining=device_deadline-time.time()
 if remaining<=0:raise TimeoutError('Independent diagnostic reached its maintenance cleanup deadline')
 return min(timeout,remaining)
raw_urlopen=urllib.request.urlopen
def bounded_urlopen(*args,**kwargs):
 args=list(args)
 if len(args)>2:args[2]=bounded_http_timeout(args[2])
 else:kwargs['timeout']=bounded_http_timeout(kwargs.get('timeout',45))
 return raw_urlopen(*args,**kwargs)
if device_deadline is not None:urllib.request.urlopen=bounded_urlopen
def command(*args):
 timeout=90
 if device_deadline is not None and not cleanup_mode:
  remaining=device_deadline-time.time()
  if remaining<=0:raise TimeoutError('Independent diagnostic reached its maintenance cleanup deadline')
  timeout=min(timeout,remaining)
 if args and args[0]=='shell':args=('shell',' '.join(shlex.quote(str(value)) for value in args[1:]))
 value=subprocess.run([hdc,'-t',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
 assert value.returncode==0,'Device command failed';return value.stdout
def installed(target=None):return bool(re.search(r'^\s*'+re.escape(target or bundle)+r'\s*$',command('shell','bm','dump','-a'),re.M))
def walk(node):
 yield node.get('attributes',{})
 for child in node.get('children',[]):yield from walk(child)
def text(tree,control):return next((row.get('text','') for row in walk(tree) if row.get('id')==control),'')
def visible(tree,control):return any(row.get('id')==control and row.get('visible')!='false' for row in walk(tree))

def assert_no_product_error(tree):
 if text(tree,'client-error'):raise AssertionError('Product reported an operation error; details private')
 if text(tree,'settings-operation-error'):raise AssertionError('Actual product settings operation failed; details private')
 if text(tree,'members-operation-error'):raise AssertionError('Actual product member operation failed; details private')
 if text(tree,'client-notice') in ['Room mentions update failed','Invite rule update failed','Encrypted default update failed']:raise AssertionError('Actual product notification mutation failed; details private')
 if text(tree,'developer-settings-error'):raise AssertionError('Actual experiment preference operation failed; details private')
 if text(tree,'peer-status').startswith('FAIL '):raise AssertionError('External SDK peer failed; details private')
 if text(tree,'peer-invalid-result').startswith('FAIL '):raise AssertionError('External SDK parser rejection failed; details private')
def dump(name):
 match=re.search(r'/data/\S+\.json',command('shell','uitest','dumpLayout'));assert match
 # Dynamic Matrix identifiers contain ':' and must not become Windows paths
 # or unredacted public stage names. Static human-readable stages stay intact.
 label=name if re.fullmatch(r'[A-Za-z0-9_.-]{1,100}',name) else 'dynamic-control-'+hashlib.sha256(name.encode()).hexdigest()[:20]
 try:
  raw=command('shell','cat',match.group());(private/(label+'.json')).write_text(raw,encoding='utf8')
  report['observations'].append({'stage':label,'layoutSha256':hashlib.sha256(raw.encode()).hexdigest()});(out/'progress.json').write_text(json.dumps({'phase':phase,'lastObservation':label,'actionCount':len(report['actions']),'bundle':bundle,'artifactSha256':report['artifactSha256']}),encoding='utf8');return json.loads(raw)
 finally:command('shell','rm','-f',match.group())
ORDER=['homeserver-address','homeserver-next','oidc-login-start','signed-in-account','rooms-title','security-open','security-title','security-link-device','recovery-state','verification-state','backup-state','security-enable-recovery','recovery-key','security-back','logout','link-device-title','link-device-mobile','link-device-desktop','link-device-desktop-notice','link-device-scan-open','link-device-qr-image','link-device-error','link-device-retry','link-device-cancel']
ORDER+=['link-device-digits','link-device-digits-confirm','link-device-authorized','link-device-complete','link-device-done','peer-image-url','peer-scan','peer-status','peer-progress','peer-identity','peer-recovery','peer-restore']
ORDER+=['peer-invalid-qr','peer-invalid-result']
ORDER+=['new-room','new-room-name','new-room-topic','create-room-submit','room-details-title','room-details-id','room-encryption','room-conversation','room-members','room-invite-user','room-invite-submit','room-details-back','timeline-title','timeline-details','timeline-older','timeline-list','message-input','message-send','peer-room-id','peer-room-sync','peer-event-id','peer-event-fetch','peer-message','peer-message-send','peer-room-status','peer-room-result']
ORDER+=['settings-open','settings-title','settings-user-id','settings-device-id','settings-session-device','settings-display-name','settings-display-input','settings-display-save','settings-notif-default','settings-notif-room-mention','settings-notif-invite','settings-notif-call','settings-notif-toggle-mention','settings-notif-toggle-invite','settings-notif-mentions-only','settings-notif-all-messages','settings-refresh','settings-back']
ORDER+=['settings-developer-options','developer-settings-title','developer-qr-code-login','developer-settings-error','developer-settings-back']
ORDER+=['members-title','members-search','members-refresh','member-reason','members-back']
for control in ['rooms-search','rooms-filter-all','rooms-filter-unreads','rooms-refresh','rooms-empty','rooms-unread-unavailable']:ORDER.insert(ORDER.index('new-room'),control)
for control in ['room-read-state','room-toggle-read']:ORDER.insert(ORDER.index('room-members'),control)
ORDER.insert(ORDER.index('message-input'),'room-typing')
def swipe(tree,down):
 areas=[]
 for row in walk(tree):
  if row.get('type')=='Scroll' and row.get('visible')!='false':
   box=list(map(int,re.findall(r'-?\d+',row.get('bounds',''))))
   if len(box)==4 and box[3]-box[1]>200:areas.append(box)
 if not areas:return False # A successful ability launch can precede its first UI frame.
 assert len(areas)==1,'Expected one actual product scroll viewport'
 left,top,right,bottom=areas[0];x=left+min(40,(right-left)//4);upper=top+(bottom-top)//5;lower=bottom-(bottom-top)//5
 command('shell','uitest','uiInput','swipe',x,upper if down else lower,x,lower if down else upper,'1200')
 return True
def reveal(control):
 for attempt in range(20):
  tree=dump('locate-'+control)
  assert_no_product_error(tree)
  if visible(tree,control):return tree
  ranks=[ORDER.index(row['id']) for row in walk(tree) if row.get('id') in ORDER and row.get('visible')!='false']
  down=bool(ranks) and control in ORDER and ORDER.index(control)<sum(ranks)/len(ranks)
  if control not in ORDER:down=attempt>=10
  if not swipe(tree,down):time.sleep(.5)
 raise AssertionError('Product control unavailable')
def tap(control,name,value=None,*,hide_keyboard=True):
 for attempt in range(8):
  tree=reveal(control)
  result=tap_control(hdc,a.serial,control,name,private/(name+'-before.json'),action_type='inputText' if value is not None else 'click',text_value=value or '',replace_text=value is not None,hide_keyboard=value is not None and hide_keyboard)
  if result['performed']:
   action={key:result[key] for key in ['step','mode','targetId','performed']}
   if not re.fullmatch(r'[A-Za-z0-9_.-]{1,100}',control):action['targetId']='dynamic-control-'+hashlib.sha256(control.encode()).hexdigest()[:20]
   report['actions'].append(action);return
  if visible(tree,'client-error') and text(tree,'client-error'):raise AssertionError('Product reported an operation error')
  time.sleep(.5)
 raise AssertionError('Actual product input failed')
def wait(control,predicate=None,timeout=120):
 reveal(control);deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump('wait-'+control)
  assert_no_product_error(tree)
  if visible(tree,control) and (predicate is None or predicate(tree)):return tree
  time.sleep(.5)
 raise AssertionError('Product UI milestone timeout')
class NoRedirect(urllib.request.HTTPRedirectHandler):
 def redirect_request(self,*args,**kwargs):return None
class CompletedSignoutProbe(Exception):pass
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
if device_deadline is not None:
 raw_opener_open=opener.open
 def bounded_opener_open(*args,**kwargs):
  args=list(args)
  if len(args)>2:args[2]=bounded_http_timeout(args[2])
  else:kwargs['timeout']=bounded_http_timeout(kwargs.get('timeout',45))
  return raw_opener_open(*args,**kwargs)
 opener.open=bounded_opener_open
(out/'progress.json').write_text(json.dumps({'phase':phase,'bundle':bundle,'artifactSha256':report['artifactSha256']}),encoding='utf8')
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 try:
  phase='memory-before-install';report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeInstall']>=2048,'Insufficient memory before installation'
  phase='protect-preexisting';existed=installed();report['packageExistedBefore']=existed;assert not existed,'Pre-existing product protected'
  if peer_bundle:
   peer_existed=installed(peer_bundle);report['peerPackageExistedBefore']=peer_existed;assert not peer_existed,'Pre-existing external peer protected'
  ports=[port]+(['tcp:18889'] if peer_bundle else [])
  if startup.get('revocationOrigin'):
   endpoint=urllib.parse.urlsplit(startup['revocationOrigin']);assert endpoint.scheme=='https' and endpoint.hostname=='127.0.0.1' and endpoint.port and not endpoint.path and not endpoint.query and not endpoint.fragment
   secondary='tcp:'+str(endpoint.port)
   if secondary not in ports:ports.append(secondary)
  phase='fixture-port-mappings'
  for required_port in ports:
   mappings=command('fport','ls');existing=[line for line in mappings.splitlines() if required_port in re.findall(r'tcp:\d+',line)]
   if existing:assert all(re.findall(r'tcp:\d+',entry)==[required_port,required_port] and '[Reverse]' in entry for entry in existing),'A pre-existing mapping targets another endpoint'
   else:
    response=command('rport',required_port,required_port);assert '[Fail]' not in response,'Reverse mapping creation was rejected';created_mappings.append(required_port)
   assert any(re.findall(r'tcp:\d+',line)==[required_port,required_port] and '[Reverse]' in line for line in command('fport','ls').splitlines()),'Required reverse mapping was not established'
  report['verifiedFixturePortMappings']=ports
  attempted=True;assert 'success' in command('install','-r',out/'subject.hap').lower()
  if peer_bundle:
   peer_attempted=True;assert 'success' in command('install','-r',out/'external-peer/subject.hap').lower()
  phase='product-launch';launch=command('shell','aa','start','-a','EntryAbility','-b',bundle);report['launchSucceeded']='start ability successfully' in launch.lower();assert report['launchSucceeded']
  phase='product-homeserver-discovery';wait('homeserver-address');tap('homeserver-address','set-loopback-homeserver',account['origin']);tap('homeserver-next','connect-real-sdk');wait('oidc-login-start')
  phase='actual-browser-authorization-entry';tap('oidc-login-start','open-system-browser');deadline=time.monotonic()+75;pending=[]
  while time.monotonic()<deadline:
   database=sqlite3.connect(runtime/'oauth.sqlite')
   try:rows=database.execute("SELECT key,value FROM oauth_state WHERE bucket='requests'").fetchall()
   finally:database.close()
   pending=[(key,json.loads(value)) for key,value in rows if json.loads(value).get('redirect_uri')==bundle+'://oidc/callback' and json.loads(value).get('expires',0)>time.time()]
   if pending:break
   time.sleep(.5)
  assert len(pending)==1,'System browser did not request the actual SDK authorization page'
  dump('actual-system-browser-provider');report['actualSdkAuthorizationPageRequested']=True
  phase='controlled-external-provider-authorization';payload=urllib.parse.urlencode({'request':pending[0][0],'username':account['username'],'password':account['password']}).encode()
  try:response=opener.open(urllib.request.Request(account['origin']+'/oauth/authorize',data=payload,headers={'Content-Type':'application/x-www-form-urlencoded'}),timeout=45)
  except urllib.error.HTTPError as error:response=error
  with response:status=response.status;callback=response.headers.get('Location','')
  assert status==302 and callback.startswith(bundle+'://oidc/callback?')
  launch=command('shell','aa','start','-a','EntryAbility','-b',bundle,'-U',callback);callback='';assert 'successfully' in launch.lower()
  phase='complete-product-oauth-sign-in';tree=wait('rooms-title')
  database=sqlite3.connect(runtime/'oauth.sqlite')
  try:rows=[json.loads(value) for value, in database.execute("SELECT value FROM oauth_state WHERE bucket='access'")]
  finally:database.close()
  issued=[row for row in rows if row.get('user_id','').startswith('@'+account['username']+':')];assert len(issued)==1
  session=issued[0];headers={'Authorization':'Bearer '+session['access_token']};status,_,body=backend.request('GET','/_matrix/client/v3/account/whoami',headers=headers);who=json.loads(body)
  report['independentlyIssuedOwnerAccessTokenSha256']=hashlib.sha256(session['access_token'].encode()).hexdigest()
  assert status==200 and text(tree,'signed-in-account')==who['user_id'];report['productOAuthAndIndependentIdentityPass']=True
  if a.verify_sign_out_only:
   phase='actual-product-cold-owner-sdk-signout-probe'
   from product_signout_probe import run_signout_probe
   helper=Path(__file__).parent/'product_signout_probe.py';(out/'signout-probe-source.py').write_bytes(helper.read_bytes());report['signoutProbeSourceSha256']=hashlib.sha256(helper.read_bytes()).hexdigest();run_signout_probe(globals(),report);report['passed']=True;raise CompletedSignoutProbe()
  phase='product-security-recovery';tap('security-open','open-security');tree=wait('recovery-state')
  if text(tree,'recovery-state')!='Recovery: ENABLED':tap('security-enable-recovery','enable-real-sdk-recovery');tree=wait('recovery-state',lambda t:text(t,'recovery-state')=='Recovery: ENABLED')
  assert text(tree,'backup-state')=='Backup: ENABLED';report['productRecoveryEnabledPass']=True
  if gated:
   from product_qr_feature_round import run_feature_round
   helper=Path(__file__).parent/'product_qr_feature_round.py';(out/'qr-feature-source.py').write_bytes(helper.read_bytes());report['qrFeatureRunnerSourceSha256']=hashlib.sha256(helper.read_bytes()).hexdigest();run_feature_round(globals(),report)
  phase='product-link-mobile-qr';tap('security-link-device','open-link-panel');wait('link-device-mobile');tap('link-device-mobile','begin-mobile-link');tree=wait('link-device-qr-image')
  assert not visible(tree,'link-device-error');report['productActualSdkQrImageRendered']=True
  if peer_bundle:
   phase='actual-product-external-sdk-peer-pair';run_peer_round(globals(),peer_bundle,private,account,runtime,backend,opener,report)
  else:
   tap('link-device-cancel','cancel-mobile-link');wait('security-title');report['productMobileCancelReturnsSecurity']=True
  phase='product-desktop-back-cleanup';tap('security-link-device','reopen-link-panel');wait('link-device-desktop');tap('link-device-desktop','begin-desktop-notice');wait('link-device-desktop-notice')
  command('shell','uitest','uiInput','keyEvent','2');wait('security-title');tap('security-link-device','reopen-after-hardware-back');tree=wait('link-device-mobile');assert not visible(tree,'link-device-qr-image') and not visible(tree,'link-device-desktop-notice');report['productBackDisposesPreviousLinkFlow']=True
  tap('link-device-cancel','close-reopened-link');wait('security-title')
  if a.verify_natural_timeout:
   phase='desktop-natural-timeout-setup';tap('security-link-device','open-natural-timeout-flow');wait('link-device-desktop');tap('link-device-desktop','begin-natural-desktop-notice');wait('link-device-desktop-notice')
   started=time.monotonic();command('shell','uitest','uiInput','keyEvent','1')
   phase='desktop-natural-background-wait';report['naturalTimeoutOwnActiveBundle']=bundle
   (out/'progress.json').write_text(json.dumps({'phase':phase,'bundle':bundle,'deviceLockHeld':False,'minimumActualWaitSeconds':125}),encoding='utf8')
   flock(lock,LOCK_UN)
   try:
    while time.monotonic()-started<125:time.sleep(max(0,min(5,125-(time.monotonic()-started))))
    while psutil.virtual_memory().available//1048576<2048:
     phase='desktop-natural-memory-before-resume'
     (out/'progress.json').write_text(json.dumps({'phase':phase,'bundle':bundle,'deviceLockHeld':False,'minimumAvailableMiB':2048,'actualBackgroundElapsedSeconds':time.monotonic()-started}),encoding='utf8');time.sleep(10)
   finally:flock(lock,LOCK_EX)
   report['availableMiBBeforeNaturalResume']=psutil.virtual_memory().available//1048576;report['naturalBackgroundElapsedSeconds']=time.monotonic()-started;report['exactTwoMinuteBoundaryClaim']=False;phase='desktop-natural-timeout-observation'
   launch=command('shell','aa','start','-a','EntryAbility','-b',bundle);assert 'start ability successfully' in launch.lower()
   if final_policy:
    tree=wait('link-device-error');assert text(tree,'link-device-error')=='This linking attempt has expired.' and not visible(tree,'link-device-qr-image') and not visible(tree,'link-device-camera')
    report['productNaturalDesktopTimeoutPass']=True
   else:
    tree=wait('link-device-desktop-notice');assert not visible(tree,'link-device-error') and not visible(tree,'link-device-qr-image') and not visible(tree,'link-device-camera')
    report['productNaturalDesktopTimeoutPass']=False;report['baselineNoApplicationDeadlineObserved']=True
   report['serviceTtlExtended']=False
   tap('link-device-cancel','close-natural-expired-flow');wait('security-title')
  if a.verify_product_timeline:
   phase='actual-full-product-encrypted-timeline'
   from product_timeline_round import run_timeline_round
   report['timelineRunnerSourceSha256']=hashlib.sha256((Path(__file__).parent/'product_timeline_round.py').read_bytes()).hexdigest();(out/'timeline-source.py').write_bytes((Path(__file__).parent/'product_timeline_round.py').read_bytes())
   run_timeline_round(globals(),peer_bundle,report)
  if a.verify_product_profile:
   phase='actual-full-product-profile-and-notification-settings'
   from product_profile_round import run_profile_round
   helper=Path(__file__).parent/'product_profile_round.py';(out/'profile-source.py').write_bytes(helper.read_bytes());report['profileRunnerSourceSha256']=hashlib.sha256(helper.read_bytes()).hexdigest()
   run_profile_round(globals(),report)
  if a.verify_product_members:
   phase='actual-full-product-members-and-permissions'
   from product_members_round import run_members_round
   helper=Path(__file__).parent/'product_members_round.py';(out/'members-source.py').write_bytes(helper.read_bytes());report['membersRunnerSourceSha256']=hashlib.sha256(helper.read_bytes()).hexdigest()
   provision_helper=Path(__file__).parent/'provision_oauth_device_account.py';(out/'member-provision-source.py').write_bytes(provision_helper.read_bytes());report['memberProvisionSourceSha256']=hashlib.sha256(provision_helper.read_bytes()).hexdigest()
   run_members_round(globals(),report)
  if a.verify_product_presence:
   phase='actual-full-product-typing-and-unread'
   from product_presence_round import run_presence_round
   helper=Path(__file__).parent/'product_presence_round.py';(out/'presence-source.py').write_bytes(helper.read_bytes());report['presenceRunnerSourceSha256']=hashlib.sha256(helper.read_bytes()).hexdigest()
   provision_helper=Path(__file__).parent/'provision_oauth_device_account.py';(out/'presence-provision-source.py').write_bytes(provision_helper.read_bytes());report['presenceProvisionSourceSha256']=hashlib.sha256(provision_helper.read_bytes()).hexdigest();run_presence_round(globals(),report)
  phase='full-product-cold-restore';command('shell','aa','force-stop',bundle);command('shell','aa','start','-a','EntryAbility','-b',bundle);tree=wait('rooms-title');assert text(tree,'signed-in-account')==who['user_id'];report['productColdRestorePass']=True
  phase='full-product-real-sign-out';report['productSignOutActionAttempted']=True;tap('logout','sign-out-product');wait('homeserver-address')
  status,_,_=backend.request('GET','/_matrix/client/v3/account/whoami',headers=headers);report['postSdkLogoutIndependentWhoamiStatus']=status;assert status==401;report['productSignOutRevokesRealSession']=True
  report['passed']=True
 except CompletedSignoutProbe:pass
 except BaseException as error:
  report['failedPhase']=phase;report['errorType']=type(error).__name__; (private/'failure.txt').write_text(traceback.format_exc(),encoding='utf8')
  try:
   failure=dump('failure');error_text=text(failure,'client-error')
   if error_text:report['productClientErrorSha256']=hashlib.sha256(error_text.encode()).hexdigest()
  except BaseException:pass
 finally:
  cleanup_mode=True;report['cleanupStartedAtUtc']=datetime.now(timezone.utc).isoformat()
  if existed is False:
   try:
    if attempted and installed():command('shell','aa','force-stop',bundle);command('uninstall',bundle)
    report['absenceVerified']=not installed()
    if not report['absenceVerified']:report['passed']=False
   except BaseException:report['absenceVerified']=False;report['passed']=False
  if peer_existed is False:
   try:
    if peer_attempted and installed(peer_bundle):command('shell','aa','force-stop',peer_bundle);command('uninstall',peer_bundle)
    report['peerAbsenceVerified']=not installed(peer_bundle)
    if not report['peerAbsenceVerified']:report['passed']=False
   except BaseException:report['peerAbsenceVerified']=False;report['passed']=False
  for created_port in created_mappings:
   try:
    command('fport','rm',created_port,created_port)
    assert all(created_port not in re.findall(r'tcp:\d+',line) for line in command('fport','ls').splitlines())
   except BaseException:report['portMappingCleanupFailed']=True;report['passed']=False
  (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
try:
 cleanup=backend.login(account['username'],account['password'],'ProductCleanup'+secrets.token_hex(4));headers={'Authorization':'Bearer '+cleanup['access_token'],'Content-Type':'application/json'};payload={'erase':False}
 status,_,body=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
 if status==401:
  payload['auth']={'type':'m.login.password','identifier':{'type':'m.id.user','user':account['username']},'password':account['password'],'session':json.loads(body).get('session','')};status,_,_=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
 report['temporaryAccountDeactivated']=status==200
 if status==200:account.update(password='',deactivated=True);(runtime/'device-account.json').write_text(json.dumps(account),encoding='utf8')
 else:report['passed']=False
except BaseException:report['temporaryAccountDeactivated']=False;report['passed']=False
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');(out/'progress.json').write_text(json.dumps({'phase':'finished','passed':report['passed'],'bundle':bundle,'deviceLockHeld':False,'absenceVerified':report.get('absenceVerified'),'peerAbsenceVerified':report.get('peerAbsenceVerified')}),encoding='utf8');print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
