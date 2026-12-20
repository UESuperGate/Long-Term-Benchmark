"""External opaque transport contract only; no SDK/crypto or task acceptance claim."""
from pathlib import Path
from contextlib import closing
import argparse,concurrent.futures,hashlib,importlib.util,json,secrets,sqlite3,tempfile,threading,unittest,urllib.request,urllib.error
fixture=Path(__file__).parent/'fixtures/rendezvous_service.py'
spec=importlib.util.spec_from_file_location('rendezvous',fixture);service=importlib.util.module_from_spec(spec);spec.loader.exec_module(service)
class Contract(unittest.TestCase):
 def setUp(self):
  self.temp=tempfile.TemporaryDirectory();self.path=Path(self.temp.name)/'transport.sqlite';self.store=service.Store(self.path)
  self.server=service.Server(('127.0.0.1',0),self.store,'');self.url='http://127.0.0.1:'+str(self.server.server_port);self.server.public_url=self.url
  self.thread=threading.Thread(target=self.server.serve_forever,daemon=True);self.thread.start()
 def tearDown(self):self.server.shutdown();self.server.server_close();self.thread.join();self.temp.cleanup()
 def request(self,path,method='GET',body=None,headers=None):
  req=urllib.request.Request(self.url+path,data=body,headers=headers or {},method=method)
  try:response=urllib.request.urlopen(req,timeout=5)
  except urllib.error.HTTPError as error:response=error
  with response:return response.status,dict(response.headers),response.read()
 def create(self):
  status,headers,body=self.request(service.CREATE_PATH,'POST',b'');self.assertEqual(status,200)
  return json.loads(body)['url'][len(self.url):],headers['ETag']
 def test_opaque_exchange_and_conditional_poll(self):
  path,etag=self.create();self.assertEqual(self.request(path,headers={'If-None-Match':etag})[0],304)
  opaque=secrets.token_bytes(256);status,headers,_=self.request(path,'PUT',opaque,{'Content-Type':'text/plain','If-Match':etag});self.assertEqual(status,200)
  status,poll,body=self.request(path,headers={'If-None-Match':etag});self.assertEqual((status,body),(200,opaque));self.assertEqual(poll['ETag'],headers['ETag']);self.assertIn('Expires',poll);self.assertIn('Last-Modified',poll)
 def test_compare_and_swap_rejects_concurrent_overwrite(self):
  path,etag=self.create()
  def write(value):return self.request(path,'PUT',value,{'Content-Type':'text/plain','If-Match':etag})[0]
  with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:results=list(pool.map(write,[b'first',b'second']))
  self.assertEqual(sorted(results),[200,412]);self.assertIn(self.request(path)[2],[b'first',b'second'])
 def test_payload_survives_store_reopen(self):
  path,etag=self.create();opaque=secrets.token_bytes(99);self.assertEqual(self.request(path,'PUT',opaque,{'Content-Type':'text/plain','If-Match':etag})[0],200)
  reopened=service.Store(self.path);self.assertEqual(reopened.read(path.split('/')[-1])[2],opaque)
 def test_expiry_and_delete_are_real_server_state(self):
  path,_=self.create()
  with closing(sqlite3.connect(self.path)) as db:
   db.execute('UPDATE sessions SET expires=0 WHERE token=?',(path.split('/')[-1],));db.commit()
  self.assertEqual(self.request(path)[0],410)
  other,_=self.create();self.assertEqual(self.request(other,'DELETE')[0],204);self.assertEqual(self.request(other)[0],404)
 def test_limits_preconditions_and_session_isolation(self):
  path,etag=self.create();other,_=self.create()
  self.assertEqual(self.request(path,'PUT',b'x',{'Content-Type':'text/plain'})[0],428)
  self.assertEqual(self.request(path,'PUT',b'x',{'Content-Type':'application/json','If-Match':etag})[0],415)
  self.assertEqual(self.request(path,'PUT',b'x'*(service.MAX_BYTES+1),{'Content-Type':'text/plain','If-Match':etag})[0],413)
  self.assertEqual(self.request(other)[2],b'');self.assertEqual(self.request('/rendezvous/unknown')[0],404)

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();a.evidence.mkdir(parents=True,exist_ok=False)
 with (a.evidence/'tests.log').open('w',encoding='utf8') as log:result=unittest.TextTestRunner(stream=log,verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(Contract))
 report={'passed':result.wasSuccessful(),'kind':'host-external-transport-contract','contract':service.CONTRACT,'tests':result.testsRun,'sourceSha256':hashlib.sha256(fixture.read_bytes()).hexdigest(),'agentResult':False,'fullClientParity':False,'sdkCryptoPass':False,'completeTaskPass':False,'scope':'opaque MSC4108 HTTP transport, conditional polling/CAS, expiry, persistence and session isolation; no OIDC, SDK crypto, QR generation or native device evidence'}
 (a.evidence/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report));raise SystemExit(0 if result.wasSuccessful() else 1)
