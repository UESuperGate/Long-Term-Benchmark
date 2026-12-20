"""Exercise actual TLS hostname/CA, CONNECT, bearer/cookie PNG and socket lifecycle."""
import argparse
import hashlib
import http.client
import http.cookiejar
import json
from pathlib import Path
import secrets
import shutil
import socket
import ssl
import sys
import time
import urllib.error
import urllib.request
from urllib.parse import urlsplit
from reader_private_media_fixture import private_media_fixture

parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--logical-port',type=int);args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(exist_ok=False,parents=True)
token=secrets.token_urlsafe(20)
report={'passed':False,'nativeClientPassed':False,'privateReaderUiPassed':False,'service':{},'sourceHashes':{}}
try:
    with private_media_fixture(lambda value:value==token,report['service'],logical_port=args.logical_port) as service:
        context=ssl.create_default_context(cadata=service['caPem'])
        jar=http.cookiejar.CookieJar()
        opener=urllib.request.build_opener(urllib.request.ProxyHandler({'https':service['proxyOrigin']}),urllib.request.HTTPSHandler(context=context),urllib.request.HTTPCookieProcessor(jar))
        def get(path,bearer=False):
            request=urllib.request.Request(service['origin']+path,headers={'Authorization':'Bearer '+token} if bearer else {})
            return opener.open(request,timeout=8)
        with get('/authorized.png',True) as response:assert response.read()==service['png']
        try:get('/authorized.png')
        except urllib.error.HTTPError as error:assert error.code==401;error.close()
        else:raise AssertionError('Missing bearer was accepted')
        with get('/cookie-login',True) as response:assert response.read()==b'logged-in'
        assert len(list(jar))==1 and list(jar)[0].secure
        try:get('/cookie-only.png',True)
        except urllib.error.HTTPError as error:assert error.code==401;error.close()
        else:raise AssertionError('Cookie-only media accepted bearer interception')
        with get('/cookie-only.png') as response:assert response.read()==service['png']
        untrusted=urllib.request.build_opener(urllib.request.ProxyHandler({'https':service['proxyOrigin']}),urllib.request.HTTPSHandler(context=ssl.create_default_context()))
        try:untrusted.open(service['origin']+'/authorized.png',timeout=8)
        except urllib.error.URLError as error:assert isinstance(error.reason,ssl.SSLCertVerificationError)
        else:raise AssertionError('System trust unexpectedly accepted round-owned CA')
        proxy=urlsplit(service['proxyOrigin'])
        connection=http.client.HTTPSConnection(proxy.hostname,proxy.port,context=context,timeout=8)
        connection.set_tunnel(service['host'],service['logicalPort']);connection.request('GET','/slow.png',headers={'Authorization':'Bearer '+token})
        response=connection.getresponse();assert response.status==200
        response.close();connection.close()
        deadline=time.monotonic()+3
        while not any(row.get('peerClosedBeforeBody') for row in report['service']['requests'] if row['path']=='/slow.png') and time.monotonic()<deadline:time.sleep(.02)
        assert any(row.get('peerClosedBeforeBody') for row in report['service']['requests'] if row['path']=='/slow.png'), 'Cancelled TLS connection remained live'
        report['checks']=['CA+SAN verified over real CONNECT','valid bearer returns exact PNG','missing bearer401','real secure cookie issue and selection','bearer401 then cookie PNG','system CA rejects fixture','cancelled TLS stream peer closes']
        report['listenerPorts']=[service['tlsPort'],service['proxyPort']]
        report['passed']=True
except BaseException as error:
    report['error']=str(error);raise
finally:
    absence=[]
    for port in report.get('listenerPorts',[]):
        try:
            with socket.socket() as probe:absence.append(probe.connect_ex(('127.0.0.1',port))!=0)
        except OSError:absence.append(False)
    report['listenerAbsenceVerified']=bool(absence) and all(absence)
    report['passed']=report['passed'] and report['listenerAbsenceVerified'] and report['service'].get('serverStopped',False) and report['service'].get('privateInputsRemoved',False) and not report['service'].get('cleanupErrors')
    for name in ('reader_private_media_fixture.py','reader_private_media_fixture_check.py'):
        source=Path(__file__).with_name(name);report['sourceHashes'][name]=hashlib.sha256(source.read_bytes()).hexdigest();shutil.copyfile(source,out/name)
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
print(json.dumps({'passed':report['passed'],'serverStopped':report['service']['serverStopped'],'privateInputsRemoved':report['service']['privateInputsRemoved'],'listenerAbsenceVerified':report['listenerAbsenceVerified']}))
sys.exit(0 if report['passed'] else 1)
