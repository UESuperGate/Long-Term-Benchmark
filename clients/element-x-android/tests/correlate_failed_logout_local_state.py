"""Read owned AS state/logs; publish only hashes and fixed state classifications."""
from pathlib import Path
import argparse,hashlib,json,shlex,sqlite3
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--round',type=Path,required=True);p.add_argument('--runtime',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
record=json.loads((a.round/'report.json').read_text());account=json.loads((a.runtime/'device-account.json').read_text());assert account['owned'] and account['deactivated']
def digest(value):return hashlib.sha256(value.encode()).hexdigest()
db=sqlite3.connect('file:'+str((a.runtime/'oauth.sqlite').resolve())+'?mode=ro',uri=True)
try:
 entries=[];identities={};users=set()
 for bucket,key,raw in db.execute('SELECT bucket,key,value FROM oauth_state WHERE bucket IN (?,?)',('access','refresh')):
  data=json.loads(raw);user=data.get('user_id','')
  if user.split(':',1)[0].casefold()!='@'+account['username'].casefold():continue
  devices=[part.split('urn:matrix:org.matrix.msc2967.client:device:',1)[1] for part in data.get('scope','').split() if part.startswith('urn:matrix:org.matrix.msc2967.client:device:')]
  assert len(devices)==1
  device=devices[0];role='peer' if digest(user+' '+device)==record['peerIdentitySha256'] else 'owner'
  identities[device]=role;users.add(user)
  entries.append({'bucket':bucket,'role':role,'userIdSha256':digest(user),'deviceIdSha256':digest(device),'accessTokenSha256':digest(data['access_token']),'clientIdSha256':digest(data['client_id']),'accessKeyMatchesTokenDigest':key==digest(data['access_token']) if bucket=='access' else None,'authorizationCodeData':bool(data.get('code_challenge'))})
finally:db.close()
events=[]
for path in (ROOT/'work/elementx-services-recovery-private').glob('run-*/dendrite.stderr'):
 for line in path.read_text(errors='replace').splitlines():
  if not any(user in line for user in users):continue
  try:fields=dict(piece.split('=',1) for piece in shlex.split(line) if '=' in piece)
  except ValueError:continue
  message=fields.get('msg','');device=fields.get('device_id',fields.get('deviceID',''));roles=sorted({role for value,role in identities.items() if value in fields.get('devices','')})
  events.append({'time':fields.get('time'),'level':fields.get('level'),'messageSha256':digest(message),'deviceRole':identities.get(device,'other_or_unreported'),'deviceIdSha256':digest(device) if device else None,'deviceListRoles':roles,'logoutRoute':fields.get('req.path','').endswith('/logout'),'accountDeactivationRoute':fields.get('req.path','').endswith('/account/deactivate'),'userLoggedOutMessage':message.lower()=='user has logged out','staticErrorMarkers':[word for word in ['logout','logged','delete','removed','device','failed','error','missing','not found','database','deadlock','timeout'] if word in message.lower()]})
report={'passed':True,'kind':'failed-logout-local-state-correlation','roundPassed':False,'sdkPass':False,'devicePass':False,'networkRequestsPerformed':False,'deviceCommandsExecuted':False,'roundReportSha256':hashlib.sha256((a.round/'report.json').read_bytes()).hexdigest(),'asRecords':entries,'backendEvents':events,'originalRevocationHttpStatusNotArchived':True,'originalBackendLogoutHttpStatusNotArchived':True,'postCleanupStateCannotProveOriginalWhoamiStatus':True}
(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'passed':True,'ownedAccessRows':sum(row['bucket']=='access' for row in entries),'logoutEvents':[row for row in events if row['logoutRoute']],'networkRequestsPerformed':False},indent=2))
