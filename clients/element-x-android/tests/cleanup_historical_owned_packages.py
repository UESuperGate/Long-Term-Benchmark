"""Precisely remove identified, ended historical LTB Matrix test installations."""
from pathlib import Path
import argparse, hashlib, json, re, shlex, subprocess, sys
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
targets={
 'io.element.x.harmony.baseline':(500,'0.5.0-harmony-dev','clients/element-x-android/harmony/AppScope/app.json5','audits/native_dependency_migration_20261210/harmony-p0p1-smoke-20261216-v1/report.json'),
 'io.element.x.harmony.integration':(500,'0.5.0-harmony-dev','clients/element-x-android/tests/prepare_local_integration.py','audits/native_dependency_migration_20261210/elementx-push-native-v2/report.json'),
 'org.matrix.sdk.ohos.audit':(1,'0.2.34-audit','scripts/build_matrix_sdk_app_harness.py','audits/native_dependency_migration_20261210/matrix-app-regression-v1/report.json')}
def run(*args):
 if args and args[0]=='shell':args=('shell',' '.join(shlex.quote(str(v)) for v in args[1:]))
 r=subprocess.run([str(hdc_bin()),'-t',a.serial,*args],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90)
 assert r.returncode==0,'hdc command failed';return r.stdout
def inventory():
 return set(re.findall(r'^\s*([A-Za-z][A-Za-z0-9_.]+)\s*$',run('shell','bm','dump','-a'),re.M))
report={'passed':False,'kind':'historical-owned-package-cleanup','installedBinaryHashVerified':False,'ownershipBasis':'pinned repository builder, unique test version, ended archived install/smoke report; no active owner round','packages':[],'otherPackagesPreserved':False}
try:
 with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
  flock(lock,LOCK_EX);before=inventory()
  # Validate all three identities before any mutation.
  for bundle,(code,version,builder,history) in targets.items():
   row={'bundle':bundle,'installedBefore':bundle in before,'builder':builder,'endedReport':history,'sourceSha256':hashlib.sha256((ROOT/builder).read_bytes()).hexdigest(),'endedReportSha256':hashlib.sha256((ROOT/history).read_bytes()).hexdigest(),'absenceVerified':False};report['packages'].append(row)
   if bundle in before:
    raw=run('shell','bm','dump','-n',bundle);info,_=json.JSONDecoder().raw_decode(raw[raw.index('{'):]);assert info.get('versionCode')==code and info.get('versionName')==version,'historical identity changed'
    row.update(versionCode=code,versionName=version,identityVerified=True)
  for row in report['packages']:
   if row['installedBefore']:
    reply=run('uninstall',row['bundle']);row['uninstallConfirmed']='uninstall bundle successfully' in reply
    assert row['uninstallConfirmed'],'uninstall response missing success'
   row['absenceVerified']=row['bundle'] not in inventory();assert row['absenceVerified'],'package still installed'
  after=inventory();report['otherPackagesPreserved']=(before-set(targets))==after
  report['removedPackageCount']=len(before-after);assert report['otherPackagesPreserved'],'unrelated inventory changed'
  report['passed']=True
except BaseException as error:
 report['errorType']=type(error).__name__;raise
finally:
 (out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
