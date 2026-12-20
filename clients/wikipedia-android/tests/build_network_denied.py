"""Build an OS permission-denial variant with byte-identical production code."""
import argparse, hashlib, json, shutil, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]
source = ROOT / 'clients/wikipedia-android/harmony'
parser = argparse.ArgumentParser()
parser.add_argument('--target', type=Path, required=True)
parser.add_argument('--evidence', type=Path, required=True)
args = parser.parse_args()
target = args.target.resolve(); out = args.evidence.resolve()
assert target.is_relative_to(ROOT / '_sources') and target != ROOT / '_sources', 'Variant must stay under the source workspace'
assert not target.exists(), 'Use a fresh variant directory to avoid carrying stale product files'
out.mkdir(parents=True, exist_ok=True)
excluded = {'build', '.hvigor', 'oh_modules', 'node_modules', '.benchmark-build-receipt.json', 'local.properties'}
target.mkdir()
manifest = []
for path in sorted(source.rglob('*')):
    rel = path.relative_to(source)
    if not path.is_file() or any(part in excluded for part in rel.parts): continue
    dest = target / rel; dest.parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(path, dest)
    manifest.append({'path': rel.as_posix(), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
module = target / 'entry/src/main/module.json5'
value = json.loads(module.read_text('utf8'))
value['module']['requestPermissions'] = [p for p in value['module']['requestPermissions'] if p['name'] != 'ohos.permission.INTERNET']
module.write_text(json.dumps(value, indent=2) + '\n', 'utf8')
differences = [r['path'] for r in manifest if hashlib.sha256((target / r['path']).read_bytes()).hexdigest() != r['sha256']]
assert differences == ['entry/src/main/module.json5'], differences
result = subprocess.run([sys.executable, str(ROOT / 'scripts/build_runtime_arkts.py'), '--project', str(target)])
if result.returncode: raise SystemExit(result.returncode)
hap = target / 'entry/build/default/outputs/default/entry-default-unsigned.hap'
record = {'purpose': 'native OS permission-denied offline regression, not a production baseline or benchmark score',
          'productionCodeIdentical': True, 'differences': differences, 'sourceFiles': manifest,
          'permissionRemoved': 'ohos.permission.INTERNET',
          'artifact': {'sha256': hashlib.sha256(hap.read_bytes()).hexdigest(), 'bytes': hap.stat().st_size}}
(out / 'network-denied-build.json').write_text(json.dumps(record, indent=2), 'utf8')
print(json.dumps({k: v for k, v in record.items() if k != 'sourceFiles'}))
