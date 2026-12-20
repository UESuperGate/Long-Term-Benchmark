"""Compare the production HTML adapter with the pinned original Java libraries."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[3]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence', required=True, type=Path)
args = parser.parse_args()
out = args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
source = ROOT / 'clients/wordpress-android/vendor/html-text'
inputs = json.loads((source / 'oracle-inputs.json').read_text(encoding='utf-8'))
cases_file = source / 'cases.json'
cases = json.loads(cases_file.read_text(encoding='utf-8'))
report = {'passed': False, 'nativeClientPassed': False, 'fullHtmlParity': False,
          'caseCount': len(cases), 'javaHeapMiB': 64, 'javaProcessors': 1,
          'sourceHashes': {}, 'differences': []}
try:
    for filename, digest in inputs['jars'].items():
        assert hashlib.sha256(Path(filename).read_bytes()).hexdigest() == digest
    result = subprocess.run([inputs['java'], '-Xmx64m', '-XX:ActiveProcessorCount=1',
                             '-cp', ';'.join(inputs['jars']), str(source / 'TitleOracle.java')],
                            input='\n'.join(base64.b64encode(value.encode()).decode() for value in cases) + '\n',
                            capture_output=True, text=True, encoding='utf-8', timeout=30)
    (out / 'original-library-output.log').write_text(result.stdout + result.stderr, encoding='utf-8')
    assert result.returncode == 0, 'Original dependency oracle failed'
    expected = [base64.b64decode(value).decode() for value in result.stdout.splitlines()]
    assert len(expected) == len(cases)
    result = subprocess.run(['node', str(Path(__file__).with_suffix('.cjs')), str(cases_file), str(out / 'actual.json')],
                            capture_output=True, text=True, encoding='utf-8', timeout=30)
    (out / 'adapter.log').write_text(result.stdout + result.stderr, encoding='utf-8')
    assert result.returncode == 0, 'Production adapter failed'
    actual = json.loads((out / 'actual.json').read_text(encoding='utf-8'))
    report['differences'] = [{'case': index, 'input': value, 'original': left, 'actual': right}
                             for index, (value, left, right) in enumerate(zip(cases, expected, actual)) if left != right]
    assert len(actual) == len(expected)
    report['passed'] = not report['differences']
finally:
    paths = [Path(__file__), Path(__file__).with_suffix('.cjs'), *source.iterdir(),
             ROOT / 'clients/wordpress-android/harmony/entry/src/main/ets/core/vendor/WordPressHtmlText.js']
    for path in paths:
        if path.is_file():
            report['sourceHashes'][str(path.relative_to(ROOT))] = hashlib.sha256(path.read_bytes()).hexdigest()
            snapshots = out / 'source-snapshots'
            snapshots.mkdir(exist_ok=True)
            shutil.copyfile(path, snapshots / path.name)
    (out / 'report.json').write_text(json.dumps(report, ensure_ascii=True, indent=2) + '\n', encoding='utf-8')
print(json.dumps({'passed': report['passed'], 'cases': len(cases), 'differences': report['differences']}))
raise SystemExit(0 if report['passed'] else 1)
