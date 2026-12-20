"""Verify the real OS rejects a competing SO_REUSEADDR bind to our own listener."""
import argparse
import http.server
import json
import os
from pathlib import Path
import socket
from exclusive_http_server import ExclusiveHttpServer,SOURCE_SHA256

parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'kind':'host-socket-boundary-only','deviceOperationsStarted':False,
        'activeServicesChanged':False,'exclusiveSourceSha256':SOURCE_SHA256}
server=ExclusiveHttpServer(('127.0.0.1',0),http.server.BaseHTTPRequestHandler)
peer=socket.socket(socket.AF_INET,socket.SOCK_STREAM)
try:
    report['port']=server.server_address[1]
    report['reuseAddressEnabled']=bool(server.socket.getsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR))
    if os.name=='nt':report['exclusiveAddressUseEnabled']=bool(server.socket.getsockopt(socket.SOL_SOCKET,socket.SO_EXCLUSIVEADDRUSE))
    peer.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
    try:peer.bind(server.server_address)
    except OSError as error:report.update(competingBindRejected=True,errno=error.errno,winerror=getattr(error,'winerror',None))
    else:report['competingBindRejected']=False
    report['passed']=report.get('competingBindRejected') is True and not report['reuseAddressEnabled']
    if os.name=='nt':report['passed']=report['passed'] and report['exclusiveAddressUseEnabled']
finally:
    peer.close();server.server_close();report['bothOwnedSocketsClosed']=True
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
if not report['passed']:raise SystemExit(1)
