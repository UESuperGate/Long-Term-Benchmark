"""Bounded MSC4262 profiles transport using real backend profile snapshots.

No profile, membership, status or call field is fabricated. Sticky delivery
state is committed with the normal sync position, so an unacknowledged response
does not discard updates. Unsupported configuration remains an explicit error.
"""
import urllib.parse

PROFILES='org.matrix.msc4262.profiles'

def profiles_extension(service,state,authorization):
 config=state['extensions'].get(PROFILES,{})
 if config.get('enabled') is not True:return {}
 if set(config)-{'enabled','lists','rooms','fields'}:raise NotImplementedError()
 for name in ['lists','rooms','fields']:
  if name in config and (not isinstance(config[name],list) or any(not isinstance(v,str) for v in config[name])):raise ValueError()
 fields=set(config['fields']) if 'fields' in config else None
 rooms=state.get('native_rooms',{});own=state['user_id'];shared={own};eligible={own}
 selected=set()
 wanted_lists=config.get('lists')
 for name,listing in state['lists'].items():
  if wanted_lists is not None and name not in wanted_lists:continue
  ordered=sorted([rid for rid,room in rooms.items() if service.matches(room,listing.get('filters') or {})],key=lambda rid:(-rooms[rid]['bump_stamp'],rid))
  for start,end in listing.get('ranges',[]):selected.update(ordered[start:end+1])
 wanted_rooms=config.get('rooms')
 for rid in state['subscriptions']:
  if wanted_rooms is None or '*' in wanted_rooms or rid in wanted_rooms:selected.add(rid)
 for rid,room in rooms.items():
  if room['membership']!='join':continue
  members={event['state_key'] for event in room['state'].values() if event.get('type')=='m.room.member' and event.get('content',{}).get('membership')=='join'}
  shared.update(members)
  if rid in selected:eligible.update(members)
 snapshots=state.setdefault('profile_delivered',{})
 if len(shared)>128 or len(snapshots)>128:raise NotImplementedError()
 users={}
 for user in sorted(set(snapshots)-shared):users[user]=None;del snapshots[user]
 # Previously delivered shared users continue to receive real global updates
 # even if a list window no longer includes their room.
 for user in sorted(eligible|set(snapshots)):
  current=service.backend_json('/_matrix/client/v3/profile/'+urllib.parse.quote(user,safe=''),authorization)
  if not isinstance(current,dict):raise RuntimeError('Actual profile response was not an object')
  if fields is not None:current={key:value for key,value in current.items() if key in fields}
  previous=snapshots.get(user,{})
  changed={key:value for key,value in current.items() if key not in previous or previous[key]!=value}
  removed=sorted(key for key in previous if key not in current and (fields is None or key in fields))
  if user not in snapshots or changed or removed:
   update={}
   if changed:update['updated']=changed
   if removed:update['removed']=removed
   users[user]=update
  saved=dict(previous);saved.update(current)
  for key in removed:saved.pop(key,None)
  snapshots[user]=saved
 return {PROFILES:{'users':users}}
