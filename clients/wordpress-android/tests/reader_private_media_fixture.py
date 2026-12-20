"""Owned TLS/CONNECT boundary for real private Reader media; no device/global trust edits."""
from contextlib import contextmanager
import datetime
import hashlib
from http.server import BaseHTTPRequestHandler
import json
from pathlib import Path
import secrets
import select
import socket
import ssl
import struct
import tempfile
import threading
import time
import zlib
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID
from cloud_account_fixture import ExclusiveLoopbackHTTPServer

ROOT=Path(__file__).resolve().parents[3]
HOST='private.files.wordpress.com'


def png_bytes():
    def chunk(kind,value):return struct.pack('>I',len(value))+kind+value+struct.pack('>I',zlib.crc32(kind+value)&0xffffffff)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',1,1,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(b'\0\x20\x80\xe0\xff'))+chunk(b'IEND',b'')


@contextmanager
def private_media_fixture(token_valid,evidence,tls_port=0,proxy_port=0,logical_port=None):
    private_root=ROOT/'work/wordpress-parallel-reader-tls-private';private_root.mkdir(exist_ok=True)
    ignore=private_root/'.gitignore'
    if ignore.exists():assert ignore.read_bytes()==b'*\n'
    else:ignore.write_bytes(b'*\n')
    private_dir=Path(tempfile.mkdtemp(prefix='owned-',dir=private_root)).resolve()
    assert private_dir.parent==private_root.resolve()
    owned={};servers=[];started_servers=[];workers=[];connections=set();guard=threading.Lock();stop=threading.Event()
    cookie=[secrets.token_urlsafe(20)];png=png_bytes()
    evidence.update({'requests':[],'tunnels':[],'nativeClientPassed':False,'systemTrustChanged':False,
                     'deviceDnsChanged':False,'serverStopped':False,'privateInputsRemoved':False,'cleanupErrors':[]})
    try:
        now=datetime.datetime.now(datetime.timezone.utc)
        ca_key=rsa.generate_private_key(public_exponent=65537,key_size=2048)
        ca_name=x509.Name([x509.NameAttribute(NameOID.COMMON_NAME,'Round-owned Reader media CA')])
        ca=x509.CertificateBuilder().subject_name(ca_name).issuer_name(ca_name).public_key(ca_key.public_key()).serial_number(x509.random_serial_number()).not_valid_before(now-datetime.timedelta(days=1)).not_valid_after(now+datetime.timedelta(days=2)).add_extension(x509.BasicConstraints(ca=True,path_length=0),critical=True).sign(ca_key,hashes.SHA256())
        server_key=rsa.generate_private_key(public_exponent=65537,key_size=2048)
        leaf=x509.CertificateBuilder().subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME,HOST)])).issuer_name(ca_name).public_key(server_key.public_key()).serial_number(x509.random_serial_number()).not_valid_before(now-datetime.timedelta(days=1)).not_valid_after(now+datetime.timedelta(days=2)).add_extension(x509.SubjectAlternativeName([x509.DNSName(HOST)]),critical=False).add_extension(x509.BasicConstraints(ca=False,path_length=None),critical=True).sign(ca_key,hashes.SHA256())
        ca_pem=ca.public_bytes(serialization.Encoding.PEM).decode('ascii')
        for name,raw in [('server.pem',leaf.public_bytes(serialization.Encoding.PEM)+ca.public_bytes(serialization.Encoding.PEM)),('server-key.pem',server_key.private_bytes(serialization.Encoding.PEM,serialization.PrivateFormat.PKCS8,serialization.NoEncryption()))]:
            path=private_dir/name
            with path.open('xb') as output:output.write(raw)
            owned[path]=hashlib.sha256(raw).hexdigest()
            evidence.setdefault('ownedPrivateInputs',[]).append({'path':path.relative_to(ROOT).as_posix(),'sha256':owned[path]})
        evidence['caSha256']=hashlib.sha256(ca.public_bytes(serialization.Encoding.DER)).hexdigest()
        class Media(BaseHTTPRequestHandler):
            protocol_version='HTTP/1.1'
            def log_message(self,*args):pass
            def do_GET(self):
                authorization=self.headers.get('Authorization','')
                bearer=authorization.startswith('Bearer ') and token_valid(authorization[7:])
                selected_cookie=('reader_session='+cookie[0]) in self.headers.get('Cookie','').split('; ')
                status=200 if (self.path in ('/authorized.png','/slow.png','/cookie-login') and bearer) or (self.path=='/cookie-only.png' and not authorization and selected_cookie) else 401
                row={'path':self.path,'method':'GET','host':self.headers.get('Host',''),'bearerPresent':bool(authorization),'bearerValid':bool(bearer),'cookieValid':selected_cookie,'status':status,'bytesSent':0}
                with guard:evidence['requests'].append(row)
                body=png if status==200 and self.path.endswith('.png') else b'logged-in' if status==200 else b'unauthorized'
                self.send_response(status);self.send_header('Content-Type','image/png' if self.path.endswith('.png') else 'text/plain')
                self.send_header('Content-Length',str(len(body)));self.send_header('Connection','close')
                if self.path=='/cookie-login' and status==200:self.send_header('Set-Cookie','reader_session='+cookie[0]+'; Path=/; Secure; HttpOnly; SameSite=None')
                self.end_headers()
                if self.path=='/slow.png' and status==200:
                    until=time.monotonic()+15
                    while not stop.is_set() and time.monotonic()<until:
                        try:
                            if select.select([self.connection],[],[],.05)[0] and not self.connection.recv(1):
                                row['peerClosedBeforeBody']=True;return
                        except (OSError,ssl.SSLError):row['peerClosedBeforeBody']=True;return
                    if stop.is_set():return
                try:self.wfile.write(body);row['bytesSent']=len(body)
                except (OSError,ssl.SSLError):row['peerClosedBeforeBody']=True
        tls=ExclusiveLoopbackHTTPServer(('127.0.0.1',tls_port),Media);servers.append(tls)
        context=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);context.load_cert_chain(private_dir/'server.pem',private_dir/'server-key.pem')
        tls.socket=context.wrap_socket(tls.socket,server_side=True)
        target_port=logical_port or tls.server_port
        target=HOST+':'+str(target_port)
        class Proxy(BaseHTTPRequestHandler):
            protocol_version='HTTP/1.1'
            def log_message(self,*args):pass
            def do_CONNECT(self):
                allowed=self.path==target
                with guard:evidence['tunnels'].append({'target':self.path,'allowed':allowed})
                if not allowed:self.send_error(403);return
                remote=socket.create_connection(('127.0.0.1',tls.server_port),timeout=10)
                peers=(self.connection,remote)
                with guard:connections.update(peers)
                try:
                    self.send_response(200,'Connection established');self.end_headers();self.wfile.flush()
                    for peer in peers:peer.setblocking(False)
                    while not stop.is_set():
                        ready=select.select(peers,[],[],.05)[0]
                        for peer in ready:
                            chunk=peer.recv(65536)
                            if not chunk:return
                            destination=remote if peer is self.connection else self.connection
                            destination.settimeout(5);destination.sendall(chunk);destination.setblocking(False)
                except OSError:pass
                finally:
                    with guard:
                        for peer in peers:connections.discard(peer)
                    remote.close();self.close_connection=True
        proxy=ExclusiveLoopbackHTTPServer(('127.0.0.1',proxy_port),Proxy);servers.append(proxy)
        for server in servers:
            worker=threading.Thread(target=server.serve_forever,daemon=True);worker.start();workers.append(worker);started_servers.append(server)
        evidence['exclusiveListeners']=True
        evidence['pngSha256']=hashlib.sha256(png).hexdigest()
        yield {'origin':'https://'+HOST+('' if target_port==443 else ':'+str(target_port)),'proxyOrigin':'http://127.0.0.1:'+str(proxy.server_port),'caPem':ca_pem,'png':png,'host':HOST,'tlsPort':tls.server_port,'logicalPort':target_port,'proxyPort':proxy.server_port}
    finally:
        stop.set();cookie[0]=''
        with guard:
            for connection in list(connections):
                try:connection.shutdown(socket.SHUT_RDWR)
                except OSError:pass
        for server in reversed(servers):
            try:
                if server in started_servers:server.shutdown()
                server.server_close()
            except BaseException as error:evidence['cleanupErrors'].append(type(error).__name__)
        for worker in workers:worker.join(timeout=5)
        evidence['serverStopped']=not any(worker.is_alive() for worker in workers)
        for path,digest in owned.items():
            try:
                assert path.parent==private_dir and hashlib.sha256(path.read_bytes()).hexdigest()==digest
                path.unlink();assert not path.exists()
            except BaseException as error:evidence['cleanupErrors'].append('owned TLS input: '+str(error))
        try:private_dir.rmdir();evidence['privateInputsRemoved']=not private_dir.exists()
        except BaseException as error:evidence['cleanupErrors'].append('owned TLS directory: '+str(error))
        evidence['cookieSessionCleared']=cookie[0]==''
