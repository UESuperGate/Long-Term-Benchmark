"""Maintain only the idle owned AS, preserving its complete SQLite/TLS state."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,sqlite3,ssl,subprocess,sys,urllib.request
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--candidate',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
runtime=ROOT/'work/elementx-oauth-rooms18886-runtime-private';candidate=a.candidate.resolve();assert candidate.is_relative_to((ROOT/'work').resolve()) and candidate.name.startswith('elementx-oauth-revocation-observed-service-')
report={'passed':False,'kind':'owned-idle-revocation-observation-service-maintenance','deviceCommandsExecuted':False,'sdkPass':False,'devicePass':False,'databaseReinitialized':False,'tlsRegenerated':False,'functionalFixClaim':False}
def digest(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
def snapshot():
 db=sqlite3.connect('file:'+str((runtime/'oauth.sqlite').resolve())+'?mode=ro',uri=True)
 try:
  result={}
  for (table,) in db.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name").fetchall():
   quote=lambda value:'"'+value.replace('"','""')+'"';columns=[row[1] for row in db.execute('PRAGMA table_info('+quote(table)+')')];checksum=hashlib.sha256();count=0
   for row in db.execute('SELECT * FROM '+quote(table)+' ORDER BY '+','.join(map(quote,columns))):checksum.update((json.dumps(row,separators=(',',':'),default=lambda value:value.hex())+'\n').encode());count+=1
   result[table]={'rows':count,'dataSha256':checksum.hexdigest()}
  return result
 finally:db.close()
try:
 process=psutil.Process();allowed=process.cpu_affinity();process.cpu_affinity([2 if 2 in allowed else allowed[-1]])
 if os.name=='nt':process.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 manifest=json.loads((candidate/'source-manifest.json').read_text());host=json.loads((ROOT/manifest['hostDifferentialReport']).read_text());assert manifest['frozen'] and host['passed'];assert manifest['files']['oauth_gateway.py']==host['observedGatewaySha256'] and manifest['files']['revocation_audit.py']==host['auditModuleSha256']
 with lock_path('ltb-elementx-owned-matrix-services').open('a+') as lock:
  flock(lock,LOCK_EX)
  paths=[runtime/'device-account.json',ROOT/'work/elementx-oauth-original-android-private/device-account.json']
  for pattern in ['elementx-oauth-memberpeer-*-private/device-account.json','elementx-oauth-presencepeer-*-private/device-account.json']:paths.extend((ROOT/'work').glob(pattern))
  for path in paths:
   if path.exists():record=json.loads(path.read_text());assert record.get('owned') and record.get('deactivated'),'Active owner protected'
  report['ownedAccountFixturesChecked']=sum(path.exists() for path in paths)
  report['beforeDatabase']=snapshot();tls=runtime/'revocation-tls';report['beforeTlsSha256']={name:digest(tls/name) for name in ['root.pem','server.pem','server.key']}
  before=json.loads((runtime/'server.stdout.jsonl').read_text().splitlines()[0]);report['previousGatewaySourceSha256']=before['sourceSha256']
  result=subprocess.run([sys.executable,str(Path(__file__).with_name('start_native_room_gateway.py')),'--restart','--fixture-dir',str(candidate/'fixtures')],capture_output=True,text=True,timeout=30)
  (runtime/'observed-maintenance-private.stdout').write_text(result.stdout);(runtime/'observed-maintenance-private.stderr').write_text(result.stderr);report['startExitCode']=result.returncode;assert result.returncode==0
  report['afterDatabase']=snapshot();report['afterTlsSha256']={name:digest(tls/name) for name in ['root.pem','server.pem','server.key']};assert report['beforeDatabase']==report['afterDatabase'];assert report['beforeTlsSha256']==report['afterTlsSha256']
  startup=json.loads((runtime/'server.stdout.jsonl').read_text().splitlines()[0]);assert startup['sourceSha256']==manifest['files']['oauth_gateway.py'] and startup['revocationAuditAdapterSha256']==manifest['files']['revocation_audit.py'] and startup['revocationAuditEnabled']
  opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPSHandler(context=ssl.create_default_context(cafile=str(tls/'root.pem'))))
  for origin in ['http://127.0.0.1:18886','https://127.0.0.1:18887']:
   with opener.open(origin+'/.well-known/oauth-authorization-server',timeout=10) as response:metadata=json.load(response);assert response.status==200 and metadata['revocation_endpoint']=='https://127.0.0.1:18887/oauth/revoke'
  report.update(passed=True,allDatabaseRowsPreserved=True,tlsFilesUnchanged=True,actualHttpAndVerifiedTlsMetadataPass=True,activeGatewaySourceSha256=startup['sourceSha256'],activeAuditModuleSha256=startup['revocationAuditAdapterSha256'],revocationAuditFileReady=(runtime/'revocation-observations.jsonl').is_file())
except BaseException as error:report['errorType']=type(error).__name__
finally:(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({key:report.get(key) for key in ['passed','startExitCode','allDatabaseRowsPreserved','tlsFilesUnchanged','actualHttpAndVerifiedTlsMetadataPass','activeGatewaySourceSha256','activeAuditModuleSha256','errorType']}))
raise SystemExit(0 if report['passed'] else 1)
