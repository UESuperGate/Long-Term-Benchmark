"""Persistent real-vendor FastCGI diagnostic, isolated from the active HTTP host."""
import argparse
import json
import os
import re
import socket
import struct
import subprocess
import time
import urllib.parse
from pathlib import Path
import psutil

ROOT=Path(__file__).resolve().parents[3]
PHP=Path('D:/longterm_benchmark/.tools/php-8.3.37/php-cgi.exe')
VENDOR=ROOT/'_sources/integration-services/mediawiki-1.43.13'

def record(kind,content=b''):
    padding=(-len(content))%8
    return struct.pack('!BBHHBB',1,kind,1,len(content),padding,0)+content+b'\0'*padding

def length(value):return bytes([value]) if value<128 else struct.pack('!I',value|0x80000000)

def receive_exact(connection,size):
    chunks=[]
    while size:
        chunk=connection.recv(size)
        if not chunk:raise ConnectionError('FastCGI stream ended before END_REQUEST')
        chunks.append(chunk);size-=len(chunk)
    return b''.join(chunks)

def fastcgi_request(port,parameters,body=b'',timeout=45):
    pairs=b''
    for key,value in parameters.items():
        name=key.encode();encoded=value.encode();pairs+=length(len(name))+length(len(encoded))+name+encoded
    with socket.create_connection(('127.0.0.1',port),timeout=timeout) as connection:
        connection.settimeout(timeout);connection.sendall(record(1,struct.pack('!HB5x',1,0)))
        for offset in range(0,len(pairs),65535):connection.sendall(record(4,pairs[offset:offset+65535]))
        connection.sendall(record(4))
        for offset in range(0,len(body),65535):connection.sendall(record(5,body[offset:offset+65535]))
        connection.sendall(record(5));stdout=[];stderr=[]
        while True:
            version,kind,request_id,size,padding,_=struct.unpack('!BBHHBB',receive_exact(connection,8))
            if version!=1 or request_id!=1:raise RuntimeError('Unexpected FastCGI record identity')
            data=receive_exact(connection,size);receive_exact(connection,padding)
            if kind==6:stdout.append(data)
            elif kind==7:stderr.append(data)
            elif kind==3:
                app_status,protocol_status=struct.unpack('!IB3x',data)
                if protocol_status!=0:raise RuntimeError('FastCGI protocol status '+str(protocol_status))
                return app_status,b''.join(stdout),b''.join(stderr)

def parameters(query):
    return {'GATEWAY_INTERFACE':'CGI/1.1','SERVER_SOFTWARE':'LTB-persistent-vendor-diagnostic','SERVER_PROTOCOL':'HTTP/1.1','SERVER_NAME':'127.0.0.1','SERVER_ADDR':'127.0.0.1','SERVER_PORT':'18765','REMOTE_ADDR':'127.0.0.1','REMOTE_PORT':'18881','HTTP_HOST':'127.0.0.1:18765','HTTP_ACCEPT':'application/json','DOCUMENT_ROOT':VENDOR.as_posix(),'SCRIPT_FILENAME':(VENDOR/'api.php').as_posix(),'SCRIPT_NAME':'/w/api.php','PHP_SELF':'/w/api.php','PATH_INFO':'','REQUEST_METHOD':'GET','REQUEST_URI':'/w/api.php?'+query,'QUERY_STRING':query,'CONTENT_LENGTH':'0','CONTENT_TYPE':'','REDIRECT_STATUS':'200'}

def verify(service):
    process=psutil.Process(service['pid']);command=' '.join(process.cmdline()).replace('\\','/').lower()
    assert process.cwd().lower()==str(VENDOR).lower()
    assert PHP.name.lower() in command and ('127.0.0.1:'+str(service['port'])) in command and service['cacheId'].lower() in command
    return process

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--service',type=Path);parser.add_argument('--cleanup',action='store_true');args=parser.parse_args()
    out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    if args.service:
        service=json.loads(args.service.read_text());process=verify(service)
    else:
        assert not args.cleanup
        with socket.socket() as selected:selected.bind(('127.0.0.1',0));port=selected.getsockname()[1]
        cache_id='ltb-wikipedia-persistent-'+str(int(time.time()))
        cache=ROOT/'work/wikipedia-mediawiki-opcache-cache-20261216'
        command=[str(PHP),'-c',str(PHP.parent/'php.ini'),'-d','zend_extension='+str(PHP.parent/'ext/php_opcache.dll'),'-d','opcache.enable=1','-d','opcache.file_cache='+cache.as_posix(),'-d','opcache.file_cache_only=0','-d','opcache.cache_id='+cache_id,'-d','opcache.validate_timestamps=1','-d','opcache.revalidate_freq=0','-d','opcache.file_cache_consistency_checks=1','-b','127.0.0.1:'+str(port)]
        environment=dict(os.environ,PHP_FCGI_MAX_REQUESTS='10000');environment['PATH']=str(PHP.parent)+os.pathsep+environment.get('PATH','')
        with (out/'backend.stdout.log').open('wb') as stdout,(out/'backend.stderr.log').open('wb') as stderr:
            child=subprocess.Popen(command,cwd=VENDOR,env=environment,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
        service={'pid':child.pid,'port':port,'cacheId':cache_id,'root':str(VENDOR),'php':str(PHP),'testStillRunning':True,'retentionReason':'Unfinished persistent real-vendor warm/idle comparison','activeHttpHostChanged':False,'windowHidden':True,'startedAt':time.time()}
        (out/'service.json').write_text(json.dumps(service,indent=2),encoding='utf8');process=verify(service)
        for _ in range(40):
            if not process.is_running():raise RuntimeError('Owned PHP FastCGI backend exited before listening')
            try:
                with socket.create_connection(('127.0.0.1',port),timeout=.2):break
            except OSError:time.sleep(.2)
        else:raise RuntimeError('Owned PHP FastCGI backend did not listen')
    if args.cleanup:
        process.terminate();process.wait(timeout=30)
        absent=not psutil.pid_exists(service['pid'])
        (out/'cleanup.json').write_text(json.dumps({'pid':service['pid'],'ownershipVerified':True,'absenceVerified':absent,'activeHttpHostChanged':False},indent=2),encoding='utf8')
        assert absent;return
    title='Task04Smoke1797414187'
    common={'action':'query','converttitles':'','prop':'description|pageimages|coordinates|info','piprop':'thumbnail','pilicense':'any','pithumbsize':'330','inprop':'varianttitles|displaytitle'}
    queries=[('siteinfo',{'action':'query','meta':'siteinfo','siprop':'general'}),('prefix',{**common,'redirects':'','generator':'prefixsearch','gpsnamespace':'0','gpssearch':title,'gpslimit':'20','gpsoffset':'0'}),('fulltext',{**common,'generator':'search','gsrnamespace':'0','gsrwhat':'text','gsrinfo':'','gsrprop':'redirecttitle','gsrsearch':title,'gsrlimit':'20','gsroffset':'0'}),('login_token',{'action':'query','meta':'tokens','type':'login'})]
    probes=[]
    for name,query in queries:
        payload=urllib.parse.urlencode({'format':'json','formatversion':'2','errorformat':'html','errorsuselocal':'1','variant':'en',**query});started=time.monotonic();row={'name':name,'passed':False}
        try:
            app_status,stdout,stderr=fastcgi_request(service['port'],parameters(payload))
            header,_,body=stdout.partition(b'\r\n\r\n')
            if not body:header,_,body=stdout.partition(b'\n\n')
            status=next((line.split(b':',1)[1].strip().split()[0].decode() for line in header.splitlines() if line.lower().startswith(b'status:')),'200')
            data=json.loads(body);row.update({'status':int(status),'appStatus':app_status,'apiErrorCode':data.get('error',{}).get('code')})
            if name=='siteinfo':row['passed']=bool(data.get('query',{}).get('general'))
            elif name=='login_token':row['passed']=bool(data.get('query',{}).get('tokens',{}).get('logintoken'))
            else:row['passed']=any(page.get('title')==title for page in data.get('query',{}).get('pages',[]))
            row['passed']=row['passed'] and int(status)==200 and app_status==0
            safe=re.sub(r'(?im)^.*(?:token|password|cookie|authorization|session).*$','[REDACTED]',stderr.decode('utf8','replace'))
            (out/(name+'-stderr-redacted.log')).write_text(safe,encoding='utf8')
        except Exception as error:row.update({'errorType':type(error).__name__})
        row['seconds']=round(time.monotonic()-started,3);probes.append(row)
        (out/'progress.json').write_text(json.dumps(probes,indent=2),encoding='utf8')
    report={'kind':'persistent-real-vendor-FastCGI-diagnostic','pid':service['pid'],'port':service['port'],'readOnly':True,'tokenOrCookieValuesStored':False,'activeHttpHostChanged':False,'databaseAndConfigPreserved':True,'elapsedSinceBackendStart':round(time.time()-service['startedAt'],3),'probes':probes,'passed':all(probe['passed'] for probe in probes)}
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8');print(json.dumps(report))

if __name__=='__main__':main()
