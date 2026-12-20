"""Archive the precise product sources linked to a successful build receipt."""
from __future__ import annotations
import argparse, hashlib, json, shutil
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser(); parser.add_argument('--output', type=Path, required=True); args = parser.parse_args()
project = Path(__file__).resolve().parent / 'harmony'; out = args.output.resolve()
assert out.is_relative_to(ROOT / 'audits') and not out.exists(), 'Use a new audit snapshot directory'
receipt = json.loads((project / '.benchmark-build-receipt.json').read_text())
assert receipt['passed'] and receipt.get('sources'), 'Rebuild with --record-sources before capturing'
for row in receipt['sources']:
    source = project / row['path']; assert source.resolve().is_relative_to(project)
    assert hashlib.sha256(source.read_bytes()).hexdigest() == row['sha256'], row['path']
for row in receipt['artifacts']:
    assert hashlib.sha256((project / row['path']).read_bytes()).hexdigest() == row['sha256'], row['path']
out.mkdir(parents=True)
for row in receipt['sources']:
    target = out / 'harmony' / row['path']; target.parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(project / row['path'], target)
(out / 'build-receipt.json').write_text(json.dumps(receipt, indent=2), encoding='utf8')
print(json.dumps({'sources':len(receipt['sources']), 'artifacts':receipt['artifacts'], 'snapshot':str(out)}))
