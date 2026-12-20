"""Real Dendrite room/state/incremental transport checks; no SDK crypto claim."""
from pathlib import Path
import argparse,hashlib,json,secrets,shutil,subprocess,sys,traceback,urllib.parse,urllib.request,urllib.error
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(Path(__file__).parent/'fixtures'))
from oauth_gateway import Backend
from native_room_sync import NativeRoomSync
from empty_native_sync import PATH
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--origin');p.add_argument('--runtime',type=Path);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'kind':'real-matrix-native-room-sync-transport','checks':[],'nativeSdkSessionPass':False,'sdkCryptographyClaim':False,'completeTaskPass':False,'agentResult':False}
for name in ['native_room_sync.py','native_profiles.py','empty_native_sync.py','oauth_gateway.py']:
 source=Path(__file__).parent/'fixtures'/name;target=out/'source-snapshot'/name;target.parent.mkdir(exist_ok=True);shutil.copy2(source,target)
 report[name+'Sha256']=hashlib.sha256(source.read_bytes()).hexdigest()
shutil.copy2(Path(__file__),out/'test-source.py')
private_root=ROOT/'work/elementx-native-room-host-private';private_root.mkdir(exist_ok=True);(private_root/'.gitignore').write_text('*\n')
private=private_root/('run-'+secrets.token_hex(12));private.mkdir()
backend=Backend('http://127.0.0.1:18769');username='ltbnative'+secrets.token_hex(6);password=secrets.token_urlsafe(32);created=False;session=None
def check(name,condition):
 report['activeCheck']=name;assert condition,name;report['checks'].append(name);report.pop('activeCheck',None)
def request(method,path,payload=None):
 headers={'Authorization':'Bearer '+session['access_token'],'Content-Type':'application/json'}
 status,_,body=backend.request(method,path,json.dumps(payload).encode() if payload is not None else None,headers)
 assert status==200,'Actual backend request failed';return json.loads(body)
try:
 if a.origin:
  assert a.runtime,'HTTP fixture requires its exact private startup receipt'
  runtime=a.runtime.resolve();assert runtime.is_relative_to((ROOT/'work').resolve()) and runtime.name.startswith('elementx-oauth-') and runtime.name.endswith('-private')
  startup=json.loads((runtime/'server.stdout.jsonl').read_text().splitlines()[0]);report['runtimeNativeAdapterSha256']=startup['nativeSyncAdapterSha256'];report['runtimeGatewaySha256']=startup['sourceSha256']
  check('loaded-runtime-source-matches-test',startup['origin']==a.origin and startup['nativeSyncAdapterSha256']==report['native_room_sync.pySha256'] and startup['nativeSyncBaseAdapterSha256']==report['empty_native_sync.pySha256'] and startup['sourceSha256']==report['oauth_gateway.pySha256'])
  check('loaded-profile-extension-source-matches-test',startup['nativeProfilesAdapterSha256']==report['native_profiles.pySha256'])
 credentials=private/'password';credentials.write_text(password,encoding='utf8')
 registration=subprocess.run([str(ROOT/'audits/native_dependency_migration_20261210/matrix-services-build-v1/create-account.exe'),'-config',str(ROOT/'_sources/integration-services/private/matrix-dendrite.yaml'),'-url',backend.url,'-username',username,'-passwordfile',str(credentials)],capture_output=True,timeout=60)
 check('real-account-registration',registration.returncode==0);created=True
 session=backend.login(username,password,'NativeRoomTransport'+secrets.token_hex(4));token='Bearer '+session['access_token']
 room=request('POST','/_matrix/client/v3/createRoom',{'visibility':'private','name':'Controlled genuine native room','preset':'private_chat'})['room_id'];encoded=urllib.parse.quote(room,safe='')
 first=request('PUT','/_matrix/client/v3/rooms/'+encoded+'/send/m.room.message/'+secrets.token_hex(6),{'msgtype':'m.text','body':secrets.token_hex(24)})['event_id']
 transport=NativeRoomSync(backend,private/'sync.sqlite')
 if a.origin:
  origin=urllib.parse.urlsplit(a.origin);assert origin.scheme=='http' and origin.hostname=='127.0.0.1' and origin.port and not origin.path and not origin.query and not origin.fragment
  class HttpTransport:
   def respond(self,path,body,authorization):
    request=urllib.request.Request(a.origin+path,data=json.dumps(body).encode(),headers={'Content-Type':'application/json','Authorization':authorization},method='POST')
    try:response=urllib.request.urlopen(request,timeout=45)
    except urllib.error.HTTPError as error:response=error
    with response:return response.status,json.loads(response.read())
  transport=HttpTransport();report['transport']='loopback_http';report['tlsTransportClaim']=False
  with urllib.request.urlopen(a.origin+'/_matrix/client/versions',timeout=45) as response:versions=json.loads(response.read())
  check('actual-http-native-capability',versions.get('unstable_features',{}).get('org.matrix.simplified_msc3575') is True)
 config={'conn_id':'room-host','lists':{'all':{'ranges':[[0,9]],'timeline_limit':20,'required_state':[['*','*']]}},'extensions':{'account_data':{'enabled':True},'to_device':{'enabled':False}}}
 status,initial=transport.respond(PATH,config,token)
 check('initial-native-room-response',status==200)
 check('real-list-count',initial['lists']['all']['count']==1)
 check('actual-room-name',initial['rooms'][room]['name']=='Controlled genuine native room')
 check('initial-marker',initial['rooms'][room]['initial'] is True)
 check('actual-first-timeline-event',first in [e.get('event_id') for e in initial['rooms'][room]['timeline']])
 check('actual-joined-state',any(e.get('type')=='m.room.member' and e.get('state_key')==session['user_id'] and e.get('content',{}).get('membership')=='join' for e in initial['rooms'][room]['required_state']))
 second=request('PUT','/_matrix/client/v3/rooms/'+encoded+'/send/m.room.message/'+secrets.token_hex(6),{'msgtype':'m.text','body':secrets.token_hex(24)})['event_id']
 status,increment=transport.respond(PATH+'?pos='+initial['pos'],{'conn_id':'room-host'},token)
 check('increment-response',status==200)
 ids=[e.get('event_id') for e in increment['rooms'][room]['timeline']]
 check('actual-new-event-forwarded',second in ids)
 check('old-event-not-replayed',first not in ids)
 check('increment-not-initial',increment['rooms'][room]['initial'] is False)
 status,steady=transport.respond(PATH+'?pos='+increment['pos'],{'conn_id':'room-host'},token)
 check('steady-no-fabricated-events',status==200 and steady['rooms'][room]['timeline']==[])
 from native_profiles import PROFILES
 display=secrets.token_hex(24)
 request('PUT','/_matrix/client/v3/profile/'+urllib.parse.quote(session['user_id'],safe='')+'/displayname',{'displayname':display})
 config={'conn_id':'profiles-host','extensions':{PROFILES:{'enabled':True}}}
 status,profiles=transport.respond(PATH,config,token)
 check('real-profile-initial-response',status==200)
 actual=request('GET','/_matrix/client/v3/profile/'+urllib.parse.quote(session['user_id'],safe=''))
 check('real-profile-snapshot-exact',profiles['extensions'][PROFILES]['users'][session['user_id']]['updated']==actual and actual['displayname']==display)
 changed=secrets.token_hex(24)
 request('PUT','/_matrix/client/v3/profile/'+urllib.parse.quote(session['user_id'],safe='')+'/displayname',{'displayname':changed})
 status,updated=transport.respond(PATH+'?pos='+profiles['pos'],{'conn_id':'profiles-host'},token)
 check('real-profile-incremental-update',status==200 and updated['extensions'][PROFILES]['users'][session['user_id']]['updated']['displayname']==changed)
 status,replayed=transport.respond(PATH+'?pos='+profiles['pos'],{'conn_id':'profiles-host'},token)
 check('unacknowledged-profile-update-replayed',status==200 and replayed['extensions'][PROFILES]['users'][session['user_id']]['updated']['displayname']==changed)
 status,unchanged=transport.respond(PATH+'?pos='+updated['pos'],{'conn_id':'profiles-host'},token)
 check('acknowledged-profile-no-invented-update',status==200 and unchanged['extensions'][PROFILES]['users']=={})
 status,filtered=transport.respond(PATH,{'conn_id':'profiles-filter','extensions':{PROFILES:{'enabled':True,'fields':['displayname']}}},token)
 check('real-profile-fields-filter',status==200 and filtered['extensions'][PROFILES]['users'][session['user_id']]['updated']=={'displayname':changed})
 status,_=transport.respond(PATH,{'conn_id':'profiles-invalid','extensions':{PROFILES:{'enabled':True,'fields':'displayname'}}},token)
 check('invalid-profile-fields-rejected',status==400)
 status,_=transport.respond(PATH,{'conn_id':'profiles-unknown','extensions':{PROFILES:{'enabled':True,'invented':True}}},token)
 check('unknown-profile-option-not-success',status==501)
 request('PUT','/_matrix/client/v3/rooms/'+encoded+'/state/m.room.encryption/',{'algorithm':'m.megolm.v1.aes-sha2'})
 status,encrypted=transport.respond(PATH,{'conn_id':'encrypted-host','lists':{'encrypted':{'ranges':[[0,9]],'timeline_limit':1,'required_state':[['m.room.encryption',''],['m.room.member','$ME']],'filters':{'is_encrypted':True}}}},token)
 check('actual-encrypted-filter',status==200 and encrypted['lists']['encrypted']['count']==1)
 check('actual-encryption-state',any(e.get('type')=='m.room.encryption' and e.get('content',{}).get('algorithm')=='m.megolm.v1.aes-sha2' for e in encrypted['rooms'][room]['required_state']))
 check('own-member-state-selection',any(e.get('type')=='m.room.member' and e.get('state_key')==session['user_id'] for e in encrypted['rooms'][room]['required_state']))
 status,invites=transport.respond(PATH,{'conn_id':'invites-host','lists':{'invites':{'ranges':[[0,9]],'filters':{'is_invite':True}}}},token)
 check('actual-invite-filter-empty',status==200 and invites['lists']['invites']['count']==0 and not invites['rooms'])
 status,_=transport.respond(PATH+'?pos='+initial['pos'],{'conn_id':'other-conn'},token)
 check('position-bound-to-connection',status==400)
 status,_=transport.respond(PATH,{'conn_id':'invalid-filter','lists':{'x':{'filters':{'invented_filter':True}}}},token)
 check('unknown-filter-is-not-success',status==501)
 request('POST','/_matrix/client/v3/rooms/'+encoded+'/leave',{})
 status,left=transport.respond(PATH+'?pos='+steady['pos'],{'conn_id':'room-host'},token)
 check('actual-leave-removes-from-count',status==200 and left['lists']['all']['count']==0)
 check('actual-leave-state-forwarded',room in left['rooms'] and any(e.get('type')=='m.room.member' and e.get('state_key')==session['user_id'] and e.get('content',{}).get('membership')=='leave' for e in left['rooms'][room]['required_state']))
 status,_=transport.respond(PATH,{'conn_id':'bad-bool','lists':{'x':{'filters':{'is_encrypted':'yes'}}}},token)
 check('invalid-filter-type-rejected',status==400)
 status,_=transport.respond(PATH,{'conn_id':'bad-state','lists':{'x':{'required_state':[[False,0]]}}},token)
 check('invalid-state-selector-rejected',status==400)
 status,_=transport.respond(PATH,{'conn_id':'empty-bad-filter','lists':{'x':{'filters':{'invented_filter':True}}}},token)
 check('unknown-filter-not-empty-success',status==501)
 request('POST','/_matrix/client/v3/logout',{})
 old_token=token;session=backend.login(username,password,'NativeRoomCleanup'+secrets.token_hex(4))
 status,revoked=transport.respond(PATH,{'conn_id':'revoked-token'},old_token)
 check('actual-backend-revocation-preserved',status==401 and revoked.get('errcode')=='M_UNKNOWN_TOKEN')
 report['passed']=True
except BaseException as error:
 report['errorType']=type(error).__name__;report['errorTraceSha256']=hashlib.sha256(traceback.format_exc().encode()).hexdigest();(private/'failure.txt').write_text(traceback.format_exc(),encoding='utf8')
finally:
 if created:
  try:
   if session is None:session=backend.login(username,password,'NativeRoomCleanup'+secrets.token_hex(4))
   headers={'Content-Type':'application/json','Authorization':'Bearer '+session['access_token']};payload={'erase':False}
   status,_,body=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
   if status==401:
    payload['auth']={'type':'m.login.password','identifier':{'type':'m.id.user','user':username},'password':password,'session':json.loads(body).get('session','')};status,_,_=backend.request('POST','/_matrix/client/v3/account/deactivate',json.dumps(payload).encode(),headers)
   report['temporaryAccountDeactivated']=status==200
   if status!=200:report['passed']=False
  except BaseException:report['temporaryAccountDeactivated']=False;report['passed']=False
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
 if report['passed']:
  assert private.resolve().is_relative_to(private_root.resolve());shutil.rmtree(private)
print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
