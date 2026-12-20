"""Private revocation observations: status/classification and SHA-256 only."""
import hashlib,json,secrets,threading,time
from pathlib import Path

class RevocationAudit:
 def __init__(self,path=None):
  self.path=Path(path) if path is not None else None;self.lock=threading.Lock();self.write_failures=0
  if self.path is not None:
   self.path.parent.mkdir(parents=True,exist_ok=True)
   with self.path.open('a',encoding='utf8'):pass
 def begin(self,client,token):
  operation=secrets.token_hex(8);self.emit(operation,'begin',client=client,token=token);return operation
 def emit(self,operation,stage,*,client=None,token=None,backend_token=None,bucket=None,status=None,exception=None,phase=None,outcome=None):
  if self.path is None:return
  row={'time':time.time(),'operation':operation,'stage':stage}
  for name,value in [('clientIdSha256',client),('presentedTokenSha256',token),('backendAccessTokenSha256',backend_token)]:
   if isinstance(value,str):row[name]=hashlib.sha256(value.encode()).hexdigest()
   elif value is not None:row[name+'InputType']=type(value).__name__
  if bucket is not None:assert bucket in ['access','refresh'];row['resolvedBucket']=bucket
  if status is not None:assert isinstance(status,int) and 100<=status<=599;row['status']=status
  if exception is not None:row['exceptionType']=type(exception).__name__
  if phase is not None:row['phase']=phase
  if outcome is not None:row['outcome']=outcome
  try:
   with self.lock:
    with self.path.open('a',encoding='utf8') as stream:stream.write(json.dumps(row,separators=(',',':'))+'\n')
  except OSError:
   # Observability must not turn an actual backend result into a different
   # protocol result. Missing trace stages remain detectable by the auditor.
   with self.lock:self.write_failures+=1
