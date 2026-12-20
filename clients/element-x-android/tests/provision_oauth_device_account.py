"""Create one owned disposable real Matrix account; keep credentials private."""
from pathlib import Path
import argparse,hashlib,json,secrets,subprocess,urllib.parse
ROOT=Path(__file__).resolve().parents[3]
def provision(runtime=None,origin='https://127.0.0.1:18786'):
 runtime=(runtime or ROOT/'work/elementx-oauth-runtime-private').resolve();assert runtime.is_relative_to((ROOT/'work').resolve()) and runtime.name.startswith('elementx-oauth-') and runtime.name.endswith('-private')
 parsed=urllib.parse.urlsplit(origin);assert parsed.scheme in ['http','https'] and parsed.hostname=='127.0.0.1' and parsed.port and not parsed.path and not parsed.query and not parsed.fragment and parsed.username is None and parsed.password is None
 runtime.mkdir(exist_ok=True);(runtime/'.gitignore').write_text('*\n');path=runtime/'device-account.json'
 if path.exists():
  prior=json.loads(path.read_text());assert prior.get('owned') and prior.get('deactivated'),'Previous owned account must be deactivated before replacing its fixture'
 username='ltboauthdevice'+secrets.token_hex(6);password=secrets.token_urlsafe(32);passwordfile=runtime/'account-password';passwordfile.write_text(password,encoding='utf8')
 # Persist recovery credentials before invoking registration: a timeout can
 # happen after the owned backend created the account. Never lose the only
 # credentials needed to deactivate that ambiguous registration afterwards.
 account={'owned':True,'username':username,'password':password,'backend':'http://127.0.0.1:18769','origin':origin,'registrationState':'pending'}
 path.write_text(json.dumps(account),encoding='utf8')
 try:
  result=subprocess.run([str(ROOT/'audits/native_dependency_migration_20261210/matrix-services-build-v1/create-account.exe'),'-config',str(ROOT/'_sources/integration-services/private/matrix-dendrite.yaml'),'-url','http://127.0.0.1:18769','-username',username,'-passwordfile',str(passwordfile)],capture_output=True,timeout=60)
  assert result.returncode==0,'Owned fixture account registration failed'
  account['registrationState']='registered';path.write_text(json.dumps(account),encoding='utf8')
 finally:passwordfile.unlink(missing_ok=True)
 return {'registered':True,'identitySha256':hashlib.sha256(username.encode()).hexdigest(),'credentialsPrivate':True}
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--runtime',type=Path);p.add_argument('--origin',default='https://127.0.0.1:18786');a=p.parse_args();print(json.dumps(provision(a.runtime,a.origin)))
