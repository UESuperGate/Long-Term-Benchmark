"""Normally restart the existing, idle Matrix fixtures without resetting data."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,socket,subprocess,sys,time,urllib.request,urllib.parse,yaml
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--minimum-mib',type=int,default=2560);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
private=ROOT/'work/elementx-services-recovery-private';private.mkdir(exist_ok=True);(private/'.gitignore').write_text('*\n');private=private/('run-'+str(time.time_ns()));private.mkdir()
data=(ROOT/'_sources/integration-services/matrix-postgres-data').resolve();config=(ROOT/'_sources/integration-services/private/matrix-dendrite.yaml').resolve();assert data.is_relative_to(ROOT/'_sources/integration-services') and (data/'PG_VERSION').read_text().strip()=='17'
pg=ROOT.parent/'.tools/postgresql-17.12-4/pgsql/bin';binary=ROOT/'audits/native_dependency_migration_20261210/matrix-services-build-v1/dendrite.exe'
report={'passed':False,'kind':'owned-matrix-existing-data-service-recovery','dataReinitialized':False,'configurationModified':False,'deviceOperationStarted':False,'otherServiceOperationStarted':False}
def listening(port):return [value for value in psutil.net_connections(kind='tcp') if value.status==psutil.CONN_LISTEN and value.laddr.port==port]
def execute(args,name,timeout=65):
 # PostgreSQL background processes can inherit pipe handles after pg_ctl exits.
 # Files keep that intentional daemon lifetime from blocking communicate().
 with (private/(name+'.stdout')).open('wb') as stdout,(private/(name+'.stderr')).open('wb') as stderr:
  result=subprocess.run(list(map(str,args)),stdout=stdout,stderr=stderr,timeout=timeout,creationflags=subprocess.CREATE_NO_WINDOW if os.name=='nt' else 0)
 return result.returncode
def ready_backend():
 try:
  with urllib.request.build_opener(urllib.request.ProxyHandler({})).open('http://127.0.0.1:18769/_matrix/client/versions',timeout=3) as response:return response.status==200
 except Exception:return False
def owned_listener(port,executable,fragment=None):
 rows=listening(port)
 if not rows:return False
 for row in rows:
  process=psutil.Process(row.pid);assert Path(process.exe()).resolve()==executable.resolve(),'Existing port owner protected'
  if fragment:assert str(fragment).casefold().replace('\\','/') in ' '.join(process.cmdline()).casefold().replace('\\','/'),'Existing configuration protected'
 return True
try:
 report['availableMiBBeforeStart']=psutil.virtual_memory().available//1048576
 if report['availableMiBBeforeStart']<a.minimum_mib:
  report['deferred']=True;report['minimumAvailableMiB']=a.minimum_mib
 else:
  with lock_path('ltb-elementx-owned-matrix-services').open('a+') as lock:
   flock(lock,LOCK_EX);assert psutil.virtual_memory().available//1048576>=a.minimum_mib
   for runtime in ['elementx-oauth-rooms18886-runtime-private','elementx-oauth-original-android-private']:
    path=ROOT/'work'/runtime/'device-account.json'
    if path.exists():account=json.loads(path.read_text());assert account.get('owned') and account.get('deactivated'),'Active Matrix SDK account protects service lifecycle'
   cfg=yaml.safe_load(config.read_text());connection=urllib.parse.urlsplit(cfg['global']['database']['connection_string']);assert connection.hostname=='127.0.0.1' and connection.port==18768 and cfg['global']['disable_federation'] is True
   before=hashlib.sha256(config.read_bytes()).hexdigest();report['privateConfigurationSha256']=before
   built=json.loads((binary.parent/'report.json').read_text());expected=next(row['sha256'] for row in built['artifacts'] if Path(row['path']).name=='dendrite.exe');assert hashlib.file_digest(binary.open('rb'),'sha256').hexdigest()==expected;report['backendBinarySha256']=expected
   if not owned_listener(18768,pg/'postgres.exe',data):
    report['postgresStartExitCode']=execute([pg/'pg_ctl.exe','start','-D',data,'-l',private/'postgres.log','-w','-t','60'],'postgres-start');assert report['postgresStartExitCode']==0
   report['postgresReadyExitCode']=execute([pg/'pg_isready.exe','-h','127.0.0.1','-p','18768','-t','10'],'postgres-ready',15);assert report['postgresReadyExitCode']==0;assert owned_listener(18768,pg/'postgres.exe',data)
   if not owned_listener(18769,binary,config):
    env=os.environ.copy();env['GOMAXPROCS']='1'
    with (private/'dendrite.stdout').open('wb') as stdout,(private/'dendrite.stderr').open('wb') as stderr:process=subprocess.Popen([str(binary),'-config',str(config),'-http-bind-address','127.0.0.1:18769'],cwd=ROOT,env=env,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW if os.name=='nt' else 0)
    owner=psutil.Process(process.pid);owner.cpu_affinity([2 if 2 in owner.cpu_affinity() else owner.cpu_affinity()[-1]])
    if os.name=='nt':owner.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
    report['startedBackendPid']=process.pid
    deadline=time.monotonic()+60
    while time.monotonic()<deadline and not ready_backend():assert process.poll() is None,'Owned backend exited; private diagnostics retained';time.sleep(.25)
   assert ready_backend() and owned_listener(18769,binary,config);report['actualBackendReady']=True
   report['gatewayStartExitCode']=execute([sys.executable,ROOT/'clients/element-x-android/tests/start_native_room_gateway.py','--restart'],'gateway-start',30);assert report['gatewayStartExitCode']==0
   opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
   with opener.open('http://127.0.0.1:18886/_matrix/client/versions',timeout=10) as response:versions=json.load(response);assert response.status==200
   assert versions.get('unstable_features',{}).get('org.matrix.simplified_msc3575') is True and versions['unstable_features'].get('org.matrix.msc4262') is True
   report['actualGatewayAndProfilesReady']=True;assert hashlib.sha256(config.read_bytes()).hexdigest()==before;report['passed']=True
except BaseException as error:report['errorType']=type(error).__name__
finally:(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
raise SystemExit(0 if report['passed'] or report.get('deferred') else 1)
