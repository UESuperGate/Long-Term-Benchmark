"""Stateful MSC4108 transport boundary. Payloads are opaque; SDKs own encryption."""
import argparse,hashlib,json,secrets,sqlite3,time
from contextlib import contextmanager
from email.utils import formatdate
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
from pathlib import Path

CREATE_PATH='/_matrix/client/unstable/org.matrix.msc4108/rendezvous'
PREFIX='/rendezvous/'
MAX_BYTES=10240
CONTRACT='msc4108-opaque-transport-v1'

class Store:
 def __init__(self,path,ttl=120):
  self.path=str(path);self.ttl=ttl
  with self.connect() as db:db.execute('CREATE TABLE IF NOT EXISTS sessions (token TEXT PRIMARY KEY, body BLOB NOT NULL, version INTEGER NOT NULL, created REAL NOT NULL, modified REAL NOT NULL, expires REAL NOT NULL, deleted INTEGER NOT NULL DEFAULT 0)')
 @contextmanager
 def connect(self):
  db=sqlite3.connect(self.path,timeout=15)
  try:
   with db:yield db
  finally:db.close()
 def create(self,body):
  if len(body)>MAX_BYTES:return 413,{},b''
  token=secrets.token_urlsafe(32);now=time.time()
  with self.connect() as db:db.execute('INSERT INTO sessions VALUES(?,?,0,?,?,?,0)',(token,body,now,now,now+self.ttl))
  return self.read(token)
 def read(self,token,etag=None):
  with self.connect() as db:row=db.execute('SELECT body,version,created,modified,expires,deleted FROM sessions WHERE token=?',(token,)).fetchone()
  if not row or row[5]:return 404,{},b''
  body,version,created,modified,expires,_=row
  if time.time()>=expires:return 410,{},b''
  headers={'ETag':'"'+str(version)+'"','Expires':formatdate(expires,usegmt=True),'Last-Modified':formatdate(modified,usegmt=True),'Content-Type':'text/plain','X-Max-Bytes':str(MAX_BYTES),'X-Session-Token':token}
  return (304 if etag==headers['ETag'] else 200),headers,(b'' if etag==headers['ETag'] else body)
 def write(self,token,etag,body,content_type):
  if len(body)>MAX_BYTES:return 413,{},b''
  if content_type!='text/plain':return 415,{},b''
  if not etag:return 428,{},b''
  db=sqlite3.connect(self.path,timeout=15)
  try:
   db.execute('BEGIN IMMEDIATE');row=db.execute('SELECT version,expires,deleted FROM sessions WHERE token=?',(token,)).fetchone()
   if not row or row[2]:db.rollback();return 404,{},b''
   if time.time()>=row[1]:db.rollback();return 410,{},b''
   if etag!='"'+str(row[0])+'"':db.rollback();return 412,{},b''
   db.execute('UPDATE sessions SET body=?,version=version+1,modified=? WHERE token=?',(body,time.time(),token));db.commit()
  finally:db.close()
  status,headers,_=self.read(token);return status,headers,b''
 def delete(self,token):
  with self.connect() as db:result=db.execute('UPDATE sessions SET deleted=1,body=? WHERE token=? AND deleted=0',(b'',token))
  return (204 if result.rowcount else 404),{},b''

class Handler(BaseHTTPRequestHandler):
 protocol_version='HTTP/1.1'
 def log_message(self,*args):pass
 def respond(self,result):
  status,headers,body=result;self.send_response(status)
  for key,value in headers.items():
   if key!='X-Session-Token':self.send_header(key,value)
  self.send_header('Content-Length',str(len(body)));self.end_headers()
  if body:self.wfile.write(body)
 def body(self):
  try:size=int(self.headers.get('Content-Length','0'))
  except ValueError:return None
  if size<0 or size>MAX_BYTES:return None
  return self.rfile.read(size)
 def token(self):
  value=self.path[len(PREFIX):] if self.path.startswith(PREFIX) else ''
  return value if len(value)==43 and all(c.isalnum() or c in '-_' for c in value) else ''
 def do_POST(self):
  if self.path!=CREATE_PATH:self.respond((404,{},b''));return
  body=self.body()
  if body is None:self.respond((413,{},b''));self.close_connection=True;return
  status,headers,_=self.server.store.create(body)
  if status==200:
   token=headers.pop('X-Session-Token');payload=json.dumps({'url':self.server.public_url+PREFIX+token}).encode();headers['Content-Type']='application/json';self.respond((200,headers,payload))
  else:self.respond((status,headers,b''))
 def do_GET(self):self.respond(self.server.store.read(self.token(),self.headers.get('If-None-Match')))
 def do_PUT(self):
  body=self.body()
  if body is None:self.respond((413,{},b''));self.close_connection=True;return
  self.respond(self.server.store.write(self.token(),self.headers.get('If-Match'),body,self.headers.get('Content-Type')))
 def do_DELETE(self):self.respond(self.server.store.delete(self.token()))

class Server(ThreadingHTTPServer):
 daemon_threads=True
 def __init__(self,address,store,public_url):
  super().__init__(address,Handler);self.store=store;self.public_url=public_url.rstrip('/')

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--database',type=Path,required=True);p.add_argument('--public-url',required=True);p.add_argument('--listen',default='127.0.0.1');p.add_argument('--port',type=int,default=18785);p.add_argument('--ttl-seconds',type=int,default=120);a=p.parse_args()
 if not 1<=a.ttl_seconds<=600:p.error('TTL must be between 1 and 600 seconds')
 if not a.public_url.startswith(('http://127.0.0.1:','https://')):p.error('Use loopback HTTP for host checks or a verified HTTPS endpoint for clients')
 a.database.parent.mkdir(parents=True,exist_ok=True)
 print(json.dumps({'contract':CONTRACT,'payloadPolicy':'opaque; no decryption, check codes, session grant or success fabrication','sourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}),flush=True)
 Server((a.listen,a.port),Store(a.database,a.ttl_seconds),a.public_url).serve_forever()
