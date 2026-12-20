"""Keep the base owner separate from its same-user final-SDK linked peer."""
from pathlib import Path
import argparse,hashlib,json,sqlite3
from product_profile_round import PROFILES,acknowledged_owner_sync_states
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);database=out/'synthetic-sync.sqlite'
user='@synthetic:test';owner='Bearer synthetic-owner';peer='Bearer synthetic-peer'
def state(connection,enabled=False,who=user):return {'connection_id':connection,'user_id':who,'extensions':{PROFILES:{'enabled':True}} if enabled else {}}
def insert(db,key,value,authorization,ack=1,binding=None):
 binding=binding or hashlib.sha256((authorization+'\0'+value['connection_id']).encode()).hexdigest()
 db.execute('INSERT INTO empty_native_sync_pos VALUES(?,?,?,?)',(key,json.dumps(value),binding,ack))
report={'passed':False,'kind':'actual-profile-owner-token-binding-host','syntheticProtocolRows':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False}
try:
 with sqlite3.connect(database) as db:
  db.execute('CREATE TABLE empty_native_sync_pos(pos TEXT,value TEXT,binding TEXT,acknowledged INTEGER)')
  insert(db,'owner-base',state('base'),owner)
  insert(db,'linked-peer',state('peer',True),peer)
  insert(db,'different-user',state('other',True,'@other:test'),owner)
  insert(db,'unacknowledged',state('pending',True),owner,0)
  insert(db,'wrong-binding',state('wrong',True),owner,binding='invalid-synthetic-binding')
 rows=acknowledged_owner_sync_states(database,owner,user);assert len(rows)==1 and rows[0]['connection_id']=='base' and PROFILES not in rows[0]['extensions']
 peer_rows=acknowledged_owner_sync_states(database,peer,user);assert len(peer_rows)==1 and peer_rows[0]['extensions'][PROFILES]['enabled']
 with sqlite3.connect(database) as db:
  value=state('final',True);value['profile_delivered']={user:{'displayname':'Synthetic profile'}};insert(db,'owner-final',value,owner)
 rows=acknowledged_owner_sync_states(database,owner,user);assert len(rows)==2 and sum(row.get('extensions',{}).get(PROFILES,{}).get('enabled') is True for row in rows)==1
 assert any(row.get('profile_delivered',{}).get(user,{}).get('displayname')=='Synthetic profile' for row in rows)
 report.update(passed=True,baseOwnerDoesNotAcceptFinalPeerExtension=True,ownerTokenAndConnectionAndUserBindingChecked=True,unacknowledgedAndWrongBindingRowsRejected=True,finalOwnerRealSnapshotRemainsObservable=True)
finally:
 source=Path(__file__).with_name('product_profile_round.py');report['productionSourceSha256']=hashlib.sha256(source.read_bytes()).hexdigest();(out/'production-source.py').write_bytes(source.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
