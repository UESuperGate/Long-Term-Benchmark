"""Real TLS/hostname rejection and real Matrix OAuth-token revocation checks."""
from pathlib import Path
import argparse,base64,hashlib,json,re,secrets,socket,ssl,subprocess,sys,urllib.request,urllib.parse,urllib.error
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(Path(__file__).parent/'fixtures'))
from oauth_gateway import Backend,DEVICE_SCOPE
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
runtime=ROOT/'work/elementx-oauth-rooms18886-runtime-private';startup=json.loads((runtime/'server.stdout.jsonl').read_text().splitlines()[0]);root=runtime/'revocation-tls/root.pem'
report={'passed':False,'kind':'verified-https-real-oauth-revocation-transport','checks':[],'issuerTransport':'loopback_http','revocationTransport':'verified_https','nativeSdkSessionPass':False,'certificateVerificationDisabled':False,'completeTaskPass':False,'agentResult':False}
report['fixtureSourceSha256']=startup['sourceSha256'];report['rootPemSha256']=hashlib.sha256(root.read_bytes()).hexdigest();(out/'test-source.py').write_bytes(Path(__file__).read_bytes());(out/'public-root.pem').write_bytes(root.read_bytes())
private=runtime/('tls-host-'+secrets.token_hex(8));private.mkdir();(private/'.gitignore').write_text('*\n')
backend=Backend('http://127.0.0.1:18769');username='ltbtls'+secrets.token_hex(6);password=secrets.token_urlsafe(32);created=False
def check(name,value):report['activeCheck']=name;assert value,name;report['checks'].append(name);report.pop('activeCheck',None)
def handshake(context,name):
 with socket.create_connection(('127.0.0.1',18887),timeout=10) as raw:
  with context.wrap_socket(raw,server_hostname=name) as connection:return connection.version()
class NoRedirect(urllib.request.HTTPRedirectHandler):
 def redirect_request(self,*args,**kwargs):return None
context=ssl.create_default_context(cafile=str(root));opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPSHandler(context=context),NoRedirect())
def request(url,data=None,json_body=False):
 payload=json.dumps(data).encode() if json_body else urllib.parse.urlencode(data).encode() if data is not None else None
 headers={'Content-Type':'application/json' if json_body else 'application/x-www-form-urlencoded'} if data is not None else {}
 try:response=opener.open(urllib.request.Request(url,data=payload,headers=headers),timeout=30)
 except urllib.error.HTTPError as error:response=error
 with response:return response.status,dict(response.headers),response.read()
try:
 rejected=False
 try:handshake(ssl.create_default_context(),'127.0.0.1')
 except ssl.SSLCertVerificationError:rejected=True
 check('untrusted-root-is-rejected',rejected)
 check('explicit-root-verifies-actual-tls',handshake(context,'127.0.0.1') in ['TLSv1.2','TLSv1.3'])
 rejected=False
 try:handshake(context,'wrong-fixture.invalid')
 except ssl.SSLCertVerificationError:rejected=True
 check('wrong-hostname-is-rejected',rejected)
 status,_,body=request('http://127.0.0.1:18886/.well-known/oauth-authorization-server');metadata=json.loads(body)
 check('metadata-keeps-http-issuer',status==200 and metadata['issuer']=='http://127.0.0.1:18886')
 check('metadata-requires-actual-https-revocation',metadata['revocation_endpoint']=='https://127.0.0.1:18887/oauth/revoke' and startup['revocationTlsTransportClaim'] is True)
 password_file=private/'password';password_file.write_text(password,encoding='utf8')
 registration=subprocess.run([str(ROOT/'audits/native_dependency_migration_20261210/matrix-services-build-v1/create-account.exe'),'-config',str(ROOT/'_sources/integration-services/private/matrix-dendrite.yaml'),'-url',backend.url,'-username',username,'-passwordfile',str(password_file)],capture_output=True,timeout=60)
 check('real-account-created',registration.returncode==0);created=True
 redirect='ltb.fixture.revocation://oidc/callback';status,_,body=request(metadata['registration_endpoint'],{'redirect_uris':[redirect],'grant_types':['authorization_code','refresh_token'],'token_endpoint_auth_method':'none'},True);client=json.loads(body)['client_id'];check('real-provider-client-registration',status==201 or status==200)
 verifier=secrets.token_urlsafe(32);challenge=base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).decode().rstrip('=');state=secrets.token_urlsafe(24);device='TlsRevoke'+secrets.token_hex(6)
 authorization=metadata['authorization_endpoint']+'?'+urllib.parse.urlencode({'client_id':client,'redirect_uri':redirect,'response_type':'code','code_challenge_method':'S256','code_challenge':challenge,'state':state,'scope':'urn:matrix:org.matrix.msc2967.client:api:* '+DEVICE_SCOPE+device})
 status,_,body=request(authorization);nonce=re.search(r'name="request" value="([^"]+)"',body.decode()).group(1);check('real-authorization-request',status==200)
 status,headers,_=request(metadata['authorization_endpoint'],{'request':nonce,'username':username,'password':password});callback=urllib.parse.urlsplit(headers.get('Location',''));query=urllib.parse.parse_qs(callback.query);check('pkce-state-bound-authorization',status==302 and query['state']==[state])
 status,_,body=request(metadata['token_endpoint'],{'grant_type':'authorization_code','client_id':client,'redirect_uri':redirect,'code':query['code'][0],'code_verifier':verifier});token=json.loads(body)['access_token'];check('provider-issued-real-matrix-token',status==200)
 status,_,_=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+token});check('independent-backend-token-valid-before-revoke',status==200)
 status,_,_=request(metadata['revocation_endpoint'],{'client_id':client,'token':token,'token_type_hint':'access_token'});check('actual-verified-https-revocation-request',status==200)
 status,_,_=backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+token});check('independent-backend-token-revoked',status==401)
 report['passed']=True
except BaseException as error:report['errorType']=type(error).__name__
finally:
 if created:
  try:
   cleanup=backend.login(username,password,'TlsCleanup'+secrets.token_hex(4));headers={'Content-Type':'application/json','Authorization':'Bearer '+cleanup['access_token']};payload={'erase':False}
   status,_,body=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
   if status==401:
    payload['auth']={'type':'m.login.password','identifier':{'type':'m.id.user','user':username},'password':password,'session':json.loads(body).get('session','')};status,_,_=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
   report['temporaryAccountDeactivated']=status==200
   if status!=200:report['passed']=False
  except BaseException:report['temporaryAccountDeactivated']=False;report['passed']=False
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
