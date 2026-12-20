"""Differential actual AS handler tests: observations never change outcomes."""
from pathlib import Path
import argparse,hashlib,importlib.util,json,secrets,sys,time,types,urllib.parse
from contextlib import contextmanager
ROOT=Path(__file__).resolve().parents[3];fixtures=Path(__file__).parent/'fixtures';sys.path.insert(0,str(fixtures))
from revocation_audit import RevocationAudit
p=argparse.ArgumentParser();p.add_argument('--baseline',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
def load(name,path):
 spec=importlib.util.spec_from_file_location(name,path);module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module
baseline=load('revocation_baseline',a.baseline);observed=load('revocation_observed',fixtures/'oauth_gateway.py')
cases=['access_200','access_401','access_500','connection_reset','backend_value_error','backend_key_error','unknown_token','wrong_client','unknown_client','missing_client','refresh_200','consume_value_error','wrong_client_missing_backend_token','audit_write_error']
report={'passed':False,'kind':'actual-revocation-handler-observability-differential-host','realBackendRequestPerformed':False,'sdkPass':False,'devicePass':False,'functionalFixClaim':False,'cases':[]}
@contextmanager
def owned_runtime():
 path=ROOT/'work'/('elementx-oauth-revocation-host-'+secrets.token_hex(10)+'-private');path.mkdir()
 try:yield path
 finally:
  assert path.resolve().is_relative_to((ROOT/'work').resolve()) and not path.is_symlink()
  for child in path.iterdir():
   assert child.is_file() and child.suffix in ['.sqlite','.jsonl'],'Unexpected host fixture preserved'
   child.unlink()
  path.rmdir()
temporary=None
try:
 with owned_runtime() as folder:
  temporary=Path(folder).resolve();assert temporary.is_relative_to((ROOT/'work').resolve())
  for case in cases:
   nonce=secrets.token_hex(10);client='client-canary-'+nonce;token='access-canary-'+nonce;refresh='refresh-canary-'+nonce;other='other-client-canary-'+nonce;outcomes=[];trace=[]
   for name,module in [('baseline',baseline),('observed',observed)]:
    db=temporary/(case+'-'+name+'.sqlite');state=module.State(db);state.put('clients',client,{'redirect_uris':['test://owned']});state.put('clients',other,{'redirect_uris':['test://owned']})
    data={'client_id':client,'access_token':token,'expires':time.time()+1000};bucket='refresh' if case=='refresh_200' else 'access';key=refresh if bucket=='refresh' else hashlib.sha256(token.encode()).hexdigest()
    if case=='wrong_client_missing_backend_token':data.pop('access_token')
    state.put(bucket,key,data)
    if case=='consume_value_error':
     def broken_consume(*args,**kwargs):raise ValueError('Synthetic state decoder failure')
     state.consume=broken_consume
    class Backend:
     def __init__(self):self.calls=[]
     def request(self,method,path,body,headers):
      assert method=='POST' and path=='/_matrix/client/v3/logout' and body==b'{}';assert headers['Authorization']=='Bearer '+token;self.calls.append(method)
      if case=='connection_reset':raise ConnectionResetError('Do not log '+token)
      if case=='backend_value_error':raise ValueError('Do not log '+token)
      if case=='backend_key_error':raise KeyError(token)
      return (500 if case=='access_500' else 401 if case=='access_401' else 200),{},b'{}'
    backend=Backend();audit=RevocationAudit(temporary/(case+'.jsonl')) if name=='observed' else None
    if name=='observed' and case=='audit_write_error':audit.path=temporary
    authority=module.Authority(state,backend,'http://127.0.0.1:1',**({'revocation_audit':audit} if audit else {}))
    form={'client_id':other if case.startswith('wrong_client') else client,'token':refresh if bucket=='refresh' else token}
    if case=='unknown_token':form['token']='unknown-token-canary-'+nonce
    if case=='unknown_client':form['client_id']='unknown-client-canary-'+nonce
    if case=='missing_client':form.pop('client_id')
    handler=object.__new__(module.Handler);handler.path='/oauth/revoke';handler.command='POST';handler.server=types.SimpleNamespace(authority=authority);handler.body=lambda:urllib.parse.urlencode(form).encode();responses=[];handler.json=lambda body,status=200,headers=None:responses.append((status,body))
    handler.dispatch();assert len(responses)==1
    try:state.raw(bucket,key);remains=True
    except module.ProtocolError:remains=False
    outcomes.append((responses[0],len(backend.calls),remains))
    if audit and case!='audit_write_error':
     raw=audit.path.read_text();assert all(secret not in raw for secret in [client,token,refresh,other,nonce]);trace=[json.loads(line) for line in raw.splitlines()]
    if audit and case=='audit_write_error':assert audit.write_failures>0
   assert outcomes[0]==outcomes[1],case
   status=outcomes[1][0][0];expected=502 if case in ['access_500','connection_reset','backend_value_error','backend_key_error','consume_value_error'] else 200;assert status==expected,case
   if case=='access_500':assert any(row['stage']=='backend_response' and row['status']==500 for row in trace)
   if case in ['connection_reset','backend_value_error','backend_key_error']:assert any(row['stage']=='unexpected_error' and row['phase']=='backend_logout' and row['exceptionType'] in ['ConnectionResetError','ValueError','KeyError'] for row in trace)
   if case=='consume_value_error':assert any(row['stage']=='unexpected_error' and row['phase']=='state_consume' for row in trace)
   if case.startswith('wrong_client') or case in ['unknown_token','unknown_client','missing_client']:assert outcomes[1][1]==0 and outcomes[1][2]
   report['cases'].append({'name':case,'passed':True,'asStatus':status,'actualBackendCalls':outcomes[1][1],'tokenStateRetained':outcomes[1][2],'baselineAndObservedOutcomesIdentical':True,'trace':trace})
  report.update(passed=True,rawCanarySecretsNeverLogged=True,auditWriteFailureDoesNotChangeProtocol=True)
finally:
 report['temporaryHostRuntimeAbsent']=temporary is not None and not temporary.exists();report['baselineSha256']=hashlib.sha256(a.baseline.read_bytes()).hexdigest();report['observedGatewaySha256']=hashlib.sha256((fixtures/'oauth_gateway.py').read_bytes()).hexdigest();report['auditModuleSha256']=hashlib.sha256((fixtures/'revocation_audit.py').read_bytes()).hexdigest()
 for source,destination in [(Path(__file__),'runner.py'),(a.baseline,'baseline-gateway.py'),(fixtures/'oauth_gateway.py','observed-gateway.py'),(fixtures/'revocation_audit.py','revocation_audit.py')]: (out/destination).write_bytes(source.read_bytes())
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({key:report.get(key) for key in ['passed','rawCanarySecretsNeverLogged','auditWriteFailureDoesNotChangeProtocol','temporaryHostRuntimeAbsent','observedGatewaySha256','auditModuleSha256']}))
