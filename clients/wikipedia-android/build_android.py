"""Rebuild the pinned complete Android reference, using the shared build lease."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', type=Path, default=ROOT / '_sources/wikipedia-baseline-50566')
    parser.add_argument('--log', type=Path, default=ROOT.parent / 'runtime_logs/wikipedia-android-rebuild.log')
    parser.add_argument('--direct-network', action='store_true')
    args = parser.parse_args()
    source = args.source.resolve()
    expected = '6a085362ecf74ff69a3abf689038ba2882976c07'
    assert subprocess.check_output(['git', '-C', str(source), 'rev-parse', 'HEAD'], text=True).strip() == expected
    assert not subprocess.check_output(['git', '-C', str(source), 'diff', '--name-only', 'HEAD'], text=True).strip()
    if shutil.disk_usage(source).free < 8 * 1024 ** 3: raise RuntimeError('At least 8 GiB free space is required')
    env = os.environ.copy()
    for name in ['JAVA_HOME', 'ANDROID_HOME', 'GRADLE_BIN']:
        if not env.get(name): raise RuntimeError('Set ' + name + ' before building (JDK 17, Android API 36, Gradle 8.14.3)')
    env['ANDROID_SDK_ROOT'] = env['ANDROID_HOME']
    command = [env['GRADLE_BIN'], '--no-daemon', '--no-configuration-cache', '--max-workers=2', '-Pkotlin.compiler.execution.strategy=in-process', '-Dfile.encoding=UTF-8', ':app:assembleProdDebug']
    if args.direct_network:
        for key in list(env):
            if key.lower() in ('http_proxy', 'https_proxy', 'all_proxy'): env.pop(key)
        command += ['-Dhttp.proxyHost=', '-Dhttps.proxyHost=']
    args.log.parent.mkdir(parents=True, exist_ok=True)
    with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lock:
        flock(lock, LOCK_EX)
        with args.log.open('w', encoding='utf-8') as log:
            result = subprocess.run(command, cwd=source, env=env, stdout=log, stderr=subprocess.STDOUT)
        if result.returncode: raise RuntimeError('Full Android build failed; see ' + str(args.log))
        artifact = source / 'app/build/outputs/apk/prod/debug/app-prod-debug.apk'
        receipt = {'androidCommit': expected, 'variant': 'prodDebug', 'command': command, 'passed': True,
                   'artifact': {'sha256': hashlib.sha256(artifact.read_bytes()).hexdigest(), 'bytes': artifact.stat().st_size},
                   'log': {'path': str(args.log), 'sha256': hashlib.sha256(args.log.read_bytes()).hexdigest()}}
        args.log.with_suffix('.receipt.json').write_text(json.dumps(receipt, indent=2) + '\n', encoding='utf-8')
        print(json.dumps(receipt, indent=2))

if __name__ == '__main__': main()
