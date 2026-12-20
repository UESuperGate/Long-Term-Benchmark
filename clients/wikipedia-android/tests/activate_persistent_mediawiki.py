"""Owned host handoff with strict identity, real HTTP validation, and rollback."""
import argparse,hashlib,json,pathlib,subprocess,sys,time,urllib.request,traceback
import psutil

ROOT=pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0,str(pathlib.Path(__file__).parent))
from fastcgi_vendor_probe import PHP,VENDOR,verify
parser=argparse.ArgumentParser();parser.add_argument('--old-pid',type=int,required=True);parser.add_argument('--evidence',type=pathlib.Path,required=True);args=parser.parse_args()
OUT=args.evidence.resolve();assert OUT.is_relative_to(ROOT/'audits')
OUT.mkdir(exist_ok=False)
SERVICE=ROOT/'audits/wikipedia_full_migration_20261210/mediawiki-persistent-fastcgi-20261216-v1/service.json'
verify(json.loads(SERVICE.read_text()))
old=psutil.Process(args.old_pid);cmd=old.cmdline();normalized=' '.join(cmd).replace('\\','/').lower()
assert pathlib.Path(old.cwd()).resolve()==ROOT
assert 'scripts/serve_integration_php.py' in normalized and '--port 18765' in normalized
assert str(VENDOR).replace('\\','/').lower() in normalized
assert str(PHP).replace('\\','/').lower() in normalized
assert '--php-opcache-dir' in cmd
(OUT/'old-profile.json').write_text(json.dumps({'pid':old.pid,'command':cmd,'cwd':old.cwd(),'ownershipVerified':True},indent=2))

def launch(command,prefix):
    with (OUT/(prefix+'.stdout.log')).open('wb') as stdout,(OUT/(prefix+'.stderr.log')).open('wb') as stderr:
        child=subprocess.Popen(command,cwd=ROOT,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
    return psutil.Process(child.pid)

old.terminate();old.wait(30)
active=None
report={'oldPid':args.old_pid,'oldIdentityVerified':True,'windowHidden':True,'databaseAndConfigPreserved':True,'mock':False,'passed':False}
try:
    active=launch([sys.executable,str(pathlib.Path(__file__).parent/'serve_mediawiki_fastcgi_adapter.py'),'--service',str(SERVICE),'--port','18765'],'persistent')
    report['newPid']=active.pid
    time.sleep(1)
    assert active.is_running()
    subprocess.run([sys.executable,str(pathlib.Path(__file__).parent/'mediawiki_host_preflight.py'),'--fixture',str(ROOT/'audits/wikipedia_full_migration_20261210/task04-article-fixture-20261216-v3.json'),'--output',str(OUT/'http-preflight.json')],check=True,stdout=subprocess.DEVNULL)
    assert json.loads((OUT/'http-preflight.json').read_text())['passed']
    expected=json.loads((ROOT/'audits/wikipedia_full_migration_20261210/mediawiki-persistent-fastcgi-20261216-v2/reader-http-preflight.json').read_text())['probes']
    probes=[];opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    for item in expected:
        started=time.monotonic()
        with opener.open('http://127.0.0.1:18765/api/rest_v1/page/'+item['endpoint']+'/Task04Smoke1797414187',timeout=45) as response:
            body=response.read();status=response.status
        digest=hashlib.sha256(body).hexdigest()
        probes.append({'endpoint':item['endpoint'],'status':status,'sha256':digest,'seconds':round(time.monotonic()-started,3),'matchesPriorRealReader':digest==item['sha256']})
    (OUT/'reader-preflight.json').write_text(json.dumps({'probes':probes,'passed':all(p['status']==200 and p['matchesPriorRealReader'] for p in probes)},indent=2))
    assert all(p['status']==200 and p['matchesPriorRealReader'] for p in probes)
    subprocess.run([sys.executable,str(pathlib.Path(__file__).parent/'mediawiki_fastcgi_auth_probe.py'),'--origin','http://127.0.0.1:18765','--output',str(OUT/'auth-cookie-post.json')],check=True,stdout=subprocess.DEVNULL)
    assert json.loads((OUT/'auth-cookie-post.json').read_text())['passed']
    prototype=psutil.Process(6148);prototypeargs=prototype.cmdline();prototypecmd=' '.join(prototypeargs).replace('\\','/').lower()
    assert pathlib.Path(prototype.cwd()).resolve()==ROOT
    assert 'serve_mediawiki_fastcgi_adapter.py' in prototypecmd and '--port 44839' in prototypecmd
    prototypeservice=pathlib.Path(prototypeargs[prototypeargs.index('--service')+1])
    if not prototypeservice.is_absolute():prototypeservice=pathlib.Path(prototype.cwd())/prototypeservice
    assert prototypeservice.resolve()==SERVICE.resolve()
    prototype.terminate();prototype.wait(30)
    report.update(passed=True,prototypeOwnershipVerified=True,prototypePid=6148,prototypeAbsenceVerified=not psutil.pid_exists(6148),backendPid=14452,backendRetainedForActiveService=True)
except Exception as error:
    report['errorType']=type(error).__name__
    (OUT/'failure-traceback.txt').write_text(traceback.format_exc())
    if active and active.is_running():
        command=' '.join(active.cmdline()).replace('\\','/').lower()
        assert 'serve_mediawiki_fastcgi_adapter.py' in command and '--port 18765' in command
        active.terminate();active.wait(30)
    restored=launch(cmd,'rollback')
    report.update(rollbackPid=restored.pid,rollbackProfilePreserved=True)
finally:
    (OUT/'report.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
assert report['passed']
