"""OAuth transport milestone against real controlled Matrix; no native/crypto claim."""
from pathlib import Path
import argparse,base64,hashlib,json,secrets,shutil,ssl,subprocess,sys,threading,urllib.parse,urllib.request,urllib.error
from contextlib import contextmanager
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(Path(__file__).parent/'fixtures'))
from oauth_gateway import Authority,Backend,Server,State,DEVICE_SCOPE,CONTRACT,DEVICE_GRANT
from empty_native_sync import EmptyNativeSync,PATH as NATIVE_SYNC_PATH,FEATURE as NATIVE_SYNC_FEATURE
from local_tls import create
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--enable-qr',action='store_true');p.add_argument('--loopback-http',action='store_true');p.add_argument('--enable-empty-native-sss',action='store_true');a=p.parse_args();out=a.evidence.resolve();out.mkdir(exist_ok=False,parents=True)
report={'passed':False,'kind':'host-oauth-real-matrix-backend','agentResult':False,'fullClientParity':False,'completeTaskPass':False,'nativeSdkSessionPass':False,'contract':CONTRACT,'transport':'loopback_http' if a.loopback_http else 'verified_https','tlsTransportClaim':not a.loopback_http,'nativeSyncScope':'empty_real_matrix_accounts' if a.enable_empty_native_sss else None,'checks':[]}
if a.enable_empty_native_sss:report['nativeSyncAdapterSha256']=hashlib.sha256((Path(__file__).parent/'fixtures/empty_native_sync.py').read_bytes()).hexdigest()
backend=Backend('http://127.0.0.1:18769');user='ltboauth'+secrets.token_hex(6);password=secrets.token_urlsafe(32);server=None;thread=None;created=False
class NoRedirect(urllib.request.HTTPRedirectHandler):
 def redirect_request(self,*args,**kwargs):return None

def check(name,condition):
 report['activeCheck']=name
 assert condition,name
 report['checks'].append({'name':name,'passed':True});report.pop('activeCheck',None)
private_root=ROOT/'work/elementx-oauth-host-private';private_root.mkdir(exist_ok=True);(private_root/'.gitignore').write_text('*\n',encoding='utf8')
@contextmanager
def private_fixture():
 directory=(private_root/('run-'+secrets.token_hex(12))).resolve();assert directory.is_relative_to(private_root.resolve());directory.mkdir()
 try:yield directory
 finally:
  assert directory.resolve().is_relative_to(private_root.resolve())
  shutil.rmtree(directory)
with private_fixture() as temporary:
 private=Path(temporary).resolve();assert private.is_relative_to(private_root.resolve());root,certificate,key=create(private);credentials=private/'password';credentials.write_text(password)
 try:
  binary=ROOT/'audits/native_dependency_migration_20261210/matrix-services-build-v1/create-account.exe'
  registration=subprocess.run([str(binary),'-config',str(ROOT/'_sources/integration-services/private/matrix-dendrite.yaml'),'-url',backend.url,'-username',user,'-passwordfile',str(credentials)],capture_output=True,timeout=60)
  check('real-backend-account-registration',registration.returncode==0);created=True
  native_sync=EmptyNativeSync(backend,private/'oauth.sqlite') if a.enable_empty_native_sss else None
  authority=Authority(State(private/'oauth.sqlite'),backend,'http://127.0.0.1:0' if a.loopback_http else 'https://127.0.0.1:0',a.enable_qr,native_sync);server=Server(('127.0.0.1',0),authority);origin=('http://' if a.loopback_http else 'https://')+'127.0.0.1:'+str(server.server_port);authority.origin=origin
  if not a.loopback_http:
   context=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);context.load_cert_chain(certificate,key);server.socket=context.wrap_socket(server.socket,server_side=True)
  thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
  opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPSHandler(context=ssl.create_default_context(cafile=str(root))),NoRedirect())
  def request(path,method='GET',value=None,form=False):
   payload=urllib.parse.urlencode(value).encode() if form and value is not None else (json.dumps(value).encode() if value is not None else None)
   req=urllib.request.Request(origin+path,data=payload,method=method,headers={'Content-Type':'application/x-www-form-urlencoded' if form else 'application/json'})
   try:response=opener.open(req,timeout=60)
   except urllib.error.HTTPError as error:response=error
   with response:return response.status,dict(response.headers),response.read()
  status,_,body=request('/_matrix/client/v1/auth_metadata');check('loopback-http-oauth-metadata' if a.loopback_http else 'verified-tls-and-oauth-metadata',status==200 and json.loads(body)['issuer']==origin)
  redirect='ltb-oauth-host://oidc/callback';status,_,body=request('/oauth/register','POST',{'redirect_uris':[redirect],'token_endpoint_auth_method':'none'});client=json.loads(body)['client_id'];check('dynamic-client-registration',status==201)
  verifier=secrets.token_urlsafe(48);challenge=base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b'=').decode();state=secrets.token_urlsafe(20)
  query={'client_id':client,'redirect_uri':redirect,'response_type':'code','state':state,'code_challenge_method':'S256','code_challenge':challenge,'scope':'urn:matrix:org.matrix.msc2967.client:api:* '+DEVICE_SCOPE+'LtbOAuthHost'+secrets.token_hex(4)}
  status,_,body=request('/oauth/authorize?'+urllib.parse.urlencode(query));import re
  nonce=re.search(r'name="request" value="([^"]+)"',body.decode()).group(1);check('authorization-request-bound-to-client-and-pkce',status==200)
  status,_,_=request('/oauth/authorize','POST',{'request':nonce,'username':user,'password':'incorrect'},True);check('wrong-password-rejected-by-real-backend',status==403)
  status,headers,_=request('/oauth/authorize','POST',{'request':nonce,'username':user,'password':password},True);returned=urllib.parse.parse_qs(urllib.parse.urlsplit(headers['Location']).query);code=returned['code'][0];check('real-password-authorizes-only-bound-redirect',status==302 and returned['state']==[state])
  exchange={'grant_type':'authorization_code','client_id':client,'redirect_uri':redirect,'code':code,'code_verifier':secrets.token_urlsafe(48)}
  status,_,_=request('/oauth/token','POST',exchange,True);check('wrong-pkce-verifier-rejected',status==400)
  exchange['code_verifier']=verifier;status,_,body=request('/oauth/token','POST',exchange,True);tokens=json.loads(body);check('valid-pkce-code-exchange',status==200 and bool(tokens.get('refresh_token')))
  status,_,identity=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+tokens['access_token']});user_id=json.loads(identity)['user_id'];report['temporaryUser']=user_id;check('independent-real-matrix-whoami',status==200 and user_id.startswith('@'+user+':'))
  status,_,_=request('/oauth/token','POST',exchange,True);check('authorization-code-replay-rejected',status==400)
  server.authority.state=State(private/'oauth.sqlite')
  refresh={'grant_type':'refresh_token','client_id':client,'refresh_token':tokens['refresh_token']};status,_,body=request('/oauth/token','POST',refresh,True);renewed=json.loads(body);check('persistent-refresh-rotates-token',status==200 and renewed['refresh_token']!=tokens['refresh_token'])
  status,_,_=request('/oauth/token','POST',refresh,True);check('old-refresh-token-replay-rejected',status==400)
  status,_,revocation_body=request('/oauth/revoke','POST',{'client_id':client,'token':renewed['refresh_token']},True);report['revocationHttpStatus']=status;report['revocationBodySha256']=hashlib.sha256(revocation_body).hexdigest();check('oauth-revocation-request',status==200)
  status,_,_=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+renewed['access_token']});check('revocation-invalidates-real-backend-token',status==401)
  if a.enable_qr:
   status,_,body=request('/_matrix/client/versions');check('msc4108-advertised-only-with-implemented-service',status==200 and json.loads(body)['unstable_features']['org.matrix.msc4108'])
   status,_,body=request('/oauth/register','POST',{'redirect_uris':['ltb-oauth-peer://callback'],'token_endpoint_auth_method':'none','grant_types':['authorization_code','refresh_token',DEVICE_GRANT]});peer=json.loads(body)['client_id'];check('device-client-registration',status==201)
   device='LtbDeviceGrant'+secrets.token_hex(6);scope='urn:matrix:org.matrix.msc2967.client:api:* '+DEVICE_SCOPE+device
   status,_,body=request('/oauth/device_authorization','POST',{'client_id':peer,'scope':scope},True);grant=json.loads(body);check('device-authorization-creates-expiring-state',status==200 and grant['interval']==1)
   polling={'grant_type':DEVICE_GRANT,'client_id':peer,'device_code':grant['device_code']}
   status,_,body=request('/oauth/token','POST',polling,True);check('unapproved-device-stays-pending',status==400 and json.loads(body)['error']=='authorization_pending')
   wrong=dict(polling,client_id=client);status,_,body=request('/oauth/token','POST',wrong,True);check('device-grant-client-binding',status==400 and json.loads(body)['error']=='invalid_grant')
   approval={'user_code':grant['user_code'],'username':user,'password':'wrong','decision':'approve'};status,_,_=request('/oauth/device','POST',approval,True);check('device-approval-requires-real-owner-password',status==403)
   approval['password']=password;status,_,_=request('/oauth/device','POST',approval,True);check('explicit-device-authorization',status==200)
   status,_,body=request('/oauth/token','POST',polling,True);device_tokens=json.loads(body);check('authorized-device-token-exchange',status==200)
   status,_,body=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+device_tokens['access_token']});identity=json.loads(body);check('new-device-exists-on-real-matrix-backend',status==200 and identity['user_id']==user_id and identity['device_id']==device)
   status,_,_=request('/oauth/token','POST',polling,True);check('device-code-single-use',status==400)
   status,_,body=request('/oauth/device_authorization','POST',{'client_id':peer,'scope':'urn:matrix:org.matrix.msc2967.client:api:* '+DEVICE_SCOPE+'LtbDenied'+secrets.token_hex(4)},True);denied=json.loads(body)
   status,_,_=request('/oauth/device','POST',{'user_code':denied['user_code'],'username':user,'password':password,'decision':'deny'},True);check('authenticated-owner-denial',status==200)
   status,_,body=request('/oauth/token','POST',{'grant_type':DEVICE_GRANT,'client_id':peer,'device_code':denied['device_code']},True);check('denied-device-never-gets-token',status==400 and json.loads(body)['error']=='access_denied')
   status,_,body=request('/oauth/device_authorization','POST',{'client_id':peer,'scope':'urn:matrix:org.matrix.msc2967.client:api:* '+DEVICE_SCOPE+'LtbExpired'+secrets.token_hex(4)},True);expired=json.loads(body)
   authority.state.update('devices',expired['device_code'],lambda value:dict(value,expires=0))
   status,_,body=request('/oauth/token','POST',{'grant_type':DEVICE_GRANT,'client_id':peer,'device_code':expired['device_code']},True);check('expired-device-grant-rejected',status==400 and json.loads(body)['error']=='expired_token')
   status,headers,body=request('/_matrix/client/unstable/org.matrix.msc4108/rendezvous','POST',{})
   rendezvous=json.loads(body)['url'];check('opaque-rendezvous-session-created',status==200 and rendezvous.startswith(origin+'/rendezvous/'))
   raw=secrets.token_bytes(123);req=urllib.request.Request(rendezvous,data=raw,method='PUT',headers={'Content-Type':'text/plain','If-Match':headers['ETag']})
   with opener.open(req,timeout=30) as response:check('opaque-rendezvous-cas-write',response.status==200)
   with opener.open(rendezvous,timeout=30) as response:check('opaque-rendezvous-payload-preserved',response.read()==raw)
   report['deviceGrantAndRendezvousPass']=True
  status,_,body=request('/_matrix/client/versions');features=json.loads(body).get('unstable_features',{});check('native-sync-feature-matches-implemented-fixture',bool(features.get(NATIVE_SYNC_FEATURE,False))==a.enable_empty_native_sss)
  if a.enable_empty_native_sss:
   sync_session=backend.login(user,password,'LtbSyncHost'+secrets.token_hex(4));sync_auth='Bearer '+sync_session['access_token'];marker=secrets.token_hex(16);headers={'Authorization':sync_auth,'Content-Type':'application/json'}
   status,_,_=backend.request('PUT','/_matrix/client/v3/user/'+urllib.parse.quote(sync_session['user_id'],safe='')+'/account_data/m.ltb.native_sync_fixture',json.dumps({'marker':marker}).encode(),headers);check('actual-backend-account-data-written',status==200)
   status,_,_=backend.request('PUT','/_matrix/client/v3/sendToDevice/m.ltb.native_sync_fixture/'+secrets.token_hex(8),json.dumps({'messages':{sync_session['user_id']:{sync_session['device_id']:{'marker':marker}}}}).encode(),headers);check('actual-backend-to-device-message-written',status==200)
   def sync_request(value,position='',authorization=sync_auth):
    path=NATIVE_SYNC_PATH+('?'+urllib.parse.urlencode({'pos':position,'timeout':1000}) if position else '')
    req=urllib.request.Request(origin+path,data=json.dumps(value).encode(),method='POST',headers={'Authorization':authorization,'Content-Type':'application/json'})
    try:response=opener.open(req,timeout=30)
    except urllib.error.HTTPError as error:response=error
    with response:return response.status,json.loads(response.read())
   status,result=sync_request({'conn_id':'host-fixture','txn_id':'first','lists':{'all':{'ranges':[[0,19]]}},'extensions':{'to_device':{'enabled':True},'e2ee':{'enabled':True},'account_data':{'enabled':True}}})
   check('native-sync-empty-list-schema-and-transaction',status==200 and result['lists']=={'all':{'count':0}} and result['rooms']=={} and result['txn_id']=='first');position=result['pos']
   check('native-sync-real-account-data-forwarded',any(row.get('content',{}).get('marker')==marker for row in result['extensions']['account_data']['global']))
   check('native-sync-real-to-device-forwarded',any(row.get('content',{}).get('marker')==marker for row in result['extensions']['to_device']['events']))
   status,_,body=backend.request('GET','/_matrix/client/v3/sync?timeout=0',headers={'Authorization':sync_auth});actual=json.loads(body);check('native-sync-real-key-counts-forwarded',status==200 and result['extensions']['e2ee'].get('device_one_time_keys_count',{})==actual.get('device_one_time_keys_count',{}))
   status,result=sync_request({'conn_id':'host-fixture','txn_id':'second'},position);check('native-sync-cursor-sticky-config-and-real-ack',status==200 and result['txn_id']=='second' and result['pos']!=position and result['lists']=={'all':{'count':0}} and not any(row.get('content',{}).get('marker')==marker for row in result['extensions']['to_device']['events']))
   foreign=backend.login(user,password,'LtbForeignSync'+secrets.token_hex(4));status,result=sync_request({'conn_id':'host-fixture'},position,'Bearer '+foreign['access_token']);check('native-sync-position-bound-to-real-token-and-connection',status==400 and result.get('errcode')=='M_UNKNOWN_POS')
   status,result=sync_request({'conn_id':'host-fixture'},'not-issued');check('native-sync-unknown-position-rejected',status==400 and result.get('errcode')=='M_UNKNOWN_POS')
   status,result=sync_request({'conn_id':'no-auth'},authorization='');check('native-sync-missing-real-token-rejected',status==401)
   status,_,_=backend.request('POST','/_matrix/client/v3/createRoom',json.dumps({'name':'Owned nonempty-scope rejection fixture','preset':'private_chat'}).encode(),headers);check('real-room-created-for-negative-scope-test',status==200)
   status,result=sync_request({'conn_id':'nonempty-room','lists':{'all':{'ranges':[[0,19]]}}});check('native-sync-nonempty-backend-never-faked-as-empty',status==501 and result.get('errcode')=='M_UNRECOGNIZED')
   report['nativeSyncProtocolSubsetPass']=True;report['nativeSyncAdapterSha256']=hashlib.sha256((Path(__file__).parent/'fixtures/empty_native_sync.py').read_bytes()).hexdigest()
  report['passed']=True
 except Exception as error:report['errorType']=type(error).__name__
 finally:
  if server:server.shutdown();server.server_close()
  if thread:thread.join()
  if created:
   try:
    session=backend.login(user,password,'LtbOAuthCleanup'+secrets.token_hex(4));headers={'Content-Type':'application/json','Authorization':'Bearer '+session['access_token']};payload={'erase':False}
    status,_,body=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
    if status==401:
     payload['auth']={'type':'m.login.password','identifier':{'type':'m.id.user','user':user},'password':password,'session':json.loads(body).get('session','')};status,_,_=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
    report['temporaryAccountDeactivated']=status==200
    if status!=200:report['passed']=False;report['cleanupError']='Temporary account deactivation rejected'
   except Exception:report['passed']=False;report['cleanupError']='Temporary account cleanup failed'
  report['sourceSha256']=hashlib.sha256((Path(__file__).parent/'fixtures/oauth_gateway.py').read_bytes()).hexdigest();(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
