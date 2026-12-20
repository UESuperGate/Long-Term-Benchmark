"""Unmodified pinned Android APK: real browser OAuth and cold session entry.

This is an OAuth milestone, not Link Device/task completion. All transient
layouts, callback URI and credentials remain in an ignored private directory.
"""
from pathlib import Path
import argparse,hashlib,json,re,secrets,shlex,sqlite3,subprocess,sys,time,traceback,urllib.parse,urllib.request,urllib.error,xml.etree.ElementTree as ET,psutil
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'));sys.path.insert(0,str(Path(__file__).parent/'fixtures'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import android_sdk
from provision_oauth_device_account import provision
from oauth_gateway import Backend
p=argparse.ArgumentParser();p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--authority-runtime',type=Path,required=True);p.add_argument('--account-runtime',type=Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--prepare-only',action='store_true');p.add_argument('--controlled-browser-handoff',action='store_true');p.add_argument('--intent-observer-report',type=Path);p.add_argument('--observer-signer-proof',type=Path);p.add_argument('--inspect-link-entry',action='store_true');a=p.parse_args()
assert not a.intent_observer_report or a.controlled_browser_handoff,'Observer is limited to the declared controlled browser transport'
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);build=json.loads(a.build_report.read_text());assert build['passed'] and build['androidRef'] in ['v26.05.0','v26.08.2'];artifact=next(v for v in build['artifacts'] if v['abis']==['x86_64']);apk=Path(artifact['path']);assert hashlib.file_digest(apk.open('rb'),'sha256').hexdigest()==artifact['sha256']
authority=a.authority_runtime.resolve();account_runtime=a.account_runtime.resolve();assert authority.is_relative_to(ROOT/'work') and account_runtime.is_relative_to(ROOT/'work') and account_runtime.name.endswith('-private')
private=account_runtime/('android-oauth-'+secrets.token_hex(8));private.mkdir(parents=True);(account_runtime/'.gitignore').write_text('*\n');(private/'.gitignore').write_text('*\n')
adb=str(android_sdk()/'platform-tools/adb.exe');bundle='io.element.android.x.debug';report={'passed':False,'prepared':True,'kind':'unmodified-pinned-android-oauth-milestone','androidRef':build['androidRef'],'androidCommit':build['androidCommit'],'artifactSha256':artifact['sha256'],'bundle':bundle,'fullClientParity':False,'completeTaskPass':False,'linkDeviceClaim':False,'realBrowserGET':False,'originalCompleteBrowserFlowPass':False,'authorizationTransport':'controlled_actual_sdk_browser_intent' if a.controlled_browser_handoff else 'original_system_browser','actions':[],'observations':[]};(out/'runner.py').write_bytes(Path(__file__).read_bytes());phase='prepare';existed=None;attempted=False;account=None;created_reverse=False
if a.controlled_browser_handoff:
 from original_browser_handoff import sdk_authorization_uri
 helper=Path(__file__).with_name('original_browser_handoff.py');(out/'browser-handoff-source.py').write_bytes(helper.read_bytes());report['browserHandoffSourceSha256']=hashlib.sha256(helper.read_bytes()).hexdigest()
observer_bundle='ltb.elementx.authobserver';observer_existed=None;observer_attempted=False;observer_process=None;observer_stream=None;observer_nonce=secrets.token_hex(16)
own_log_process=None;own_log_stream=None
if a.intent_observer_report:
 observer=json.loads(a.intent_observer_report.read_text());assert observer['passed']
 if observer['referenceApkSha256']!=artifact['sha256']:
  assert a.observer_signer_proof,'Another exact reference needs its own verified signer proof'
  proof=json.loads(a.observer_signer_proof.read_text());assert proof['passed'] and proof['observerArtifactSha256']==observer['artifactSha256'] and proof['signerCertificateSha256']==observer['sameSignerCertificateSha256']
  assert any(row['sameSigner'] and row['referenceApkSha256']==artifact['sha256'] and row['androidCommit']==build['androidCommit'] and row['sourceBuildReportSha256']==hashlib.sha256(a.build_report.read_bytes()).hexdigest() for row in proof['references'])
  (out/'observer-signer-proof.json').write_bytes(a.observer_signer_proof.read_bytes());report['observerReferenceSignerProofSha256']=hashlib.sha256(a.observer_signer_proof.read_bytes()).hexdigest()
 observer_apk=a.intent_observer_report.resolve().parent/'subject.apk';assert hashlib.file_digest(observer_apk.open('rb'),'sha256').hexdigest()==observer['artifactSha256']
 report['observerArtifactSha256']=observer['artifactSha256'];report['originalProcessHasTestOnlyIntentObserver']=True
 shutil_observer=out/'intent-observer.apk';shutil_observer.write_bytes(observer_apk.read_bytes())
def command(*args):
 report['deviceCommandStarted']=True
 if args and args[0]=='shell':args=('shell',' '.join(shlex.quote(str(v)) for v in args[1:]))
 r=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90);assert r.returncode==0,'Android command failed';return r.stdout
def installed(package=None):
 package=package or bundle;return 'package:'+package in command('shell','pm','list','packages',package).splitlines()
def dump(stage):
 remote='/data/local/tmp/elementx-original-'+secrets.token_hex(8)+'.xml'
 try:
  command('shell','uiautomator','dump',remote);raw=command('shell','cat',remote);tree=ET.fromstring(raw);(private/(stage+'.xml')).write_text(raw,encoding='utf8');report['observations'].append({'stage':stage,'layoutSha256':hashlib.sha256(raw.encode()).hexdigest()});(out/'progress.json').write_text(json.dumps({'phase':phase,'observations':len(report['observations']),'bundle':bundle}));return tree
 finally:command('shell','rm','-f',remote)
def matches(node,label):return node.get('text')==label or node.get('content-desc')==label or node.get('resource-id','').endswith(label)
def authenticated_screen(tree):
 texts=[node.get('text','') for node in tree.iter('node') if node.get('package')==bundle]
 return any(value in ['Chats','Confirm your digital identity','Device verified','Allow notifications and never miss a message','Set up recovery','Create a PIN'] or value.startswith('Help improve ') for value in texts)
def edit_values(tree):return [node.get('text','') for node in tree.iter('node') if node.get('class')=='android.widget.EditText']
def wait(stage,predicate,timeout=90):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  try:tree=dump(stage)
  except (AssertionError,ET.ParseError):time.sleep(1);continue
  if predicate(tree):return tree
  time.sleep(1)
 raise AssertionError('Original Android UI milestone timeout')
def tap(label,stage):
 tree=wait(stage,lambda t:any(matches(n,label) and n.get('enabled')=='true' for n in t.iter('node')))
 rows=[n for n in tree.iter('node') if matches(n,label) and n.get('enabled')=='true'];assert len(rows)==1
 left,top,right,bottom=map(int,re.findall(r'-?\d+',rows[0].get('bounds','')));assert right>left and bottom>top;command('shell','input','tap',(left+right)//2,(top+bottom)//2);report['actions'].append({'stage':stage,'realUi':True})
def records(bucket):
 db=sqlite3.connect(authority/'oauth.sqlite')
 try:return [(key,json.loads(value)) for key,value in db.execute('SELECT key,value FROM oauth_state WHERE bucket=?',(bucket,))]
 finally:db.close()
class NoRedirect(urllib.request.HTTPRedirectHandler):
 def redirect_request(self,*args,**kwargs):return None
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
if a.prepare_only:
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report));raise SystemExit(0)
try:
 phase='host-fixture-preflight';report['deviceLeaseAcquired']=False;report['deviceCommandStarted']=False
 startup=json.loads((authority/'server.stdout.jsonl').read_text(encoding='utf8').splitlines()[0]);assert startup['origin']=='http://127.0.0.1:18886'
 with opener.open(startup['origin']+'/_matrix/client/versions',timeout=10) as response:
  versions=json.load(response);assert response.status==200 and versions.get('unstable_features',{}).get('org.matrix.simplified_msc3575') is True
 report['fixtureHttpReadyBeforeDeviceLease']=True
 while psutil.virtual_memory().available//1048576<2048:time.sleep(10)
 with lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
  flock(lock,LOCK_EX)
  report['deviceLeaseAcquired']=True
  try:
   phase='protect-preexisting';existed=installed();report['packageExistedBefore']=existed;assert not existed,'Pre-existing original app protected';assert psutil.virtual_memory().available//1048576>=2048
   if a.intent_observer_report:
    observer_existed=installed(observer_bundle);report['observerPackageExistedBefore']=observer_existed;assert not observer_existed,'Pre-existing observer protected'
   report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576
   phase='fixture-identity'
   startup=json.loads((authority/'server.stdout.jsonl').read_text(encoding='utf8').splitlines()[0])
   for field,name in [('sourceSha256','oauth_gateway.py'),('nativeSyncAdapterSha256','native_room_sync.py'),('nativeSyncBaseAdapterSha256','empty_native_sync.py'),('nativeProfilesAdapterSha256','native_profiles.py')]:
    assert startup[field]==hashlib.sha256((Path(__file__).parent/'fixtures'/name).read_bytes()).hexdigest(),'Frozen fixture source mismatch'
    report[field]=startup[field]
   (out/'fixture-startup.json').write_text(json.dumps(startup,indent=2)+'\n',encoding='utf8')
   phase='owned-account';provision(account_runtime,'http://127.0.0.1:18886');account=json.loads((account_runtime/'device-account.json').read_text());backend=Backend(account['backend'])
   phase='reverse-mapping';mapping='tcp:18886';existing=command('reverse','--list').splitlines();rows=[line for line in existing if mapping in line.split()]
   if rows:assert all(line.split()[-2:]==[mapping,mapping] for line in rows),'Existing Android mapping protected'
   else:command('reverse',mapping,mapping);created_reverse=True
   assert any(line.split()[-2:]==[mapping,mapping] for line in command('reverse','--list').splitlines())
   before_requests={key for key,_ in records('requests')};before_clients={key for key,_ in records('clients')};phase='install';attempted=True;assert 'Success' in command('install',apk)
   phase='launch'
   if a.intent_observer_report:
    observer_attempted=True;assert 'Success' in command('install',out/'intent-observer.apk')
    observer_stream=(private/'instrumentation.stdout.txt').open('w',encoding='utf8')
    observer_process=subprocess.Popen([adb,'-s',a.serial,'shell','am','instrument','-w','-e','nonce',observer_nonce,observer_bundle+'/ltb.elementx.authobserver.OriginalAuthIntentObserver'],stdout=observer_stream,stderr=subprocess.STDOUT)
   else:
    result=command('shell','monkey','-p',bundle,'-c','android.intent.category.LAUNCHER','1');assert 'Events injected: 1' in result
   phase='manual-provider';tap('Sign in manually','original-manual-sign-in')
   # Record only this round's original app process, privately. OAuth URLs and
   # SDK diagnostics can contain secrets and must never enter public reports.
   app_pid=command('shell','pidof',bundle).strip();assert re.fullmatch(r'[0-9]+',app_pid)
   own_log_stream=(private/'original-own-pid.log').open('w',encoding='utf8')
   own_log_process=subprocess.Popen([adb,'-s',a.serial,'logcat','--pid='+app_pid,'-v','threadtime','-T','1'],stdout=own_log_stream,stderr=subprocess.STDOUT)
   report['privateOriginalOwnPidLogCapture']=True
   if build['androidRef']=='v26.05.0':
    # Frozen base has a provider confirmation page before its actual edit view.
    tap('Change account provider','original-base-change-provider')
    tap('Other','original-base-other-provider')
   tree=wait('original-provider-field',lambda t:any(n.get('class')=='android.widget.EditText' for n in t.iter('node')));fields=[n for n in tree.iter('node') if n.get('class')=='android.widget.EditText'];assert len(fields)==1
   left,top,right,bottom=map(int,re.findall(r'-?\d+',fields[0].get('bounds','')));command('shell','input','tap',(left+right)//2,(top+bottom)//2)
   # Ctrl+A is unreliable in this Compose field under instrumentation. Real
   # End/Delete input is bounded by the observed value, then independently read.
   command('shell','input','keyevent','KEYCODE_MOVE_END',*(['67']*min(128,max(32,len(fields[0].get('text',''))+16))))
   wait('original-provider-cleared',lambda t:edit_values(t)==[''],timeout=15)
   command('shell','input','text',account['origin']);wait('original-provider-exact-origin',lambda t:edit_values(t)==[account['origin']],timeout=15)
   report['originalProviderEntryVerifiedExact']=True
   command('shell','input','keyevent','4');wait('original-provider-after-ime',lambda t:edit_values(t)==[account['origin']],timeout=15)
   if build['androidRef']=='v26.05.0':
    tap(account['origin'].removeprefix('http://').removeprefix('https://'),'original-base-select-provider-result')
   tap('Continue','original-provider-continue')
   phase='real-sdk-browser-authorization';deadline=time.monotonic()+90;pending=[];local_rationale_handled=False;network_permission_handled=False;last_permission_check=0;handoff_requested=False;last_handoff_check=0
   while time.monotonic()<deadline:
    pending=[(key,row) for key,row in records('requests') if key not in before_requests and row.get('redirect_uri')=='io.element.android.debug:/' and row.get('expires',0)>time.time()]
    if pending:break
    if not network_permission_handled and time.monotonic()-last_permission_check>4:
     last_permission_check=time.monotonic()
     tree=dump('original-local-network-or-provider')
     if any(matches(n,'Allow access to local network') for n in tree.iter('node')):
      tap('Allow access','original-local-network-rationale-allow');local_rationale_handled=True
     permission=next((n for n in tree.iter('node') if n.get('resource-id')=='com.android.permissioncontroller:id/permission_message'),None)
     if local_rationale_handled and permission is not None and permission.get('text')=='Allow Element X dbg to find, connect to, and determine the relative position of nearby devices?':
      tap('com.android.permissioncontroller:id/permission_allow_button','original-system-local-network-allow');network_permission_handled=True
    if a.controlled_browser_handoff and not handoff_requested and time.monotonic()-last_handoff_check>4:
     last_handoff_check=time.monotonic()
     if a.intent_observer_report:
      name='files/ltb-auth-intent-'+observer_nonce+'.json';encoded=command('shell','run-as',bundle,'sh','-c','if [ -f '+name+' ]; then cat '+name+'; fi')
      if encoded:
       observed=json.loads(encoded);assert observed['source']=='actual_sdk_activity_intent' and observed['intentModified'] is False and observed['activityResultSubstituted'] is False
       (private/'actual-sdk-intent-observer.json').write_text(encoded,encoding='utf8');raw='dat='+observed['originalUri'];report['actualSdkIntentObservedWithoutInterception']=True
      else:raw=''
     else:
      raw=command('shell','dumpsys','activity','-a','-p','com.android.chrome','activities');(private/'actual-browser-activity-intent.txt').write_text(raw,encoding='utf8')
     clients={key for key,row in records('clients') if key not in before_clients and 'io.element.android.debug:/' in row.get('redirect_uris',[])}
     try:actual_uri=sdk_authorization_uri(raw,account['origin'],clients)
     except ValueError:actual_uri=None
     if actual_uri:
      with opener.open(actual_uri,timeout=20) as response:assert response.status==200
      actual_uri=None;handoff_requested=True;report['actualOriginalSdkIntentForwardedWithoutReconstruction']=True
    time.sleep(.5)
   assert len(pending)==1,'Original SDK authorization page not reached';report['actualOriginalSdkAuthorizationPageRequested']=True;report['realBrowserGET']=not handoff_requested;dump('original-browser-or-controlled-provider-entry')
   phase='controlled-external-provider-authorization';form=urllib.parse.urlencode({'request':pending[0][0],'username':account['username'],'password':account['password']}).encode()
   try:response=opener.open(urllib.request.Request(account['origin']+'/oauth/authorize',data=form,headers={'Content-Type':'application/x-www-form-urlencoded'}),timeout=45)
   except urllib.error.HTTPError as error:response=error
   with response:status=response.status;callback=response.headers.get('Location','')
   assert status==302 and callback.startswith('io.element.android.debug:/?');form=b''
   phase='real-sdk-app-callback';result=command('shell','am','start','-W','-a','android.intent.action.VIEW','-d',callback,bundle);callback='';assert 'Status: ok' in result
   deadline=time.monotonic()+90;issued=[]
   while time.monotonic()<deadline:
    issued=[row for _,row in records('access') if row.get('user_id','').startswith('@'+account['username']+':')]
    if issued:break
    time.sleep(.5)
   assert len(issued)==1;session=issued[0];status,_,raw=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+session['access_token']});who=json.loads(raw);assert status==200 and who['device_id']==session['device'];report['realOriginalSdkOAuthBackendIdentityPass']=True
   phase='original-post-auth-ui';tree=wait('original-post-auth-ui',authenticated_screen);assert not any(matches(n,'Sign in manually') for n in tree.iter('node'));report['originalAppPostAuthenticationUiPass']=True
   if build['androidRef']=='v26.08.2':
    db=sqlite3.connect(authority/'oauth.sqlite')
    try:
     acknowledged=False
     for value,binding in db.execute('SELECT value,binding FROM empty_native_sync_pos WHERE acknowledged>0'):
      state=json.loads(value);expected=hashlib.sha256(('Bearer '+session['access_token']+'\0'+state.get('connection_id','')).encode()).hexdigest()
      if binding==expected and state.get('user_id')==who['user_id'] and state.get('extensions',{}).get('org.matrix.msc4262.profiles',{}).get('enabled') is True and who['user_id'] in state.get('profile_delivered',{}):acknowledged=True
     assert acknowledged,'Original final SDK did not acknowledge actual profile extension response'
     report['actualOriginalSdkProfilesExtensionAcknowledged']=True;report['originalSdkProfileCallbackClaim']=False
    finally:db.close()
   phase='original-cold-restore';request_keys={key for key,row in records('requests') if row.get('redirect_uri')=='io.element.android.debug:/'};command('shell','am','force-stop',bundle);command('shell','monkey','-p',bundle,'-c','android.intent.category.LAUNCHER','1');tree=wait('original-cold-session-ui',authenticated_screen)
   assert not any(matches(n,'Sign in manually') for n in tree.iter('node'));assert {key for key,row in records('requests') if row.get('redirect_uri')=='io.element.android.debug:/'}==request_keys;report['originalColdEntryWithoutNewAuthorizationPass']=True
   if a.inspect_link_entry:
    phase='original-link-entry-ui'
    import original_link_entry_round
    helper=Path(original_link_entry_round.__file__);(out/'link-entry-source.py').write_bytes(helper.read_bytes());report['originalLinkEntrySourceSha256']=hashlib.sha256(helper.read_bytes()).hexdigest()
    original_link_entry_round.run(wait,tap,command,matches,report)
   report['passed']=True
  except BaseException as error:
   report['failedPhase']=phase;report['errorType']=type(error).__name__; (private/'failure.txt').write_text(traceback.format_exc(),encoding='utf8')
   try:dump('failure')
   except BaseException:pass
  finally:
   if attempted and existed is False:
    try:
     # Original tracing defaults to app-private cache/logs, not logcat. Only
     # copy this disposable round's own diagnostic directory before uninstall.
     logs=subprocess.run([adb,'-s',a.serial,'exec-out','run-as',bundle,'tar','-cf','-','cache/logs'],capture_output=True,timeout=20)
     if logs.returncode==0:
      (private/'original-private-tracing.tar').write_bytes(logs.stdout);report['privateOriginalTracingArchiveSha256']=hashlib.sha256(logs.stdout).hexdigest();report['privateOriginalTracingArchiveBytes']=len(logs.stdout)
     else:report['privateOriginalTracingArchiveAvailable']=False
    except BaseException:report['privateOriginalTracingArchiveAvailable']=False
   if own_log_process is not None:
    try:
     own_log_process.terminate();own_log_process.wait(timeout=10);report['ownPidLogHostProcessExited']=True
    except BaseException:report['ownPidLogHostProcessExited']=False;report['passed']=False
    finally:own_log_stream.close()
    try:report['privateOriginalOwnPidLogSha256']=hashlib.sha256((private/'original-own-pid.log').read_bytes()).hexdigest()
    except BaseException:report['passed']=False
   if observer_process is not None:
    try:
     if installed():command('shell','run-as',bundle,'touch','files/ltb-auth-intent-'+observer_nonce+'.stop')
     observer_process.wait(timeout=5)
    except BaseException:pass # Uninstall/force-stop below also terminates our target process.
   if existed is False:
    try:
     if attempted and installed():command('shell','am','force-stop',bundle);report['uninstallConfirmed']='Success' in command('uninstall',bundle)
     report['absenceVerified']=not installed();report['passed']=report['passed'] and report['absenceVerified']
    except BaseException:report['absenceVerified']=False;report['passed']=False
   if observer_existed is False:
    try:
     if observer_attempted and installed(observer_bundle):command('uninstall',observer_bundle)
     report['observerAbsenceVerified']=not installed(observer_bundle);report['passed']=report['passed'] and report['observerAbsenceVerified']
    except BaseException:report['observerAbsenceVerified']=False;report['passed']=False
   if observer_process is not None:
    try:observer_process.wait(timeout=5);report['observerHostProcessExited']=True
    except subprocess.TimeoutExpired:observer_process.terminate();observer_process.wait(timeout=5);report['observerHostProcessExited']=True;report['passed']=False
   if observer_stream:observer_stream.close()
   if created_reverse:
    try:command('reverse','--remove','tcp:18886');report['ownReverseRemoved']=all('tcp:18886' not in row.split() for row in command('reverse','--list').splitlines());assert report['ownReverseRemoved']
    except BaseException:report['passed']=False
except BaseException as error:
 report['failedPhase']=phase;report['errorType']=type(error).__name__;(private/'failure.txt').write_text(traceback.format_exc(),encoding='utf8')
finally:
 if account:
  try:
   cleanup=backend.login(account['username'],account['password'],'OriginalAndroidCleanup'+secrets.token_hex(4));headers={'Authorization':'Bearer '+cleanup['access_token'],'Content-Type':'application/json'};payload={'erase':False};status,_,body=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
   if status==401:payload['auth']={'type':'m.login.password','identifier':{'type':'m.id.user','user':account['username']},'password':account['password'],'session':json.loads(body).get('session','')};status,_,_=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
   report['temporaryAccountDeactivated']=status==200
   if status==200:account.update(password='',deactivated=True);(account_runtime/'device-account.json').write_text(json.dumps(account))
   else:report['passed']=False
  except BaseException:report['temporaryAccountDeactivated']=False;report['passed']=False
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');(out/'progress.json').write_text(json.dumps({'phase':'finished','passed':report['passed'],'absenceVerified':report.get('absenceVerified')}));print(json.dumps(report))
raise SystemExit(0 if report['passed'] else 1)
