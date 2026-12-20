"""Build an unmodified Element X Android reference with its pinned wrapper."""
from pathlib import Path
import argparse, hashlib, json, os, shutil, subprocess, sys
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path

inventory = ROOT / 'audits/full_client_inventory_20261210/element-x-android/versions.json'
references = {version['ref']: version['commit'] for version in json.loads(inventory.read_bytes())['versions']}
default_folders = {'v0.5.0': 'elementx-baseline-v050', 'v0.5.1': 'elementx-baseline-v051'}
p = argparse.ArgumentParser()
p.add_argument('--ref', choices=references, default='v0.5.0')
p.add_argument('--source', type=Path)
p.add_argument('--evidence', type=Path, required=True)
a = p.parse_args()
if a.source is None and a.ref not in default_folders:
    p.error('--source is required for this pinned release')
expected = references[a.ref]
source = (a.source or ROOT / '_sources' / default_folders[a.ref]).resolve()
out = a.evidence.resolve()
out.mkdir(parents=True, exist_ok=True)
env = os.environ.copy()
for key in list(env):
    if key.lower() in ('http_proxy', 'https_proxy', 'all_proxy'): env.pop(key)
env['GIT_LFS_SKIP_SMUDGE'] = '1'
for key in ['JAVA_HOME', 'ANDROID_HOME', 'GRADLE_USER_HOME']:
    assert env.get(key), 'Set ' + key
env['ANDROID_SDK_ROOT'] = env['ANDROID_HOME']
def git(*args):
    return subprocess.check_output(['git', '-C', str(source), '-c', 'core.longpaths=true', *args], env=env, text=True).strip()
assert git('rev-parse', 'HEAD') == expected
assert not git('diff', '--name-only', 'HEAD')
assert shutil.disk_usage(source).free > 12 * 1024**3
command = [str(source / 'gradlew.bat'), '--no-daemon', '--no-configuration-cache', '--max-workers=2',
           '-Pkotlin.compiler.execution.strategy=in-process', '-Dfile.encoding=UTF-8',
           '-Dhttp.proxyHost=', '-Dhttps.proxyHost=', ':app:assembleGplayDebug']
with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lock:
    flock(lock, LOCK_EX)
    with (out / 'build.log').open('w', encoding='utf8') as log:
        result = subprocess.run(command, cwd=source, env=env, stdout=log, stderr=subprocess.STDOUT)
    artifacts = []
    if result.returncode == 0:
        assert not git('diff', '--name-only', 'HEAD')
        output = source / 'app/build/outputs/apk/gplay/debug'
        metadata = json.loads((output / 'output-metadata.json').read_bytes())
        assert metadata['variantName'] == 'gplayDebug' and metadata['artifactType']['type'] == 'APK'
        for item in sorted(metadata['elements'], key=lambda item: item['outputFile']):
            path = (output / item['outputFile']).resolve()
            assert path.parent == output and path.suffix == '.apk', path
            abis = [item_filter['value'] for item_filter in item['filters'] if item_filter['filterType'] == 'ABI']
            artifacts.append({'path': str(path), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest(), 'bytes': path.stat().st_size, 'abis': abis})
        assert artifacts
    receipt = {'androidRef': a.ref, 'androidCommit': expected, 'variant': 'gplayDebug', 'command': command,
               'passed': result.returncode == 0, 'exitCode': result.returncode, 'artifacts': artifacts,
               'agentResult': False, 'fullClientParity': False,
               'sourceBoundary': 'LFS documentation, screenshot and unit-test assets remain pointers; production sources are unmodified.',
               'logSha256': hashlib.sha256((out / 'build.log').read_bytes()).hexdigest()}
    (out / 'report.json').write_text(json.dumps(receipt, indent=2) + '\n')
    print(json.dumps(receipt)); sys.exit(result.returncode)
