"""Controlled OAuth authorization server delegating identity/tokens to real Matrix.
No SDK session, device cryptography, check code, owner-unlock result or QR success
is constructed here. OAuth codes are PKCE-bound and single-use. Matrix endpoints
are forwarded to the real controlled homeserver; unsupported APIs stay errors.
"""
import argparse,base64,hashlib,hmac,html,json,re,secrets,sqlite3,ssl,time,urllib.parse,urllib.request,urllib.error,socket,sys,threading
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
from pathlib import Path
from rendezvous_service import Store as RendezvousStore,CREATE_PATH,PREFIX,MAX_BYTES
from empty_native_sync import EmptyNativeSync,PATH as NATIVE_SYNC_PATH,FEATURE as NATIVE_SYNC_FEATURE
from native_room_sync import NativeRoomSync
from revocation_audit import RevocationAudit

CONTRACT='matrix-oauth-real-backend-v2'
DEVICE_GRANT='urn:ietf:params:oauth:grant-type:device_code'
DEVICE_SCOPE='urn:matrix:org.matrix.msc2967.client:device:'
class ProtocolError(Exception):
 def __init__(self,error,status=400):self.error=error;self.status=status
class State:
 def __init__(self,path):
  self.path=str(path)
  with self.connect() as db:db.execute('CREATE TABLE IF NOT EXISTS oauth_state (bucket TEXT,key TEXT,value TEXT NOT NULL,PRIMARY KEY(bucket,key))')
 @contextmanager
 def connect(self):
  db=sqlite3.connect(self.path,timeout=20)
  try:
   with db:yield db
  finally:db.close()
 def put(self,bucket,key,value):
  with self.connect() as db:db.execute('INSERT OR REPLACE INTO oauth_state VALUES(?,?,?)',(bucket,key,json.dumps(value)))
 def raw(self,bucket,key):
  with self.connect() as db:row=db.execute('SELECT value FROM oauth_state WHERE bucket=? AND key=?',(bucket,key)).fetchone()
  if not row:raise ProtocolError('invalid_grant')
  value=json.loads(row[0])
  return value
 def get(self,bucket,key):
  value=self.raw(bucket,key)
  if value.get('expires',time.time()+1)<=time.time():raise ProtocolError('invalid_grant')
  return value
 def update(self,bucket,key,change):
  with self.connect() as db:
   db.execute('BEGIN IMMEDIATE');row=db.execute('SELECT value FROM oauth_state WHERE bucket=? AND key=?',(bucket,key)).fetchone()
   if not row:raise ProtocolError('invalid_grant')
   value=change(json.loads(row[0]));db.execute('UPDATE oauth_state SET value=? WHERE bucket=? AND key=?',(json.dumps(value),bucket,key));return value
 def consume(self,bucket,key,validate):
  with self.connect() as db:
   db.execute('BEGIN IMMEDIATE');row=db.execute('SELECT value FROM oauth_state WHERE bucket=? AND key=?',(bucket,key)).fetchone()
   if not row:raise ProtocolError('invalid_grant')
   value=json.loads(row[0]);validate(value)
   if value.get('expires',time.time()+1)<=time.time():raise ProtocolError('invalid_grant')
   db.execute('DELETE FROM oauth_state WHERE bucket=? AND key=?',(bucket,key));return value

class Backend:
 def __init__(self,url):self.url=url.rstrip('/')
 def request(self,method,path,body=None,headers=None):
  request=urllib.request.Request(self.url+path,data=body,headers=headers or {},method=method)
  try:response=urllib.request.urlopen(request,timeout=45)
  except urllib.error.HTTPError as error:response=error
  with response:return response.status,dict(response.headers),response.read()
 def login(self,user,password,device):
  body=json.dumps({'type':'m.login.password','identifier':{'type':'m.id.user','user':user},'password':password,'device_id':device,'initial_device_display_name':'Controlled OAuth client'}).encode()
  status,_,body=self.request('POST','/_matrix/client/v3/login',body,{'Content-Type':'application/json'})
  if status!=200:raise ProtocolError('access_denied',403)
  result=json.loads(body)
  if result.get('device_id')!=device:raise ProtocolError('server_error',502)
  return result

class Authority:
 def __init__(self,state,backend,origin,enable_qr=False,native_sync=None,revocation_origin=None,revocation_audit=None):self.state=state;self.backend=backend;self.origin=origin.rstrip('/');self.enable_qr=enable_qr;self.rendezvous=RendezvousStore(state.path,120);self.native_sync=native_sync;self.revocation_origin=revocation_origin;self.revocation_audit=revocation_audit or RevocationAudit()
 def metadata(self):
  metadata={'issuer':self.origin,'authorization_endpoint':self.origin+'/oauth/authorize','token_endpoint':self.origin+'/oauth/token','registration_endpoint':self.origin+'/oauth/register','revocation_endpoint':(self.revocation_origin or self.origin)+'/oauth/revoke','response_types_supported':['code'],'grant_types_supported':['authorization_code','refresh_token'],'token_endpoint_auth_methods_supported':['none'],'code_challenge_methods_supported':['S256'],'scopes_supported':['urn:matrix:org.matrix.msc2967.client:api:*',DEVICE_SCOPE+'*']}
  if self.enable_qr:metadata.update(device_authorization_endpoint=self.origin+'/oauth/device_authorization',grant_types_supported=['authorization_code','refresh_token',DEVICE_GRANT])
  return metadata
 def register(self,metadata):
  redirects=metadata.get('redirect_uris',[])
  if not redirects or len(redirects)>8 or any(not isinstance(u,str) or not urllib.parse.urlsplit(u).scheme or len(u)>2048 for u in redirects):raise ProtocolError('invalid_redirect_uri')
  if metadata.get('token_endpoint_auth_method','none')!='none':raise ProtocolError('invalid_client_metadata')
  client=secrets.token_urlsafe(24);grants=metadata.get('grant_types',['authorization_code','refresh_token']+([DEVICE_GRANT] if self.enable_qr else []))
  if any(grant not in ['authorization_code','refresh_token']+([DEVICE_GRANT] if self.enable_qr else []) for grant in grants):raise ProtocolError('invalid_client_metadata')
  self.state.put('clients',client,{'redirect_uris':redirects,'grant_types':grants})
  return {'client_id':client,'client_id_issued_at':int(time.time()),'redirect_uris':redirects,'token_endpoint_auth_method':'none','grant_types':grants,'response_types':['code']}
 def auth_request(self,query):
  client=query.get('client_id','');registered=self.state.get('clients',client)
  if query.get('redirect_uri') not in registered['redirect_uris']:raise ProtocolError('invalid_redirect_uri')
  if query.get('response_type')!='code' or query.get('code_challenge_method')!='S256' or not query.get('state') or not query.get('code_challenge'):raise ProtocolError('invalid_request')
  devices=[scope[len(DEVICE_SCOPE):] for scope in query.get('scope','').split() if scope.startswith(DEVICE_SCOPE)]
  if len(devices)!=1 or not devices[0] or devices[0]=='*':raise ProtocolError('invalid_scope')
  request=secrets.token_urlsafe(32);query=dict(query,device=devices[0],expires=time.time()+300);self.state.put('requests',request,query);return request
 def authorize(self,request,user,password):
  context=self.state.get('requests',request)
  session=self.backend.login(user,password,context['device'])
  self.state.consume('requests',request,lambda value:None)
  code=secrets.token_urlsafe(32);context.update(access_token=session['access_token'],user_id=session['user_id'],expires=time.time()+90);self.state.put('codes',code,context)
  cookie=secrets.token_urlsafe(32);self.state.put('browsers',cookie,{'user_id':session['user_id'],'expires':time.time()+600})
  separator='&' if '?' in context['redirect_uri'] else '?'
  return context['redirect_uri']+separator+urllib.parse.urlencode({'code':code,'state':context['state'],'iss':self.origin}),cookie
 def token(self,form):
  grant=form.get('grant_type');client=form.get('client_id','');self.state.get('clients',client)
  if grant==DEVICE_GRANT:
   if not self.enable_qr:raise ProtocolError('unsupported_grant_type')
   raw=self.state.raw('devices',form.get('device_code',''))
   if raw['client_id']!=client:raise ProtocolError('invalid_grant')
   if raw['expires']<=time.time():raise ProtocolError('expired_token')
   if raw.get('denied'):raise ProtocolError('access_denied')
   if not raw.get('approved'):raise ProtocolError('authorization_pending')
   def validate(value):
    if value['client_id']!=client or not value.get('approved'):raise ProtocolError('invalid_grant')
   data=self.state.consume('devices',form.get('device_code',''),validate)
  elif grant=='authorization_code':
   def validate(value):
    verifier=form.get('code_verifier','')
    challenge=base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b'=').decode()
    if not 43<=len(verifier)<=128 or client!=value['client_id'] or form.get('redirect_uri')!=value['redirect_uri'] or not hmac.compare_digest(challenge,value['code_challenge']):raise ProtocolError('invalid_grant')
   data=self.state.consume('codes',form.get('code',''),validate)
  elif grant=='refresh_token':
   def validate(value):
    if value['client_id']!=client:raise ProtocolError('invalid_grant')
   data=self.state.consume('refresh',form.get('refresh_token',''),validate)
  else:raise ProtocolError('unsupported_grant_type')
  status,_,identity=self.backend.request('GET','/_matrix/client/v3/account/whoami',headers={'Authorization':'Bearer '+data['access_token']})
  if status!=200 or json.loads(identity).get('user_id')!=data['user_id']:raise ProtocolError('invalid_grant')
  refresh=secrets.token_urlsafe(32);data.update(expires=time.time()+86400);self.state.put('refresh',refresh,data)
  self.state.put('access',hashlib.sha256(data['access_token'].encode()).hexdigest(),data)
  return {'access_token':data['access_token'],'token_type':'Bearer','expires_in':3600,'refresh_token':refresh,'scope':data.get('scope','')}

 def revoke(self,form):
  token=form.get('token','');client=form.get('client_id','');audit=self.revocation_audit;operation=audit.begin(client,token);phase='client_lookup'
  if not client:audit.emit(operation,'complete',status=200,outcome='missing_client_ignored');return
  try:
   self.state.get('clients',client);audit.emit(operation,'client_resolved',client=client)
   phase='token_lookup';bucket='refresh';key=token
   try:data=self.state.get(bucket,key)
   except ProtocolError:
    bucket='access';key=hashlib.sha256(token.encode()).hexdigest();data=self.state.get(bucket,key)
   audit.emit(operation,'token_resolved',bucket=bucket)
   if client!=data['client_id']:raise ProtocolError('invalid_client')
   phase='backend_logout';audit.emit(operation,'backend_begin',backend_token=data['access_token'])
   status,_,_=self.backend.request('POST','/_matrix/client/v3/logout',b'{}',{'Content-Type':'application/json','Authorization':'Bearer '+data['access_token']})
   audit.emit(operation,'backend_response',status=status)
   if status not in [200,401]:raise ProtocolError('server_error',502)
   phase='state_consume';self.state.consume(bucket,key,lambda value:None);audit.emit(operation,'state_consumed',bucket=bucket)
  except ProtocolError as error:
   audit.emit(operation,'protocol_error',phase=phase,status=error.status,outcome=error.error)
   if error.status==502:raise
   audit.emit(operation,'complete',status=200,outcome='unknown_or_unowned_token_ignored');return
  except (OSError,ValueError,KeyError) as error:
   audit.emit(operation,'unexpected_error',phase=phase,status=502,exception=error);raise
  audit.emit(operation,'complete',status=200,outcome='actual_backend_revocation_confirmed')

 def request_device(self,form):
  client=form.get('client_id','');registered=self.state.get('clients',client)
  if not self.enable_qr or DEVICE_GRANT not in registered.get('grant_types',[]):raise ProtocolError('unauthorized_client')
  scope=form.get('scope','');devices=[value[len(DEVICE_SCOPE):] for value in scope.split() if value.startswith(DEVICE_SCOPE)]
  if len(devices)!=1 or not devices[0] or devices[0]=='*':raise ProtocolError('invalid_scope')
  device_code=secrets.token_urlsafe(32);raw=''.join(secrets.choice('ABCDEFGHJKLMNPQRSTUVWXYZ23456789') for _ in range(8));user_code=raw[:4]+'-'+raw[4:]
  data={'client_id':client,'scope':scope,'device':devices[0],'expires':time.time()+600,'approved':False,'denied':False}
  self.state.put('devices',device_code,data);self.state.put('user_codes',user_code,{'device_code':device_code,'expires':data['expires']})
  verification=self.origin+'/oauth/device'
  return {'device_code':device_code,'user_code':user_code,'verification_uri':verification,'verification_uri_complete':verification+'?'+urllib.parse.urlencode({'user_code':user_code}),'expires_in':600,'interval':1}
 def approve_device(self,form):
  code=self.state.get('user_codes',form.get('user_code',''));decision=form.get('decision','')
  if decision not in ['approve','deny']:raise ProtocolError('invalid_request')
  def update(value):
   if value['expires']<=time.time() or value['approved'] or value['denied']:raise ProtocolError('invalid_grant')
   device=value['device'] if decision=='approve' else 'LtbOAuthDenied'+secrets.token_hex(8)
   session=self.backend.login(form.get('username',''),form.get('password',''),device)
   if decision=='deny':
    self.backend.request('POST','/_matrix/client/v3/logout',b'{}',{'Content-Type':'application/json','Authorization':'Bearer '+session['access_token']});value['denied']=True
   else:value.update(approved=True,access_token=session['access_token'],user_id=session['user_id'])
   return value
  self.state.update('devices',code['device_code'],update)

class Handler(BaseHTTPRequestHandler):
 protocol_version='HTTP/1.1'
 def log_message(self,*args):pass
 def send(self,status,body=b'',headers=None):
  self.send_response(status)
  for key,value in (headers or {}).items():
   if key.lower() not in ['content-length','connection','transfer-encoding']:self.send_header(key,value)
  self.send_header('Content-Length',str(len(body)));self.end_headers()
  if body:self.wfile.write(body)
 def json(self,value,status=200,headers=None):self.send(status,json.dumps(value).encode(),dict({'Content-Type':'application/json','Cache-Control':'no-store'},**(headers or {})))
 def body(self):
  try:size=int(self.headers.get('Content-Length','0'))
  except ValueError:raise ProtocolError('invalid_request')
  if size<0 or size>4*1024*1024:raise ProtocolError('invalid_request',413)
  return self.rfile.read(size)
 def form(self,body):return {k:v[-1] for k,v in urllib.parse.parse_qs(body.decode()).items()}
 def dispatch(self):
  try:self.route()
  except ProtocolError as error:self.json({'error':error.error},error.status)
  except (OSError,ValueError,KeyError):self.json({'error':'server_error'},502)
 def route(self):
  path=urllib.parse.urlsplit(self.path).path;authority=self.server.authority
  if self.command=='GET' and path in ['/.well-known/oauth-authorization-server','/.well-known/openid-configuration','/_matrix/client/v1/auth_metadata','/_matrix/client/unstable/org.matrix.msc2965/auth_metadata']:self.json(authority.metadata());return
  if self.command=='GET' and path=='/_matrix/client/unstable/org.matrix.msc2965/auth_issuer':self.json({'issuer':authority.origin});return
  if self.command=='POST' and path=='/oauth/register':self.json(authority.register(json.loads(self.body())),201);return
  if self.command=='GET' and path=='/oauth/authorize':
   request=authority.auth_request(self.form(urllib.parse.urlsplit(self.path).query.encode()))
   page='<html><body><h1>Sign in to Matrix</h1><form method="post"><input type="hidden" name="request" value="'+html.escape(request,quote=True)+'"><label>Username<input name="username" autocomplete="username"></label><label>Password<input name="password" type="password" autocomplete="current-password"></label><button type="submit">Sign in</button></form></body></html>'
   self.send(200,page.encode(),{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store','Content-Security-Policy':"default-src 'none'; form-action 'self'"});return
  if self.command=='POST' and path=='/oauth/authorize':
   form=self.form(self.body());location,cookie=authority.authorize(form.get('request',''),form.get('username',''),form.get('password',''))
   self.send(302,headers={'Location':location,'Set-Cookie':'matrix_oauth='+cookie+'; Secure; HttpOnly; SameSite=Lax; Path=/','Cache-Control':'no-store'});return
  if authority.enable_qr and self.command=='POST' and path=='/oauth/device_authorization':self.json(authority.request_device(self.form(self.body())));return
  if authority.enable_qr and self.command=='GET' and path=='/oauth/device':
   query=self.form(urllib.parse.urlsplit(self.path).query.encode());code=query.get('user_code','')
   page='<html><body><h1>Authorize a new Matrix device</h1><form method="post"><label>Device code<input name="user_code" value="'+html.escape(code,quote=True)+'"></label><label>Username<input name="username"></label><label>Password<input name="password" type="password"></label><button name="decision" value="approve">Authorize</button><button name="decision" value="deny">Deny</button></form></body></html>'
   self.send(200,page.encode(),{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store'});return
  if authority.enable_qr and self.command=='POST' and path=='/oauth/device':
   authority.approve_device(self.form(self.body()));self.send(200,b'Device authorization decision recorded',{'Content-Type':'text/plain','Cache-Control':'no-store'});return
  if self.command=='POST' and path=='/oauth/token':self.json(authority.token(self.form(self.body())));return
  if self.command=='POST' and path=='/oauth/revoke':
   authority.revoke(self.form(self.body()));self.json({});return
  if authority.enable_qr and path==CREATE_PATH and self.command=='POST':
   payload=self.body()
   status,headers,_=authority.rendezvous.create(payload)
   if status==200:
    token=headers.pop('X-Session-Token');headers['Content-Type']='application/json';self.send(200,json.dumps({'url':authority.origin+PREFIX+token}).encode(),headers)
   else:self.send(status)
   return
  if authority.enable_qr and path.startswith(PREFIX):
   token=path[len(PREFIX):]
   if not re.fullmatch(r'[A-Za-z0-9_-]{43}',token):self.send(404);return
   if self.command=='GET':result=authority.rendezvous.read(token,self.headers.get('If-None-Match'))
   elif self.command=='PUT':result=authority.rendezvous.write(token,self.headers.get('If-Match'),self.body(),self.headers.get('Content-Type'))
   elif self.command=='DELETE':result=authority.rendezvous.delete(token)
   else:self.send(405);return
   status,headers,payload=result;headers.pop('X-Session-Token',None);self.send(status,payload,headers);return
  if authority.native_sync is not None and self.command=='POST' and path==NATIVE_SYNC_PATH:
   status,payload=authority.native_sync.respond(self.path,json.loads(self.body()),self.headers.get('Authorization',''));self.json(payload,status);return
  if (authority.enable_qr or authority.native_sync is not None) and self.command=='GET' and path=='/_matrix/client/versions':
   status,headers,payload=authority.backend.request('GET',self.path)
   if status==200:
    versions=json.loads(payload)
    if authority.enable_qr:versions.setdefault('unstable_features',{})['org.matrix.msc4108']=True
    if authority.native_sync is not None:
     versions.setdefault('unstable_features',{})[NATIVE_SYNC_FEATURE]=True
     if 'org.matrix.msc4262.profiles' in authority.native_sync.supported_extensions():versions['unstable_features']['org.matrix.msc4262']=True
    self.json(versions)
   else:self.send(status,payload,headers)
   return
  if path.startswith('/_matrix/'):
   body=self.body() if self.command in ['POST','PUT'] else None
   headers={k:v for k,v in self.headers.items() if k.lower() in ['authorization','content-type','if-match','if-none-match']}
   status,returned,payload=authority.backend.request(self.command,self.path,body,headers);self.send(status,payload,{k:v for k,v in returned.items() if k.lower() in ['content-type','etag','cache-control']});return
  self.json({'error':'not_found'},404)
 def do_GET(self):self.dispatch()
 def do_POST(self):self.dispatch()
 def do_PUT(self):self.dispatch()
 def do_DELETE(self):self.dispatch()

class Server(ThreadingHTTPServer):
 daemon_threads=True
 def __init__(self,address,authority):super().__init__(address,Handler);self.authority=authority
 def server_bind(self):
  if sys.platform=='win32':
   self.allow_reuse_address=False
   self.socket.setsockopt(socket.SOL_SOCKET,socket.SO_EXCLUSIVEADDRUSE,1)
  super().server_bind()

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--database',type=Path,required=True);p.add_argument('--origin',required=True);p.add_argument('--backend',default='http://127.0.0.1:18769');p.add_argument('--listen',default='127.0.0.1');p.add_argument('--port',type=int,default=18786);p.add_argument('--cert',type=Path);p.add_argument('--key',type=Path);p.add_argument('--enable-qr',action='store_true');p.add_argument('--enable-empty-native-sss',action='store_true',help='Controlled MSC4186 subset for genuinely empty accounts; nonempty room data stays unsupported');p.add_argument('--enable-native-rooms',action='store_true',help='Controlled real Dendrite room/state/event MSC4186 transport');p.add_argument('--loopback-http',action='store_true',help='Explicit local HTTP transport matching the original SDK homeserver-scheme policy; no TLS claim');p.add_argument('--revocation-port',type=int);p.add_argument('--revocation-cert',type=Path);p.add_argument('--revocation-key',type=Path);p.add_argument('--revocation-audit',type=Path);a=p.parse_args()
 try:
  origin=urllib.parse.urlsplit(a.origin);backend=urllib.parse.urlsplit(a.backend)
  valid_origin=origin.scheme==('http' if a.loopback_http else 'https') and origin.hostname=='127.0.0.1' and origin.port==a.port and not origin.path and not origin.query and not origin.fragment and origin.username is None and origin.password is None
  valid_backend=backend.scheme=='http' and backend.hostname=='127.0.0.1' and backend.port is not None and not backend.path and not backend.query and not backend.fragment and backend.username is None and backend.password is None
 except ValueError:valid_origin=False;valid_backend=False
 if not valid_origin or not valid_backend or a.listen!='127.0.0.1':p.error('Use an exact loopback origin/listener and the existing loopback Matrix backend')
 if a.loopback_http and (a.cert or a.key):p.error('Loopback HTTP has no TLS certificate or HTTPS claim')
 if not a.loopback_http and (not a.cert or not a.key):p.error('Verified HTTPS requires both certificate and key')
 if a.revocation_port is not None and (not a.loopback_http or not 1<=a.revocation_port<=65535 or a.revocation_port==a.port or not a.revocation_cert or not a.revocation_key):p.error('A separate loopback HTTPS revocation port requires its certificate and key')
 if a.revocation_port is None and (a.revocation_cert or a.revocation_key):p.error('Revocation TLS certificate/key require an explicit port')
 a.database.parent.mkdir(parents=True,exist_ok=True)
 if a.enable_empty_native_sss and a.enable_native_rooms:p.error('Select one explicit native sync scope')
 backend=Backend(a.backend);native_sync=NativeRoomSync(backend,a.database) if a.enable_native_rooms else (EmptyNativeSync(backend,a.database) if a.enable_empty_native_sss else None)
 revocation_origin='https://127.0.0.1:'+str(a.revocation_port) if a.revocation_port is not None else None
 if a.revocation_audit is not None:
  if not a.database.parent.name.endswith('-private') or not a.revocation_audit.resolve().is_relative_to(a.database.parent.resolve()):p.error('Revocation observations require the existing private runtime directory')
 audit=RevocationAudit(a.revocation_audit);authority=Authority(State(a.database),backend,a.origin,a.enable_qr,native_sync,revocation_origin,audit);server=Server((a.listen,a.port),authority);revocation_server=None
 if a.revocation_port is not None:
  revocation_server=Server((a.listen,a.revocation_port),authority);revocation_context=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);revocation_context.load_cert_chain(a.revocation_cert,a.revocation_key);revocation_server.socket=revocation_context.wrap_socket(revocation_server.socket,server_side=True);threading.Thread(target=revocation_server.serve_forever,daemon=True).start()
 if not a.loopback_http:
  context=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);context.load_cert_chain(a.cert,a.key);server.socket=context.wrap_socket(server.socket,server_side=True)
 record={'contract':CONTRACT,'origin':a.origin,'sourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'qrEnabled':a.enable_qr,'transport':'loopback_http' if a.loopback_http else 'https','tlsTransportClaim':not a.loopback_http,'revocationOrigin':revocation_origin,'revocationTlsTransportClaim':revocation_server is not None,'nativeSyncScope':'controlled_real_matrix_rooms' if a.enable_native_rooms else ('empty_real_matrix_accounts' if native_sync is not None else None),'nativeSdkSessionClaim':False,'nativeSyncAdapterSha256':hashlib.sha256(Path(__file__).with_name('native_room_sync.py' if a.enable_native_rooms else 'empty_native_sync.py').read_bytes()).hexdigest() if native_sync is not None else None,'nativeSyncBaseAdapterSha256':hashlib.sha256(Path(__file__).with_name('empty_native_sync.py').read_bytes()).hexdigest() if native_sync is not None else None,'scope':'OAuth/PKCE/device authorization and opaque rendezvous with real Matrix-issued tokens; SDK crypto and native sync are never fabricated'}
 record['nativeProfilesAdapterSha256']=hashlib.sha256(Path(__file__).with_name('native_profiles.py').read_bytes()).hexdigest() if a.enable_native_rooms else None
 record['revocationAuditEnabled']=a.revocation_audit is not None;record['revocationAuditAdapterSha256']=hashlib.sha256(Path(__file__).with_name('revocation_audit.py').read_bytes()).hexdigest()
 print(json.dumps(record),flush=True);server.serve_forever()
