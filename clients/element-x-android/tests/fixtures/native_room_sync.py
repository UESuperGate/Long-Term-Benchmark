"""Controlled MSC4186 transport backed by actual Dendrite room/event data.

The frozen SDK's ruma 0.23.1 v5 schema is authoritative. This fixture never
decrypts, encrypts, fabricates membership or replaces unsupported data with an
empty success. Bounded lists/rooms are explicit test-service limits.
"""
import json,urllib.parse
from empty_native_sync import EmptyNativeSync
from native_profiles import PROFILES,profiles_extension

class BackendSyncError(Exception):
 def __init__(self,status,payload):self.status=status;self.payload=payload

class NativeRoomSync(EmptyNativeSync):
 allows_room_subscriptions=True

 def supported_extensions(self):return super().supported_extensions()|{PROFILES}

 def extra_extensions(self,legacy,state,request,authorization):
  return profiles_extension(self,state,authorization)

 def respond(self,*args):
  try:return super().respond(*args)
  except BackendSyncError as error:return error.status,error.payload
  except NotImplementedError:return 501,{'errcode':'M_UNRECOGNIZED','error':'Unsupported controlled native-sync request'}
  except (ValueError,TypeError,KeyError):return 400,{'errcode':'M_INVALID_PARAM','error':'Invalid native-sync request or backend payload'}
  except RuntimeError:return 502,{'errcode':'M_UNKNOWN','error':'Actual Matrix backend did not supply required data'}

 def merge_list(self,previous,current):
  value=dict(previous);value.update(current);return value

 def backend_json(self,path,authorization):
  status,_,body=self.backend.request('GET',path,headers={'Authorization':authorization})
  try:payload=json.loads(body)
  except (TypeError,ValueError):raise RuntimeError('Actual backend returned invalid JSON')
  if status!=200:raise BackendSyncError(status,payload)
  return payload

 def configure_backend_sync(self,parameters,state,request,authorization):
  subscriptions=request.get('room_subscriptions',{})
  if not isinstance(subscriptions,dict):raise ValueError()
  state.setdefault('subscriptions',{}).update(subscriptions)
  if len(state['subscriptions'])>64:raise NotImplementedError()
  configurations=list(state['lists'].values())+list(state['subscriptions'].values())
  maximum=20
  for config in configurations:
   if not isinstance(config,dict):raise ValueError()
   if set(config)-{'ranges','filters','required_state','timeline_limit'}:raise NotImplementedError()
   self.validate_filters(config.get('filters') or {})
   pairs=config.get('required_state',[])
   if not isinstance(pairs,list) or any(not isinstance(pair,list) or len(pair)!=2 or not all(isinstance(value,str) for value in pair) for pair in pairs):raise ValueError()
   limit=config.get('timeline_limit',0)
   if not isinstance(limit,int) or isinstance(limit,bool) or not 0<=limit<=1000:raise NotImplementedError()
   maximum=max(maximum,limit)
  # Full state allows genuine filtering/member/encryption metadata even on a
  # fresh room-list connection. Non-to-device streams retain the base class's
  # initial-sync strategy, so they cannot acknowledge another stream's keys.
  parameters.update(full_state='true',filter=json.dumps({'room':{'include_leave':True,'timeline':{'limit':maximum}}},separators=(',',':')))
  if 'user_id' not in state:
   state['user_id']=self.backend_json('/_matrix/client/v3/account/whoami',authorization)['user_id']
  joined=set(self.backend_json('/_matrix/client/v3/joined_rooms',authorization)['joined_rooms']);state['departures']={}
  for rid,room in state.get('native_rooms',{}).items():
   if room['membership']!='join' or rid in joined:continue
   events=self.backend_json('/_matrix/client/v3/rooms/'+urllib.parse.quote(rid,safe='')+'/state',authorization)
   own=next((e for e in events if e.get('type')=='m.room.member' and e.get('state_key')==state['user_id']),None)
   if own is None or own.get('content',{}).get('membership') not in ['leave','ban']:raise RuntimeError('Backend membership state is not yet consistent')
   state['departures'][rid]=events

 @staticmethod
 def validate_filters(filters):
  if not isinstance(filters,dict):raise ValueError()
  if set(filters)-{'is_dm','is_encrypted','is_invite','room_types','not_room_types'}:raise NotImplementedError()
  for name in ['is_dm','is_encrypted','is_invite']:
   if name in filters and not isinstance(filters[name],bool):raise ValueError()
  for name in ['room_types','not_room_types']:
   if name in filters and (not isinstance(filters[name],list) or any(value is not None and not isinstance(value,str) for value in filters[name])):raise ValueError()

 @staticmethod
 def matches(room,filters):
  NativeRoomSync.validate_filters(filters)
  states=room['state'];creation=states.get('m.room.create\0',{}).get('content',{})
  checks={'is_dm':room.get('is_dm',False),'is_encrypted':'m.room.encryption\0' in states,'is_invite':room['membership']=='invite'}
  for name,actual in checks.items():
   if name in filters and filters[name]!=actual:return False
  kind=creation.get('type')
  if filters.get('room_types') and kind not in filters['room_types']:return False
  if kind in filters.get('not_room_types',[]):return False
  return room['membership'] in ['join','invite']

 def render_rooms(self,legacy,state,request):
  cache=state.setdefault('native_rooms',{})
  for membership,group in legacy.get('rooms',{}).items():
   if membership not in ['join','invite','leave']:raise NotImplementedError()
   for room_id,raw in group.items():
    room=cache.setdefault(room_id,{'state':{},'delivered':[],'sent':False})
    room.update(membership=membership,raw=raw)
    events=raw.get('state',raw.get('invite_state',{})).get('events',[])
    events=events+raw.get('timeline',{}).get('events',[])
    for event in events:
     if 'state_key' in event:room['state'][event['type']+'\0'+event['state_key']]=event
    room['bump_stamp']=max(room.get('bump_stamp',0),*[int(e.get('origin_server_ts',0)) for e in events],0)
  if len(cache)>64:raise NotImplementedError()
  for rid,events in state.get('departures',{}).items():
   room=cache[rid];room['membership']='leave';room['raw']={'state':{'events':events},'timeline':{'events':[]}}
   for event in events:
    if 'state_key' in event:room['state'][event['type']+'\0'+event['state_key']]=event
  for event in legacy.get('account_data',{}).get('events',[]):
   if event.get('type')=='m.direct':state['direct_rooms']=[rid for rooms in event.get('content',{}).values() for rid in rooms]
  for rid,room in cache.items():room['is_dm']=rid in state.get('direct_rooms',[])
  selected={};lists={}
  for name,config in state['lists'].items():
   filters=config.get('filters') or {}
   if not isinstance(filters,dict):raise ValueError()
   ordered=sorted([rid for rid,room in cache.items() if self.matches(room,filters)],key=lambda rid:(-cache[rid]['bump_stamp'],rid))
   lists[name]={'count':len(ordered)}
   for bounds in config.get('ranges',[]):
    if not isinstance(bounds,list) or len(bounds)!=2 or not all(isinstance(v,int) and not isinstance(v,bool) for v in bounds) or not 0<=bounds[0]<=bounds[1]<=10000:raise ValueError()
    for rid in ordered[bounds[0]:bounds[1]+1]:selected.setdefault(rid,[]).append(config)
  for rid,config in state['subscriptions'].items():
   if rid not in cache:raise NotImplementedError() # No invented visibility.
   selected.setdefault(rid,[]).append(config)
  # Previously delivered rooms must convey their real leave event even after
  # they no longer match any joined/invited list.
  for rid,room in cache.items():
   if room.get('sent') and room['membership']=='leave':selected.setdefault(rid,room.get('configuration',[]))
  result={}
  for rid,configs in selected.items():
   room=cache[rid];raw=room['raw'];timeline=raw.get('timeline',{});events=timeline.get('events',[])
   limit=max(c.get('timeline_limit',0) for c in configs)
   supplied=events[-limit:] if limit else []
   known=set(room['delivered']);fresh=[e for e in supplied if e.get('event_id') not in known]
   initial=not room['sent'];rendered=supplied if initial else fresh
   required=[]
   pairs=[pair for config in configs for pair in config.get('required_state',[])]
   for key,event in room['state'].items():
    typ,state_key=key.split('\0',1)
    for pair in pairs:
     if not isinstance(pair,list) or len(pair)!=2:raise ValueError()
     wanted_type,wanted_key=pair
     if wanted_key=='$ME':wanted_key=state['user_id']
     if wanted_key=='$LAZY' and wanted_type=='m.room.member':wanted_key='*'
     if wanted_type in ['*',typ] and wanted_key in ['*',state_key]:required.append(event);break
   value={'initial':initial,'is_dm':room['is_dm'],'required_state':required,'timeline':rendered,'num_live':0 if initial else len(fresh),'limited':bool(timeline.get('limited',False) and rendered),'bump_stamp':room['bump_stamp']}
   if timeline.get('prev_batch'):value['prev_batch']=timeline['prev_batch']
   for typ,field,key in [('m.room.name','name','name'),('m.room.avatar','avatar','url')]:
    event=room['state'].get(typ+'\0')
    if event is not None:value[field]=event.get('content',{}).get(key)
   if value.get('name') is None:value.pop('name',None)
   if room['membership']=='invite':value['invite_state']=raw.get('invite_state',{}).get('events',[])
   summary=raw.get('summary',{})
   for membership,field,summary_key in [('join','joined_count','m.joined_member_count'),('invite','invited_count','m.invited_member_count')]:
    value[field]=summary.get(summary_key,sum(e.get('content',{}).get('membership')==membership for e in room['state'].values() if e.get('type')=='m.room.member'))
   value.update(raw.get('unread_notifications',{}))
   result[rid]=value;room['sent']=True;room['configuration']=configs
   room['delivered']=list(dict.fromkeys(room['delivered']+[e['event_id'] for e in supplied if 'event_id' in e]))[-4096:]
  state['selected_room_ids']=list(selected)
  return 200,result,lists

 def room_extension(self,name,legacy,state):
  result={};selected=set(state.get('selected_room_ids',[]))
  for group in legacy.get('rooms',{}).values():
   for rid,raw in group.items():
    if rid not in selected:continue
    if name=='account_data':result[rid]=raw.get('account_data',{}).get('events',[])
    else:
     event=next((e for e in raw.get('ephemeral',{}).get('events',[]) if e.get('type')=='m.'+name.rstrip('s')),None)
     if event is not None:result[rid]=event
  return result
