"""Restore only the proven absent Wikipedia FastCGI backend and HTTP facade."""
import argparse,hashlib,json,os,socket,subprocess,sys,time,urllib.parse,urllib.request
from pathlib import Path
import psutil
from fastcgi_vendor_probe import ROOT,PHP,VENDOR,verify

p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
out=a.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
old_path=ROOT/'audits/wikipedia_full_migration_20261210/mediawiki-persistent-fastcgi-20261216-v1/service.json'
old=json.loads(old_path.read_text(encoding='utf8'));assert Path(old['root']).resolve()==VENDOR.resolve() and Path(old['php']).resolve()==PHP.resolve() and old['port']==53561
assert VENDOR.is_dir() and PHP.is_file() and (VENDOR/'LocalSettings.php').is_file()
cache=ROOT/'work/wikipedia-mediawiki-opcache-cache-20261216';assert cache.is_dir()
backend=None;facade=None;service=None
config_hash=hashlib.sha256((VENDOR/'LocalSettings.php').read_bytes()).hexdigest()
report={'passed':False,'mock':False,'databaseOrConfigurationModifiedByRecovery':False,'oldBackendProfileSha256':hashlib.sha256(old_path.read_bytes()).hexdigest(),'oldKnownPids':{},'portsInitiallyAbsent':{},'windowHidden':True,'sourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'localSettingsSha256Before':config_hash,'phpSha256':hashlib.sha256(PHP.read_bytes()).hexdigest()}
(out/'test-source.py').write_bytes(Path(__file__).read_bytes())
def listening(port):
    with socket.socket() as c:c.settimeout(.3);return c.connect_ex(('127.0.0.1',port))==0

def get(path):
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open('http://127.0.0.1:18765'+path,timeout=45) as response:return response.status,response.read()

try:
    for pid in [15476,14452]:
        report['oldKnownPids'][str(pid)]={'absent':not psutil.pid_exists(pid)}
        assert not psutil.pid_exists(pid),'Old PID has been reused; inspect manually without terminating it'
    for port in [18765,53561]:
        report['portsInitiallyAbsent'][str(port)]=not listening(port);assert not listening(port),'Preserving an existing listener'
    cache_id='ltb-wikipedia-persistent-recovery-'+str(int(time.time()))
    command=[str(PHP),'-c',str(PHP.parent/'php.ini'),'-d','zend_extension='+str(PHP.parent/'ext/php_opcache.dll'),'-d','opcache.enable=1','-d','opcache.file_cache='+cache.as_posix(),'-d','opcache.file_cache_only=0','-d','opcache.cache_id='+cache_id,'-d','opcache.validate_timestamps=1','-d','opcache.revalidate_freq=0','-d','opcache.file_cache_consistency_checks=1','-b','127.0.0.1:53561']
    environment=dict(os.environ,PHP_FCGI_MAX_REQUESTS='10000');environment['PATH']=str(PHP.parent)+os.pathsep+environment.get('PATH','')
    with (out/'backend.stdout.log').open('wb') as stdout,(out/'backend.stderr.log').open('wb') as stderr:
        backend=subprocess.Popen(command,cwd=VENDOR,env=environment,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
    service={'pid':backend.pid,'port':53561,'cacheId':cache_id,'root':str(VENDOR),'php':str(PHP),'testStillRunning':True,'retentionReason':'Active real MediaWiki backend for ongoing full-client regression','activeHttpHostChanged':False,'windowHidden':True,'startedAt':time.time()}
    service_path=out/'service.json';service_path.write_text(json.dumps(service,indent=2),encoding='utf8');verify(service)
    deadline=time.monotonic()+15
    while not listening(53561):assert backend.poll() is None and time.monotonic()<deadline;time.sleep(.1)
    adapter=ROOT/'clients/wikipedia-android/tests/serve_mediawiki_fastcgi_adapter.py'
    command=[sys.executable,str(adapter),'--service',str(service_path),'--port','18765']
    with (out/'facade.stdout.log').open('wb') as stdout,(out/'facade.stderr.log').open('wb') as stderr:
        facade=subprocess.Popen(command,cwd=ROOT,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
    deadline=time.monotonic()+15
    while not listening(18765):assert facade.poll() is None and time.monotonic()<deadline;time.sleep(.1)
    process=psutil.Process(facade.pid);actual=process.cmdline();assert process.cwd().lower()==str(ROOT).lower() and str(adapter) in actual and str(service_path) in actual and actual[-2:]==['--port','18765']
    (out/'facade-profile.json').write_text(json.dumps({'pid':facade.pid,'command':command,'cwd':str(ROOT),'root':str(VENDOR),'backendProfile':str(service_path),'ownershipVerified':True,'windowHidden':True},indent=2),encoding='utf8')
    title='Task04Smoke1797414187';common={'action':'query','prop':'description|pageimages|coordinates|info','inprop':'varianttitles|displaytitle'}
    checks=[]
    for name,params in [('siteinfo',{'action':'query','meta':'siteinfo','siprop':'general'}),('prefix',{**common,'generator':'prefixsearch','gpsnamespace':0,'gpssearch':title,'gpslimit':20}),('fulltext',{**common,'generator':'search','gsrnamespace':0,'gsrsearch':title,'gsrlimit':20}),('login-token',{'action':'query','meta':'tokens','type':'login'})]:
        started=time.monotonic();status,data=get('/w/api.php?'+urllib.parse.urlencode({'format':'json','formatversion':2,**params}));payload=json.loads(data)
        valid=bool(payload.get('query',{}).get('general')) if name=='siteinfo' else bool(payload.get('query',{}).get('tokens',{}).get('logintoken')) if name=='login-token' else any(page.get('title')==title for page in payload.get('query',{}).get('pages',[]))
        checks.append({'name':name,'httpStatus':status,'passed':status==200 and valid,'seconds':round(time.monotonic()-started,3)})
    (out/'http-preflight.json').write_text(json.dumps({'passed':all(row['passed'] for row in checks),'probes':checks,'tokenValuesStored':False},indent=2),encoding='utf8');assert all(row['passed'] for row in checks)
    previous=json.loads((ROOT/'audits/wikipedia_full_migration_20261210/mediawiki-persistent-host-activation-20261216-v2/reader-preflight.json').read_text(encoding='utf8'));reader=[]
    for row in previous['probes']:
        status,data=get('/api/rest_v1/page/'+row['endpoint']+'/'+title);digest=hashlib.sha256(data).hexdigest();reader.append({'endpoint':row['endpoint'],'httpStatus':status,'sha256':digest,'matchesPriorRealReader':digest==row['sha256']})
    (out/'reader-preflight.json').write_text(json.dumps({'passed':all(row['httpStatus']==200 and row['matchesPriorRealReader'] for row in reader),'probes':reader},indent=2),encoding='utf8');assert all(row['httpStatus']==200 and row['matchesPriorRealReader'] for row in reader)
    result=subprocess.run([sys.executable,str(Path(__file__).with_name('mediawiki_fastcgi_auth_probe.py')),'--origin','http://127.0.0.1:18765','--output',str(out/'auth-cookie-post.json')],cwd=ROOT,capture_output=True,text=True,encoding='utf8',timeout=150)
    # The probe stores booleans only; raw process output is not persisted or printed.
    assert result.returncode==0 and json.loads((out/'auth-cookie-post.json').read_text(encoding='utf8'))['passed']
    assert hashlib.sha256((VENDOR/'LocalSettings.php').read_bytes()).hexdigest()==config_hash
    report.update(passed=True,newBackendPid=backend.pid,newFacadePid=facade.pid,backendIdentityVerified=True,facadeIdentityVerified=True,localSettingsSha256After=config_hash,readerHashesMatchPrior=True,realPostCookieLogoutPassed=True,servicesRetainedForOngoingRegression=True)
except BaseException as error:
    report.update(errorType=type(error).__name__,error='Recovery failed; private logs retained')
    for child in [facade,backend]:
        if child is not None:
            try:
                if child.poll() is None:child.terminate();child.wait(timeout=15)
            except Exception:pass
    report['ownFailedStartupChildrenAbsent']=all(child is None or child.poll() is not None for child in [facade,backend])
finally:
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({k:report.get(k) for k in ['passed','newBackendPid','newFacadePid','readerHashesMatchPrior','realPostCookieLogoutPassed','errorType','ownFailedStartupChildrenAbsent']}));raise SystemExit(0 if report['passed'] else 1)
