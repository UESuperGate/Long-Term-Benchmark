"""Build the frozen WordPress Android reference with javac/D8; never use Gradle."""
import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time
import zipfile
import psutil

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--project', type=Path, required=True)
parser.add_argument('--evidence', type=Path, required=True)
parser.add_argument('--build', action='store_true', help='Explicitly start tools; omitted means source preflight only')
parser.add_argument('--min-available-mib', type=int, default=2500, help='Root-authorized1536 lower bound applies only to this serial128/256MiB Java component')
parser.add_argument('--reuse-build-report', type=Path, help='Read-only verified reuse of this exact frozen component DEX/manifest; fixes packaging without another D8 run')
args = parser.parse_args()
project, out = args.project.resolve(), args.evidence.resolve()
assert project.parent == ROOT / 'work' and project.name.startswith('wordpress-parallel-cookie-reader-')
assert args.min_available_mib >= 1536
out.mkdir(parents=True, exist_ok=False)
script_bytes = Path(__file__).read_bytes()
(out / 'build-source.py').write_bytes(script_bytes)
binding_bytes = (project / 'source-binding.json').read_bytes()
binding = json.loads(binding_bytes)
assert binding['package'] == 'org.wordpress.reference.cookiehtml237'
reuse_bytes = args.reuse_build_report.read_bytes() if args.reuse_build_report else None
reuse = json.loads(reuse_bytes) if reuse_bytes else None
reuse_artifact = Path(reuse['artifact']['path']).resolve() if reuse else None
if reuse:
    assert reuse['passed'] and reuse['sourceBindingSha256'] == hashlib.sha256(binding_bytes).hexdigest()
    assert reuse_artifact.is_relative_to(ROOT / 'audits/wordpress_parallel_20261216')
sdk = ROOT.parent / '.tools/android-sdk-wikipedia'
build = sdk / 'build-tools/36.0.0'
platform = sdk / 'platforms/android-36/android.jar'
java = ROOT.parent / '.tools/temurin21/jdk-21.0.13.1+2/bin'
report = {'passed': False, 'prepared': False, 'agentResult': False, 'nativePassed': False,
          'formalFourWayPassed': False, 'sourceBinding': binding,
          'sourceBindingSha256': hashlib.sha256(binding_bytes).hexdigest(),
          'buildSourceSha256': hashlib.sha256(script_bytes).hexdigest(),
          'buildLease': 'long-term-benchmark-android-tiny-build.lock',
          'maxJavaHeapMiB': 256, 'activeProcessorCount': 1, 'minimumAvailableMiB': args.min_available_mib,
          'deviceOperationsStarted': False, 'gradleUsed': False, 'phase': 'preflight'}
report['resourceObservations'] = []
phase = 'preflight'

def save():
    (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')

def verify():
    actual = [{'path': p.relative_to(project).as_posix(), 'sha256': hashlib.sha256(p.read_bytes()).hexdigest()}
              for p in sorted(project.rglob('*')) if p.is_file() and p.name != 'source-binding.json']
    assert actual == binding['harnessInputManifest'], 'Frozen reference inputs changed'
    assert (project / 'source-binding.json').read_bytes() == binding_bytes, 'Frozen reference binding changed'
    if reuse:
        assert args.reuse_build_report.read_bytes() == reuse_bytes, 'Reused receipt changed'
        assert hashlib.sha256(reuse_artifact.read_bytes()).hexdigest() == reuse['artifact']['sha256'], 'Reused APK changed'

def run(command):
    with (out / 'build.log').open('a', encoding='utf-8') as log:
        process = subprocess.Popen(list(map(str, command)), stdout=log, stderr=subprocess.STDOUT)
        while process.poll() is None:
            try:
                parent = psutil.Process(process.pid)
                processes = [parent, *parent.children(recursive=True)]
                rows = []
                for child in processes:
                    try:
                        argv = child.cmdline()
                        heaps = [int(value.removeprefix('-J').removeprefix('-Xmx').removesuffix('m'))
                                 for value in argv if (value.startswith('-Xmx') or value.startswith('-J-Xmx')) and value.endswith('m')]
                        rows.append({'pid': child.pid, 'name': child.name(), 'rssMiB': round(child.memory_info().rss / 1048576, 2),
                                     'affinity': child.cpu_affinity(), 'heapMiB': heaps[0] if heaps else None})
                    except (psutil.NoSuchProcess, psutil.AccessDenied):
                        pass
                report['resourceObservations'].append({'phase': phase, 'processes': rows, 'availableMiB': psutil.virtual_memory().available // 1048576})
            except (psutil.NoSuchProcess, psutil.AccessDenied):
                pass
            try:
                process.wait(timeout=.1)
            except subprocess.TimeoutExpired:
                pass
    assert process.returncode == 0, 'Reference build failed at ' + phase

try:
    verify()
    for tool in [platform, java / 'javac.exe', build / 'lib/d8.jar', build / 'lib/apksigner.jar', build / 'aapt2.exe', build / 'zipalign.exe']:
        assert tool.is_file(), 'Missing cached Android tool'
    report['prepared'] = True
    if not args.build:
        report['phase'] = 'prepared-not-built'
        save()
        print(json.dumps({'prepared': True, 'built': False, 'deviceOperationsStarted': False}))
        raise SystemExit(0)
    if os.name == 'nt':
        from ctypes import wintypes
        kernel = ctypes.windll.kernel32
        kernel.GetCurrentProcess.restype = wintypes.HANDLE
        kernel.SetPriorityClass.argtypes = [wintypes.HANDLE, wintypes.DWORD]
        assert kernel.SetPriorityClass(kernel.GetCurrentProcess(), 0x4000)
    report['phase'] = 'waiting-tiny-build-lease'
    save()
    with lock_path(report['buildLease']).open('a+') as lease:
        flock(lease, LOCK_EX)
        report['phase'] = 'waiting-memory'
        save()
        while psutil.virtual_memory().available // 1048576 < args.min_available_mib:
            time.sleep(10)
        process = psutil.Process()
        process.cpu_affinity([process.cpu_affinity()[-1]])
        report['affinity'] = process.cpu_affinity()
        report['availableMiBBeforeBuild'] = psutil.virtual_memory().available // 1048576
        verify()
        jars = sorted((project / 'libs').glob('*.jar'))
        phase = report['phase'] = 'package'
        unsigned = out / 'unsigned.apk'
        if reuse:
            report['readOnlyFrozenDexReuse'] = {'sourceReceiptSha256': hashlib.sha256(reuse_bytes).hexdigest(), 'sourceArtifactSha256': reuse['artifact']['sha256'], 'sameCompleteInputManifest': True, 'dex': []}
            with zipfile.ZipFile(reuse_artifact) as previous, zipfile.ZipFile(unsigned, 'w', compression=zipfile.ZIP_DEFLATED) as archive:
                for name in previous.namelist():
                    # All old signatures are discarded only in the new copy.
                    if name.startswith('META-INF/'):
                        continue
                    data = previous.read(name)
                    # targetSdk>=30 requires the original uncompressed,
                    # aligned resources.arsc. Preserve every original ZIP
                    # compression method before the new zipalign/sign step.
                    archive.writestr(previous.getinfo(name), data)
                    if name.endswith('.dex'):
                        report['readOnlyFrozenDexReuse']['dex'].append({'path': name, 'sha256': hashlib.sha256(data).hexdigest()})
            assert report['readOnlyFrozenDexReuse']['dex']
        else:
            classes, dex = out / 'classes', out / 'dex'
            classes.mkdir()
            dex.mkdir()
            phase = report['phase'] = 'javac'
            save()
            run([java / 'javac.exe', '-J-Xmx128m', '-J-XX:ActiveProcessorCount=1', '-encoding', 'UTF-8', '-source', '8', '-target', '8', '-classpath', os.pathsep.join(map(str, [platform, *jars])), '-d', classes, *sorted((project / 'src').rglob('*.java'))])
            phase = report['phase'] = 'd8'
            save()
            run([java / 'java.exe', '-Xmx256m', '-XX:ActiveProcessorCount=1', '-cp', build / 'lib/d8.jar', 'com.android.tools.r8.D8', '--min-api', '26', '--lib', platform, '--output', dex, *jars, *sorted(classes.rglob('*.class'))])
            phase = report['phase'] = 'package'
            run([build / 'aapt2.exe', 'link', '-I', platform, '--manifest', project / 'AndroidManifest.xml', '-o', unsigned])
        report['packedJarResources'] = []
        with zipfile.ZipFile(unsigned, 'a', compression=zipfile.ZIP_DEFLATED) as archive:
            if not reuse:
                for source in sorted(dex.glob('*.dex')):
                    archive.write(source, source.name)
                for source in sorted((project / 'assets').rglob('*')):
                    if source.is_file():
                        archive.write(source, 'assets/' + source.relative_to(project / 'assets').as_posix())
            packed = set(archive.namelist())
            for jar in jars:
                with zipfile.ZipFile(jar) as dependency:
                    for name in dependency.namelist():
                        if not name.endswith(('/', '.class')) and not name.startswith('META-INF/'):
                            data = dependency.read(name)
                            if name not in packed:
                                archive.writestr(name, data)
                                packed.add(name)
                            else:
                                assert archive.read(name) == data, 'Conflicting original JAR resource'
                            report['packedJarResources'].append({'jar': jar.name, 'path': name, 'sha256': hashlib.sha256(data).hexdigest()})
                        if name.startswith('META-INF/') and any(word in name.upper() for word in ('LICENSE', 'NOTICE', 'COPYING')) and not name.endswith('/'):
                            license_path = 'assets/licenses/' + jar.stem + '/' + Path(name).name
                            if license_path not in packed:
                                archive.writestr(license_path, dependency.read(name))
                                packed.add(license_path)
        assert any(row['path'] == 'okhttp3/internal/publicsuffix/publicsuffixes.gz' for row in report['packedJarResources']), 'Original OkHttp PSL resource missing'
        phase = report['phase'] = 'signing'
        private = ROOT / 'work/wordpress-cookie-reader-private'
        private.mkdir(exist_ok=True)
        (private / '.gitignore').write_text('*\n', encoding='utf-8')
        key = private / 'test.keystore'
        if not key.exists():
            run([java / 'keytool.exe', '-J-Xmx128m', '-genkeypair', '-keystore', key, '-alias', 'owned-test', '-storepass', 'android', '-keypass', 'android', '-keyalg', 'RSA', '-keysize', '2048', '-validity', '3650', '-dname', 'CN=Owned WordPress reference'])
        aligned, artifact = out / 'aligned.apk', out / 'subject.apk'
        run([build / 'zipalign.exe', '-f', '4', unsigned, aligned])
        run([java / 'java.exe', '-Xmx128m', '-jar', build / 'lib/apksigner.jar', 'sign', '--ks', key, '--ks-key-alias', 'owned-test', '--ks-pass', 'pass:android', '--key-pass', 'pass:android', '--out', artifact, aligned])
        run([java / 'java.exe', '-Xmx128m', '-jar', build / 'lib/apksigner.jar', 'verify', artifact])
        verify()
        report['artifact'] = {'path': str(artifact), 'sha256': hashlib.sha256(artifact.read_bytes()).hexdigest(), 'bytes': artifact.stat().st_size}
        samples = report['resourceObservations']
        java_samples = [row for sample in samples for row in sample['processes'] if row['name'].lower() in ('java.exe', 'javac.exe', 'keytool.exe')]
        report['observedPeakChildRssMiB'] = max((sum(row['rssMiB'] for row in sample['processes']) for sample in samples), default=None)
        report['actualJavaHeapObservationCount'] = len(java_samples)
        report['resourceLimitsObservedMatch'] = bool(java_samples) and all(row['heapMiB'] is not None and row['heapMiB'] <= 256 and len(row['affinity']) == 1 for row in java_samples)
        assert report['resourceLimitsObservedMatch'], 'Actual Java heap/affinity bound not verified'
        report['passed'] = True
        report['phase'] = 'finished'
except SystemExit:
    raise
except BaseException as error:
    report['failedPhase'] = phase
    report['error'] = str(error)
    raise
finally:
    shutil.copyfile(project / 'source-binding.json', out / 'source-binding.json')
    save()
