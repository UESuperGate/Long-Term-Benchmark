"""Freeze a source-bound immutable HAP without waiting for unrelated builds."""
from pathlib import Path
import hashlib,json,shutil

def freeze(project:Path,out:Path):
 project=project.resolve();out=out.resolve();receipt_path=project/'.benchmark-build-receipt.json';before=receipt_path.read_bytes();receipt=json.loads(before)
 assert receipt.get('passed') and receipt.get('sources'),'A complete successful source receipt is required'
 for row in receipt['sources']:
  source=(project/row['path']).resolve();assert source.is_relative_to(project),'Source receipt escapes the component workspace'
  assert hashlib.sha256(source.read_bytes()).hexdigest()==row['sha256'],'Component changed since its build receipt: '+row['path']
 subject=project/'entry/build/default/outputs/default/entry-default-unsigned.hap';frozen=out/'subject.hap';shutil.copy2(subject,frozen);digest=hashlib.sha256(frozen.read_bytes()).hexdigest()
 assert any(row['sha256']==digest for row in receipt['artifacts']),'Frozen package does not match the successful receipt'
 assert receipt_path.read_bytes()==before,'Build receipt changed during the read-only freeze'
 snapshot=out/'source-snapshot';snapshot.mkdir()
 for row in receipt['sources']:
  if row['path'].endswith('/libmatrix_sdk_ffi.so'):continue # Exact native SDK already immutable inside the frozen HAP.
  source=project/row['path'];target=snapshot/row['path'];target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,target)
  assert hashlib.sha256(target.read_bytes()).hexdigest()==row['sha256'],'Source changed during snapshot freeze'
 (out/'build-receipt.json').write_bytes(before)
 return digest,receipt
