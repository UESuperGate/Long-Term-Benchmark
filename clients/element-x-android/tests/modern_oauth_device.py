"""Real SDK OAuth/Asset/SQLite milestone with controlled authorization transport.
No full callback query, code, token or serialized session is written to public audits.
"""
from pathlib import Path
import argparse,hashlib,json,re,shlex,shutil,sqlite3,ssl,subprocess,sys,time,traceback,urllib.request,urllib.parse,urllib.error,secrets
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'));sys.path.insert(0,str(Path(__file__).parent/'fixtures'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
from oauth_gateway import Backend
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');p.add_argument('--initialize-recovery',action='store_true');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();hdc=str(hdc_bin());bundle=json.loads((project/'AppScope/app.json5').read_text())['app']['bundleName'];assert bundle.startswith('io.element.x.harmony.modern.oauth')
runtime=ROOT/'work/elementx-oauth-runtime-private';private=runtime/('device-run-'+secrets.token_hex(8));private.mkdir();(private/'.gitignore').write_text('*\n');account=json.loads((runtime/'device-account.json').read_text());assert account['owned'] and re.fullmatch(r'ltboauthdevice[a-f0-9]{12}',account['username'])
report={'passed':False,'kind':'modern-sdk-oauth-native-session-component','agentResult':False,'fullClientParity':False,'completeTaskPass':False,'protocolOnlyNoRoomSync':True,'sdkOAuthLoginPass':False,'sdkOAuthColdRestorePass':False,'sdkSecretsInitializationPass':False,'bundle':bundle,'actions':[],'testSourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest()};(out/'test-source.py').write_bytes(Path(__file__).read_bytes());phase='freeze'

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
   if attrs.get('id')=='oauth-url' and raw:attrs[field]='<OAuth URL sha256='+hashlib.sha256(raw.encode()).hexdigest()+'>'
   elif raw.startswith('FAIL '):attrs[field]='FAIL (details retained privately)'
   elif '://oidc/callback?' in raw:attrs[field]='<OAuth callback query redacted>'
 return value

def dump(name):
 remote=re.search(r'/data/\S+\.json',command('shell','uitest','dumpLayout'));assert remote,'Layout path unavailable'
 raw=command('shell','cat',remote.group());(private/(name+'.json')).write_text(raw,encoding='utf8');tree=json.loads(raw);(out/(name+'.json')).write_text(json.dumps(sanitize(tree)),encoding='utf8');return tree

def wait(name,predicate):
 deadline=time.monotonic()+160
 while time.monotonic()<deadline:
  tree=dump(name)
  if predicate(tree):return tree
  if text(tree,'oauth-result').startswith('FAIL '):raise AssertionError('Native SDK operation failed; details private')
  time.sleep(1)
 raise AssertionError('Native milestone timeout')

def tap(control,name):
 action=tap_control(hdc,a.serial,control,name,private/(name+'-before.json'),action_type='click');report['actions'].append(action);assert action['performed'],'Visible control operation failed'

with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
 flock(lock,LOCK_EX);receipt=json.loads((project/'.benchmark-build-receipt.json').read_text());hap=project/'entry/build/default/outputs/default/entry-default-unsigned.hap';digest=hashlib.sha256(hap.read_bytes()).hexdigest();assert any(x['sha256']==digest for x in receipt['artifacts']);shutil.copy2(hap,out/'subject.hap');report['artifactSha256']=digest;(out/'build-receipt.json').write_text(json.dumps(receipt,indent=2),encoding='utf8')

class NoRedirect(urllib.request.HTTPRedirectHandler):
 def redirect_request(self,*args,**kwargs):return None
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPSHandler(context=ssl.create_default_context(cafile=str(runtime/'tls/root.pem'))),NoRedirect())
backend=Backend(account['backend']);existed=None;attempted=False;mapping_created=False
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 try:
  phase='preinstall';existed=installed();report['packageExistedBefore']=existed;assert not existed,'Pre-existing application is protected'
  mappings=command('fport','ls');mapping_created='tcp:18786' not in mappings
  if mapping_created:command('rport','tcp:18786','tcp:18786')
  attempted=True;result=command('install','-r',out/'subject.hap');assert 'success' in result.lower(),'Component installation failed';report['installed']=True
  command('shell','aa','start','-a','EntryAbility','-b',bundle);wait('ready',lambda tree:'Ready'==text(tree,'oauth-result'))
  phase='sdk-oauth-start';tap('oauth-start','start');tree=wait('authorize',lambda tree:bool(text(tree,'oauth-url')));url=text(tree,'oauth-url');assert url.startswith(account['origin']+'/oauth/authorize?'),'Unexpected authorization origin';report['authorizationRequestSha256']=hashlib.sha256(url.encode()).hexdigest()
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
  if a.initialize_recovery:
   phase='sdk-secret-initialization';tap('oauth-recovery','recovery');tree=wait('recovered',lambda tree:text(tree,'oauth-result')=='PASS SDK recovery initialized');state=json.loads(text(tree,'oauth-recovery-status'));report['recoveryStates']=state;assert state['recoveryState']=='ENABLED','SDK recovery state is not enabled';report['sdkSecretsInitializationPass']=True
  report['passed']=True
 except BaseException as error:
  (private/'failure.txt').write_text(traceback.format_exc(),encoding='utf8');report['errorType']=type(error).__name__;report['failedPhase']=phase
 finally:
  if existed is False:
   try:
    if attempted and installed():command('shell','aa','force-stop',bundle);command('uninstall',bundle)
    report['absenceVerified']=not installed()
    if not report['absenceVerified']:report['passed']=False
   except BaseException:report['absenceVerified']=False;report['passed']=False
  else:report['absenceVerified']=False
  if mapping_created:
   try:command('fport','rm','tcp:18786','tcp:18786')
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
