"""Inject a hidden runtime observer only while producing the calibration HAP."""
from pathlib import Path
import argparse
import hashlib
import json
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[4]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', type=Path, required=True)
    args = parser.parse_args()
    project = args.project.resolve()
    observer = project.parent.parent / 'arkts/evaluator' / project.name / 'RuntimeObserver.ets'
    if not observer.is_file():
        observer = project.parent / 'evaluator/RuntimeObserver.ets'
    source = observer.read_text(encoding='utf-8')
    function = next((name for name in ['runMediaSemanticObserver', 'runStickerSemanticObserver', 'runFocusedSemanticObserver'] if name in source), None)
    if function is None:
        raise RuntimeError('Observer entrypoint missing')
    index = project / 'entry/src/main/ets/pages/Index.ets'
    original = index.read_bytes()
    hidden = project / 'entry/src/main/ets/.benchmark-evaluator'
    if hidden.exists():
        raise RuntimeError('Unexpected preexisting observer injection')
    hidden.mkdir()
    try:
        (hidden / 'RuntimeObserver.ets').write_text(source, encoding='utf-8')
        text = original.decode('utf-8')
        marker = 'this.owner.appear();'
        if marker not in text:
            raise RuntimeError('Mounted page-owner entrypoint unavailable')
        arguments = 'this.owner, this.getUIContext().getHostContext() as common.UIAbilityContext' if function == 'runFocusedSemanticObserver' else 'this.owner'
        if function == 'runFocusedSemanticObserver' and "import { common }" not in text:
            text = "import { common } from '@kit.AbilityKit';\n" + text
        injection = f"setTimeout(() => {{ {function}({arguments}).catch((error: Error) => console.error('BENCHMARK_ERROR:' + error.message)); }}, 300);"
        text = f"import {{ {function} }} from '../.benchmark-evaluator/RuntimeObserver';\n" + text.replace(marker, marker + '\n    ' + injection)
        index.write_text(text, encoding='utf-8')
        result = subprocess.run([sys.executable, str(ROOT / 'scripts/build_runtime_arkts.py'), '--project', str(project)])
        if result.returncode == 0:
            receipt = project / '.benchmark-build-receipt.json'
            data = json.loads(receipt.read_text())
            data['observerSha256'] = hashlib.sha256(observer.read_bytes()).hexdigest()
            files = []
            for file in sorted((project / 'entry/src/main/ets').rglob('*')):
                if not file.is_file() or file.suffix not in ('.ts', '.ets') or hidden in file.parents:
                    continue
                payload = original if file == index else file.read_bytes()
                files.append({'path': file.relative_to(project).as_posix(), 'sha256': hashlib.sha256(payload).hexdigest(), 'bytes': len(payload)})
            bundle = json.loads((project / 'AppScope/app.json5').read_text())['app']['bundleName']
            manifest = {'schemaVersion': 1, 'platform': 'arkts', 'bundleName': bundle, 'apiVersion': 23, 'sourceObserver': False, 'files': files}
            (project / 'SOURCE_MANIFEST.json').write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
            data['productionSourceHashes'] = files
            receipt.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')
        return result.returncode
    finally:
        index.write_bytes(original)
        if hidden.resolve().is_relative_to(project):
            shutil.rmtree(hidden)


if __name__ == '__main__':
    raise SystemExit(main())
