"""Verify every shared runtime input, admitting only declared integration bindings."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser()
p.add_argument('--project', type=Path, required=True)
p.add_argument('--evidence', type=Path, required=True)
a = p.parse_args()
project = a.project.resolve()
out = a.evidence.resolve()
assert project.is_relative_to(ROOT / '_sources') and out.is_relative_to(ROOT / 'audits')
out.mkdir(parents=True, exist_ok=False)
shutil.copy2(__file__, out / 'audit-source.py')
source = ROOT / 'clients/wikipedia-android/harmony'
binding = json.loads((project / 'integration-source-binding.json').read_text(encoding='utf8'))
assert Path(binding['source']).resolve() == source.resolve()
declared = {change['file']: change for change in binding['changes']}
for relative, change in declared.items():
    assert hashlib.sha256((source / relative).read_bytes()).hexdigest() == change['before'], relative
    assert hashlib.sha256((project / relative).read_bytes()).hexdigest() == change['after'], relative
runtime = source / 'entry/src/main/ets'
candidate = project / 'entry/src/main/ets'
inputs = {path.relative_to(runtime).as_posix(): path for path in runtime.rglob('*') if path.suffix in ['.ts', '.ets']}
outputs = {path.relative_to(candidate).as_posix(): path for path in candidate.rglob('*') if path.suffix in ['.ts', '.ets']}
assert inputs.keys() == outputs.keys(), 'Shared runtime files were added or removed'
manifest = []
exceptions = []
for name in sorted(inputs):
    original_sha = hashlib.sha256(inputs[name].read_bytes()).hexdigest()
    candidate_sha = hashlib.sha256(outputs[name].read_bytes()).hexdigest()
    relative = 'entry/src/main/ets/' + name
    assert candidate_sha == (declared[relative]['after'] if relative in declared else original_sha), relative
    if candidate_sha != original_sha:
        assert relative in declared
        exceptions.append({'path': relative, 'before': original_sha, 'after': candidate_sha})
    manifest.append({'path': relative, 'sourceSha256': original_sha, 'candidateSha256': candidate_sha,
                     'declaredIntegrationDifference': candidate_sha != original_sha})
(out / 'complete-runtime-hashes.json').write_text(json.dumps(manifest, indent=2), encoding='utf8')
shutil.copy2(project / 'integration-source-binding.json', out / 'integration-source-binding.json')
report = {'passed': True, 'runtimeFileCount': len(manifest), 'exactSharedRuntimeFiles': len(manifest) - len(exceptions),
          'declaredRuntimeExceptions': exceptions, 'allIntegrationFilesValidated': len(declared),
          'project': str(project), 'nativeValidationPending': True, 'fullClientParity': False,
          'canonicalCaseVerdict': False, 'historicalAcceptanceChanged': False}
(out / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
print(json.dumps(report))
