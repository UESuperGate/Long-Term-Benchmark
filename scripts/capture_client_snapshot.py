"""Archive unchanged client sources and built artifacts from a verified build receipt."""
from pathlib import Path
import argparse,hashlib,json,shutil
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
project=a.project.resolve();out=a.output.resolve()
assert project.is_relative_to(ROOT/'clients') and out.is_relative_to(ROOT/'audits') and not out.exists()
receipt=json.loads((project/'.benchmark-build-receipt.json').read_text());assert receipt['passed'] and receipt['sources']
for row in receipt['sources']+receipt['artifacts']:
 path=(project/row['path']).resolve();assert path.is_relative_to(project)
 assert hashlib.sha256(path.read_bytes()).hexdigest()==row['sha256'],row['path']
out.mkdir(parents=True)
for row in receipt['sources']+receipt['artifacts']:
 target=out/'harmony'/row['path'];target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(project/row['path'],target)
(out/'build-receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
print(json.dumps({'snapshot':str(out),'sources':len(receipt['sources']),'artifacts':receipt['artifacts']}))
