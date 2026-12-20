"""Keep private recovery metadata when owned registration completion is unknown."""
from pathlib import Path
import argparse,hashlib,json,secrets,subprocess
from unittest.mock import patch
import provision_oauth_device_account as production

p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'syntheticRegistrationProcess':True,'backendRequestPerformed':False,'sdkPass':False,'devicePass':False}
created=[]
try:
 for state in ['success','nonzero','timeout']:
  runtime=production.ROOT/'work'/('elementx-oauth-registration-host-'+secrets.token_hex(8)+'-private');created.append(runtime)
  outcome=subprocess.TimeoutExpired('owned-registration',60) if state=='timeout' else subprocess.CompletedProcess([],0 if state=='success' else 1)
  with patch.object(production.subprocess,'run',side_effect=outcome if isinstance(outcome,Exception) else None,return_value=outcome) as run:
   try:
    result=production.provision(runtime,'http://127.0.0.1:18886')
    assert state=='success' and result['registered']
   except (AssertionError,subprocess.TimeoutExpired):
    assert state!='success'
   assert run.call_count==1
  account=json.loads((runtime/'device-account.json').read_text())
  assert account['owned'] and account['username'] and account['password']
  assert account['registrationState']==('registered' if state=='success' else 'pending')
  assert not (runtime/'account-password').exists()
  with patch.object(production.subprocess,'run') as run:
   try:production.provision(runtime,'http://127.0.0.1:18886')
   except AssertionError:pass
   else:raise AssertionError('Live or ambiguous account metadata was overwritten')
   run.assert_not_called()
 report.update(passed=True,cases=6,privateRecoveryPreservedOnFailureAndTimeout=True,unresolvedFixtureNeverOverwritten=True)
finally:
 for runtime in created:
  for name in ['device-account.json','account-password','.gitignore']:(runtime/name).unlink(missing_ok=True)
  runtime.rmdir()
 report['hostTemporaryFixturesAbsent']=all(not value.exists() for value in created)
 source=Path(production.__file__);report['productionSourceSha256']=hashlib.sha256(source.read_bytes()).hexdigest()
 (out/'production-source.py').write_bytes(source.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes())
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
