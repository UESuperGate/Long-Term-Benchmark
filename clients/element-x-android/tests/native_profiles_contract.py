"""Synthetic edge contracts for the MSC4262 transport, separate from real HTTP.

No SDK/device/backend pass is inferred from these bounded input fixtures.
"""
from pathlib import Path
import argparse,copy,hashlib,json,sys,concurrent.futures
sys.path.insert(0,str(Path(__file__).parent/'fixtures'))
from native_profiles import PROFILES,profiles_extension
from native_room_sync import NativeRoomSync
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
checks=[]
own='@owner:example.invalid';peer='@peer:example.invalid';room='!room:example.invalid'
class Source:
 def __init__(self):self.profiles={own:{'displayname':'Owner','nullable':None},peer:{'displayname':'Peer','m.call':{'intent':'synthetic'}}};self.fail=False
 def matches(self,value,filters):return NativeRoomSync.matches(value,filters)
 def backend_json(self,path,authorization):
  if self.fail:raise RuntimeError('Synthetic backend read failure')
  from urllib.parse import unquote
  user=unquote(path.rsplit('/',1)[1]);assert authorization=='synthetic-'+user.split(':')[0]
  return copy.deepcopy(self.profiles[user])
def state():
 return {'user_id':own,'extensions':{PROFILES:{'enabled':True}},'lists':{'all':{'ranges':[[0,0]]}},'subscriptions':{},'native_rooms':{room:{'membership':'join','bump_stamp':1,'state':{'m.room.member\0'+user:{'type':'m.room.member','state_key':user,'content':{'membership':'join'}} for user in [own,peer]}}}}
def check(name,condition):assert condition,name;checks.append(name)
source=Source();value=state()
# Use an explicit authorization-aware source for all profile users, then a
# separate concurrent case below verifies per-call authorization isolation.
source.backend_json=lambda path,authorization:copy.deepcopy(source.profiles[__import__('urllib.parse',fromlist=['unquote']).unquote(path.rsplit('/',1)[1])])
first=profiles_extension(source,value,'synthetic-token')[PROFILES]['users']
check('initial-real-source-fields-including-null-preserved',first[own]['updated']==source.profiles[own] and first[peer]['updated']==source.profiles[peer])
source.profiles[peer].pop('m.call');second=profiles_extension(source,value,'synthetic-token')[PROFILES]['users']
check('removed-field-has-explicit-removal',second[peer]=={'removed':['m.call']})
value['lists']['all']['ranges']=[];source.profiles[peer]['displayname']='Changed outside window'
third=profiles_extension(source,value,'synthetic-token')[PROFILES]['users']
check('shared-user-updates-retained-outside-window',third[peer]['updated']['displayname']=='Changed outside window')
value['native_rooms'][room]['state']['m.room.member\0'+peer]['content']['membership']='leave'
fourth=profiles_extension(source,value,'synthetic-token')[PROFILES]['users']
check('no-shared-room-drops-user',fourth[peer] is None and peer not in value['profile_delivered'])
value['extensions'][PROFILES]['fields']=['displayname'];source.profiles[own]['nullable']='not-requested'
check('field-contraction-does-not-invent-removal',profiles_extension(source,value,'synthetic-token')[PROFILES]['users']=={})
value['extensions'][PROFILES]['fields']=['displayname','nullable']
check('expanded-fields-deliver-missed-update',profiles_extension(source,value,'synthetic-token')[PROFILES]['users'][own]['updated']=={'nullable':'not-requested'})
source.backend_json=lambda *_:(_ for _ in ()).throw(RuntimeError('Synthetic failure'))
try:profiles_extension(source,value,'synthetic-token');raise AssertionError('Read failure became success')
except RuntimeError:checks.append('profile-read-failure-is-not-empty-success')
source=Source()
def isolated(user):
 scoped=state();scoped.update(user_id=user,native_rooms={},lists={})
 return profiles_extension(source,scoped,'synthetic-'+user.split(':')[0])[PROFILES]['users'][user]['updated']
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
 futures=[pool.submit(isolated,user) for user in [own,peer]]
 check('concurrent-profile-authorization-is-call-local',[future.result() for future in futures]==[source.profiles[own],source.profiles[peer]])
report={'passed':True,'checks':checks,'syntheticBackend':True,'realBackendPass':False,'nativeSdkSessionPass':False,'devicePass':False,'completeTaskPass':False,'sourceSha256':hashlib.sha256(Path(__file__).with_name('fixtures').joinpath('native_profiles.py').read_bytes()).hexdigest()}
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');(out/'test-source.py').write_bytes(Path(__file__).read_bytes());print(json.dumps(report))
