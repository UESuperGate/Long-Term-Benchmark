"""Exercise actual Windows exclusive bind and opaque byte transport."""
from pathlib import Path
import argparse,hashlib,http.server,json,socket,threading,urllib.error,urllib.request
from product_peer_round import ImageTransport
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
payload=b'public transport fixture';checks=[]
class Handler(http.server.BaseHTTPRequestHandler):
 def log_message(self,*args):pass
 def do_GET(self):
  if self.path!='/opaque-fixture':self.send_error(404);return
  self.send_response(200);self.send_header('Content-Length',str(len(payload)));self.end_headers();self.wfile.write(payload)
server=ImageTransport(('127.0.0.1',0),Handler);port=server.server_address[1];thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
report={'passed':False,'devicePass':False,'cameraScanClaim':False,'sdkPairingClaim':False,'completeTaskPass':False,'agentResult':False,'hostPort':port,'kind':'external-peer-actual-opaque-transport-contract','sourceSha256':hashlib.sha256(Path(__file__).with_name('product_peer_round.py').read_bytes()).hexdigest()}
try:
 opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
 with opener.open('http://127.0.0.1:'+str(port)+'/opaque-fixture',timeout=5) as response:checks.append({'name':'opaque-byte-transport','passed':response.read()==payload})
 try:opener.open('http://127.0.0.1:'+str(port)+'/wrong-fixture',timeout=5);checks.append({'name':'wrong-path-rejected','passed':False})
 except urllib.error.HTTPError as error:checks.append({'name':'wrong-path-rejected','passed':error.code==404})
 duplicate=socket.socket()
 try:
  duplicate.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1);duplicate.bind(('127.0.0.1',port));checks.append({'name':'duplicate-windows-reuse-bind-rejected','passed':False})
 except OSError as error:checks.append({'name':'duplicate-windows-reuse-bind-rejected','passed':True,'errno':error.errno})
 finally:duplicate.close()
 with opener.open('http://127.0.0.1:'+str(port)+'/opaque-fixture',timeout=5) as response:checks.append({'name':'original-service-still-exact','passed':response.read()==payload})
 report['passed']=all(row['passed'] for row in checks)
finally:
 server.shutdown();server.server_close();thread.join(timeout=5);report['serverStopped']=not thread.is_alive();report['checks']=checks
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
raise SystemExit(0 if report['passed'] and report['serverStopped'] else 1)
