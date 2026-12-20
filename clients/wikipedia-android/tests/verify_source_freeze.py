"""Verify every frozen source input without modifying the candidate."""
import argparse,hashlib,json
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();project=a.project.resolve();freeze_path=project/'source-freeze.json';freeze=json.loads(freeze_path.read_text(encoding='utf8'));report={'passed':False,'project':str(project),'freezeSha256':hashlib.sha256(freeze_path.read_bytes()).hexdigest(),'sourceFiles':len(freeze['allInputSha256']),'mutatedInputs':[]}
try:
 for name,digest in freeze['allInputSha256'].items():
  path=(project/name).resolve();assert path.is_relative_to(project),name
  if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest()!=digest:report['mutatedInputs'].append(name)
 report['passed']=not report['mutatedInputs'];assert report['passed'],'Frozen source input mismatch'
finally:
 a.output.parent.mkdir(exist_ok=True,parents=True);a.output.write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps({'passed':report['passed'],'sourceFiles':report['sourceFiles']}))
