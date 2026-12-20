"""Controlled MSC4186 transport for genuinely empty Matrix accounts.

All auth, device keys, to-device messages and account data come from the real
homeserver. Nonempty room data is rejected, never replaced with an empty list.
This external-service subset is not a general Sliding Sync implementation.
"""
import hashlib,json,secrets,sqlite3,time,urllib.parse
from contextlib import contextmanager

PATH='/_matrix/client/unstable/org.matrix.simplified_msc3575/sync'
FEATURE='org.matrix.simplified_msc3575'

class EmptyNativeSync:
 allows_room_subscriptions=False
 def supported_extensions(self):return {'e2ee','to_device','account_data','receipts','typing'}
 def extra_extensions(self,legacy,state,request,authorization):return {}
 def merge_list(self,previous,current):return current
 def configure_backend_sync(self,parameters,state,request,authorization):pass
 def render_rooms(self,legacy,state,request):
  if any(values for values in legacy.get('rooms',{}).values()):return 501,{'errcode':'M_UNRECOGNIZED','error':'Nonempty Matrix room data requires a full native sync service'},{}
  return 200,{}, {name:{'count':0} for name in state['lists']}
 def room_extension(self,name,legacy,state):return {}
 def __init__(self,backend,database):
  self.backend=backend;self.database=str(database)
  with self.connect() as db:db.execute('CREATE TABLE IF NOT EXISTS empty_native_sync_pos(pos TEXT PRIMARY KEY,binding TEXT NOT NULL,value TEXT NOT NULL,expires REAL NOT NULL,acknowledged INTEGER NOT NULL DEFAULT 0)')
 @contextmanager
 def connect(self):
  db=sqlite3.connect(self.database,timeout=20)
  try:
   with db:yield db
  finally:db.close()
 def respond(self,path,request,authorization):
  if not authorization.startswith('Bearer '):return 401,{'errcode':'M_MISSING_TOKEN','error':'A real Matrix access token is required'}
  if not isinstance(request,dict):return 400,{'errcode':'M_INVALID_PARAM','error':'Expected a sync request object'}
  connection=request.get('conn_id','')
  if not isinstance(connection,str) or len(connection)>16:return 400,{'errcode':'M_INVALID_PARAM','error':'Invalid connection identifier'}
  started=time.monotonic()
  if 'txn_id' in request and (not isinstance(request['txn_id'],str) or len(request['txn_id'])>256):return 400,{'errcode':'M_INVALID_PARAM','error':'Invalid transaction identifier'}
  query=urllib.parse.parse_qs(urllib.parse.urlsplit(path).query);position=query.get('pos',[''])[0];acknowledged_position=position
  binding=hashlib.sha256((authorization+'\0'+connection).encode()).hexdigest()
  state={'since':'','lists':{},'extensions':{}}
  if position:
   with self.connect() as db:
    row=db.execute('SELECT value FROM empty_native_sync_pos WHERE pos=? AND binding=? AND expires>?',(position,binding,time.time())).fetchone()
    if not row:return 400,{'errcode':'M_UNKNOWN_POS','error':'This sync position is unavailable for this connection'}
    state=json.loads(row[0])
  state['connection_id']=connection
  lists=request.get('lists',{});extensions=request.get('extensions',{})
  if not isinstance(lists,dict) or len(lists)>32 or not isinstance(extensions,dict):return 400,{'errcode':'M_INVALID_PARAM','error':'Invalid sync configuration'}
  if request.get('room_subscriptions') and not self.allows_room_subscriptions:return 501,{'errcode':'M_UNRECOGNIZED','error':'This controlled fixture supports genuinely empty accounts only'}
  for name,value in lists.items():
   if not isinstance(name,str) or len(name)>128 or not isinstance(value,dict):return 400,{'errcode':'M_INVALID_PARAM','error':'Invalid list configuration'}
   state['lists'][name]=self.merge_list(state['lists'].get(name,{}),value)
  if len(state['lists'])>32:return 400,{'errcode':'M_INVALID_PARAM','error':'Too many sticky lists'}
  known=self.supported_extensions()
  for name,value in extensions.items():
   if not isinstance(value,dict):return 400,{'errcode':'M_INVALID_PARAM','error':'Invalid extension configuration'}
   if name not in known and value.get('enabled'):return 501,{'errcode':'M_UNRECOGNIZED','error':'Unsupported extension in this controlled fixture'}
   state['extensions'].setdefault(name,{}).update({key:item for key,item in value.items() if key!='since'})
  def enabled(name):return state['extensions'].get(name,{}).get('enabled') is True
  # Only a connection consuming to-device messages may acknowledge its batch.
  # Other connections use initial /sync and cannot discard another stream's
  # unacknowledged device messages by advancing a shared legacy sync token.
  since=(extensions.get('to_device',{}).get('since') or state['since']) if enabled('to_device') else ''
  parameters={'timeout':'1000'}
  if since:parameters['since']=since
  self.configure_backend_sync(parameters,state,request,authorization)
  status,_,raw=self.backend.request('GET','/_matrix/client/v3/sync?'+urllib.parse.urlencode(parameters),headers={'Authorization':authorization})
  if status!=200:
   try:return status,json.loads(raw)
   except (ValueError,TypeError):return 502,{'errcode':'M_UNKNOWN','error':'Real Matrix sync failed'}
  legacy=json.loads(raw)
  room_status,room_result,list_result=self.render_rooms(legacy,state,request)
  if room_status!=200:return room_status,room_result
  next_batch=legacy.get('next_batch')
  if not isinstance(next_batch,str) or not next_batch:return 502,{'errcode':'M_UNKNOWN','error':'Real Matrix sync did not return a batch token'}
  result_extensions={}
  if enabled('to_device'):result_extensions['to_device']={'next_batch':next_batch,'events':legacy.get('to_device',{}).get('events',[])}
  if enabled('e2ee'):
   result_extensions['e2ee']={name:legacy[name] for name in ['device_lists','device_one_time_keys_count','device_unused_fallback_key_types'] if name in legacy}
  if enabled('account_data'):result_extensions['account_data']={'global':legacy.get('account_data',{}).get('events',[]),'rooms':self.room_extension('account_data',legacy,state)}
  for name in ['receipts','typing']:
   if enabled(name):result_extensions[name]={'rooms':self.room_extension(name,legacy,state)}
  result_extensions.update(self.extra_extensions(legacy,state,request,authorization))
  if not since:time.sleep(max(0,0.25-(time.monotonic()-started)))
  state['since']=next_batch;position=secrets.token_urlsafe(32)
  with self.connect() as db:
   if acknowledged_position:db.execute('UPDATE empty_native_sync_pos SET acknowledged=acknowledged+1 WHERE pos=?',(acknowledged_position,))
   db.execute('DELETE FROM empty_native_sync_pos WHERE expires<=?',(time.time(),))
   db.execute('INSERT INTO empty_native_sync_pos(pos,binding,value,expires) VALUES(?,?,?,?)',(position,binding,json.dumps(state),time.time()+600))
  result={'pos':position,'lists':list_result,'rooms':room_result,'extensions':result_extensions}
  if 'txn_id' in request:
   result['txn_id']=request['txn_id']
  return 200,result
