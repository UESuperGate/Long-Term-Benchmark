"""Build one bounded original-VM reference component under the shared full-build lease."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--project', type=Path, required=True)
parser.add_argument('--evidence', type=Path, required=True)
args = parser.parse_args()
project = args.project.resolve()
assert project.parent == ROOT / 'work' and project.name.startswith('wordpress-parallel-')
out = args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
binding = json.loads((project / 'source-binding.json').read_text())
assert binding['resourceIsolation']['maxHeapMiB'] == 768
assert binding['resourceIsolation']['maxWorkers'] == 1
assert binding['resourceIsolation']['kotlinCompiler'] == 'in-process'
assert '-Xmx768m' in (project / 'gradle.properties').read_text()


def verify():
    actual = [{'path': p.relative_to(project).as_posix(),
               'sha256': hashlib.sha256(p.read_bytes()).hexdigest()}
              for p in sorted(project.rglob('*'))
              if p.is_file() and p.name not in ('source-binding.json', 'local.properties')
              and not any(x in ('.gradle', '.kotlin', 'build') for x in p.relative_to(project).parts)]
    assert actual == binding['harnessInputManifest'], 'Component inputs differ from their frozen manifest'


command = [str(ROOT.parent / '.tools/gradle-8.14.3/bin/gradle.bat'), '--no-daemon',
           '--offline', '--max-workers=1', '-p', str(project), ':app:assembleDebug']
report = {'passed': False, 'agentResult': False, 'fullClientParity': False,
          'sourceBinding': binding, 'command': command,
          'buildLease': 'long-term-benchmark-android-full-build.lock',
          'phase': 'waiting-for-build-lease'}
(out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
try:
    verify()
    with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lock:
        flock(lock, LOCK_EX)
        verify()
        env = dict(os.environ, JAVA_HOME=str(ROOT.parent / '.tools/temurin17/jdk-17.0.21.1+2'),
                   GRADLE_USER_HOME=str(ROOT.parent / '.tools/gradle-cache'),
                   ANDROID_HOME=str(android_sdk()), ANDROID_SDK_ROOT=str(android_sdk()))
        report['phase'] = 'building'
        (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
        with (out / 'build.log').open('w', encoding='utf-8') as log:
            result = subprocess.run(command, env=env, stdout=log, stderr=subprocess.STDOUT)
        report['exitCode'] = result.returncode
        assert result.returncode == 0, 'Component build failed; see retained build.log'
        verify()
        artifact = project / 'app/build/outputs/apk/debug/app-debug.apk'
        report['artifact'] = {'path': str(artifact), 'sha256': hashlib.sha256(artifact.read_bytes()).hexdigest()}
        report['passed'] = True
except BaseException as error:
    report['error'] = str(error)
    raise
finally:
    report['phase'] = 'finished'
    shutil.copyfile(__file__, out / 'test-source.py')
    (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
