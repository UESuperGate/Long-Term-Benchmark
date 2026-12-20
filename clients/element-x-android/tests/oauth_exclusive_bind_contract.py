"""Reject a second bind to our own room fixture; preserve its live listener."""
from pathlib import Path
import argparse,hashlib,json,secrets,shutil,socket,sys,urllib.request
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(Path(__file__).parent/'fixtures'))
from oauth_gateway import Authority,Backend,Server,State
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
runtime=ROOT/'work/elementx-oauth-rooms18886-runtime-private';startup=json.loads((runtime/'server.stdout.jsonl').read_text().splitlines()[0])
gateway=Path(__file__).parent/'fixtures/oauth_gateway.py';assert startup['sourceSha256']==hashlib.sha256(gateway.read_bytes()).hexdigest()
private_root=ROOT/'work/elementx-bind-host-private';private_root.mkdir(exist_ok=True);(private_root/'.gitignore').write_text('*\n');private=private_root/('run-'+secrets.token_hex(12));private.mkdir()
report={'passed':False,'kind':'actual-windows-exclusive-room-fixture-bind','sourceSha256':startup['sourceSha256'],'completeTaskPass':False,'agentResult':False}
try:
 rejected=False;duplicate=None
 try:duplicate=Server(('127.0.0.1',18886),Authority(State(private/'unused.sqlite'),Backend('http://127.0.0.1:18769'),'http://127.0.0.1:18886'))
 except OSError as error:rejected=True;report['duplicateBindErrorCode']=getattr(error,'winerror',None) or error.errno
 finally:
  if duplicate is not None:duplicate.server_close()
 assert rejected,'Existing owned listener allowed an ambiguous duplicate bind';report['duplicateBindRejected']=True
 with urllib.request.urlopen('http://127.0.0.1:18886/_matrix/client/versions',timeout=30) as response:versions=json.loads(response.read());assert response.status==200
 assert versions.get('unstable_features',{}).get('org.matrix.simplified_msc3575') is True;report['originalListenerStillServesActualNativeCapability']=True;report['passed']=True
finally:
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');shutil.copy2(gateway,out/'oauth_gateway.py');shutil.copy2(Path(__file__),out/'test-source.py')
 assert private.resolve().is_relative_to(private_root.resolve());shutil.rmtree(private)
print(json.dumps(report))
