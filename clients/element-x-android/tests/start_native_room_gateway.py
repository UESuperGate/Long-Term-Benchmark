"""Start/restart only the owned, idle local real-room fixture."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess,sys,time
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--restart',action='store_true');p.add_argument('--fixture-dir',type=Path);a=p.parse_args()
runtime=ROOT/'work/elementx-oauth-rooms18886-runtime-private';runtime.mkdir(exist_ok=True);(runtime/'.gitignore').write_text('*\n')
gateway=ROOT/'clients/element-x-android/tests/fixtures/oauth_gateway.py'
if a.fixture_dir:
 candidate=a.fixture_dir.resolve();assert candidate.is_relative_to((ROOT/'work').resolve()) and candidate.parent.name.startswith('elementx-oauth-revocation-observed-service-')
 manifest=json.loads((candidate.parent/'source-manifest.json').read_text());assert manifest['frozen'] is True
 for name,digest in manifest['files'].items():assert (candidate/name).is_file() and hashlib.sha256((candidate/name).read_bytes()).hexdigest()==digest
 gateway=candidate/'oauth_gateway.py'
account_paths=[runtime/'device-account.json',ROOT/'work/elementx-oauth-original-android-private/device-account.json']
for prefix in ['elementx-oauth-memberpeer-*-private','elementx-oauth-presencepeer-*-private']:account_paths.extend((ROOT/'work').glob(prefix+'/device-account.json'))
for account_path in account_paths:
 if account_path.exists():
  account=json.loads(account_path.read_text());assert account.get('owned') and account.get('deactivated'),'Active SDK account protects this runtime'
if (runtime/'pid.txt').exists():
 old_pid=int((runtime/'pid.txt').read_text())
 if psutil.pid_exists(old_pid):
  assert a.restart,'Existing service requires explicit owned restart'
  process=psutil.Process(old_pid);cmd=process.cmdline()
  sources=[Path(value).resolve() for value in cmd if value.replace('\\','/').endswith('/oauth_gateway.py')];assert len(sources)==1
  canonical=(ROOT/'clients/element-x-android/tests/fixtures/oauth_gateway.py').resolve()
  if sources[0]!=canonical:
   assert sources[0].is_relative_to((ROOT/'work').resolve()) and sources[0].parent.parent.name.startswith('elementx-oauth-revocation-observed-service-')
   old_manifest=json.loads((sources[0].parent.parent/'source-manifest.json').read_text());assert hashlib.sha256(sources[0].read_bytes()).hexdigest()==old_manifest['files']['oauth_gateway.py']
  assert '--port' in cmd and cmd[cmd.index('--port')+1]=='18886' and '--enable-native-rooms' in cmd
  assert all(child.name().lower()=='conhost.exe' and child.ppid()==process.pid for child in process.children(recursive=True))
  process.terminate();process.wait(timeout=10)
 for name in ['server.stdout.jsonl','server.stderr.log']:
  source=runtime/name
  if source.exists():shutil.copy2(source,runtime/(str(time.time_ns())+'-'+name))
tls=runtime/'revocation-tls';paths=[tls/'root.pem',tls/'server.pem',tls/'server.key']
if any(path.exists() for path in paths):assert all(path.exists() for path in paths),'Preserve the existing partial TLS fixture for inspection'
else:
 sys.path.insert(0,str(gateway.parent));from local_tls import create
 create(tls)
args=[sys.executable,'-u',str(gateway),'--database',str(runtime/'oauth.sqlite'),'--origin','http://127.0.0.1:18886','--port','18886','--backend','http://127.0.0.1:18769','--enable-qr','--enable-native-rooms','--loopback-http','--revocation-port','18887','--revocation-cert',str(tls/'server.pem'),'--revocation-key',str(tls/'server.key'),'--revocation-audit',str(runtime/'revocation-observations.jsonl')]
with (runtime/'server.stdout.jsonl').open('w',encoding='utf8') as output,(runtime/'server.stderr.log').open('w',encoding='utf8') as errors:
 process=subprocess.Popen(args,cwd=ROOT,stdout=output,stderr=errors,creationflags=subprocess.CREATE_NO_WINDOW if os.name=='nt' else 0)
(runtime/'pid.txt').write_text(str(process.pid),encoding='ascii')
startup=None
for attempt in range(50):
 assert process.poll() is None,'Owned room service failed to start; private stderr preserved'
 lines=(runtime/'server.stdout.jsonl').read_text(encoding='utf8').splitlines()
 if lines:
  startup=json.loads(lines[0]);break
 time.sleep(.1)
assert startup and startup['nativeSyncScope']=='controlled_real_matrix_rooms'
assert startup.get('revocationOrigin')=='https://127.0.0.1:18887' and startup.get('revocationTlsTransportClaim') is True
(runtime/'revocation-root-receipt.json').write_text(json.dumps({'rootPemSha256':hashlib.sha256((tls/'root.pem').read_bytes()).hexdigest(),'serverPemSha256':hashlib.sha256((tls/'server.pem').read_bytes()).hexdigest(),'revocationOrigin':startup['revocationOrigin'],'gatewaySourceSha256':startup['sourceSha256']},indent=2)+'\n',encoding='utf8')
assert startup['sourceSha256']==hashlib.sha256(gateway.read_bytes()).hexdigest()
assert startup['nativeSyncAdapterSha256']==hashlib.sha256(gateway.with_name('native_room_sync.py').read_bytes()).hexdigest()
assert startup['nativeSyncBaseAdapterSha256']==hashlib.sha256(gateway.with_name('empty_native_sync.py').read_bytes()).hexdigest()
assert startup['nativeProfilesAdapterSha256']==hashlib.sha256(gateway.with_name('native_profiles.py').read_bytes()).hexdigest()
assert startup['revocationAuditEnabled'] is True and startup['revocationAuditAdapterSha256']==hashlib.sha256(gateway.with_name('revocation_audit.py').read_bytes()).hexdigest()
print(json.dumps({'ownedRoomServicePid':process.pid,'nativeAdapterSha256':startup['nativeSyncAdapterSha256'],'scope':startup['nativeSyncScope']}))
