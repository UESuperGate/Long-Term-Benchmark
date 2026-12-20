"""Portable API37 packaging of immutable Kotlin slices and application UI adapters."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import android_sdk, java_home
from ltb_filelock import flock, LOCK_EX, lock_path


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--migration', type=Path)
    args = parser.parse_args()
    project = args.project.resolve()
    migration = (args.migration or project.parent.parent).resolve()
    manifest = json.loads((project / 'IMMUTABLE_SOURCES.json').read_text())
    for entry in manifest['files']:
        source = project / 'immutable-src' / entry['path']
        payload = source.read_bytes()
        if len(payload) != entry['bytes'] or hashlib.sha256(payload).hexdigest() != entry['sha256']:
            raise RuntimeError('Immutable source byte mismatch: ' + entry['path'])
    output = project / 'build'
    sdk = android_sdk()
    java = Path(os.environ.get('JAVA_HOME', str(java_home()))) / 'bin'
    suffix = '.exe' if os.name == 'nt' else ''
    installed_tools = sorted((sdk / 'build-tools').glob('*'), key=lambda p: tuple(int(x) for x in re.findall(r'\d+', p.name)))
    build_tools = Path(os.environ['ANDROID_BUILD_TOOLS']) if os.environ.get('ANDROID_BUILD_TOOLS') else installed_tools[-1]
    android = sdk / 'platforms/android-37.0/android.jar'
    if shutil.disk_usage(project).free < 8 * 1024 ** 3:
        raise RuntimeError('At least 8 GiB free space required')
    version = re.search(r'"(2\.\d+\.\d+)"', (project / 'tools/build.sh').read_text()).group(1)
    cache = Path(os.environ.get('GRADLE_USER_HOME', str(Path.home() / '.gradle'))) / 'caches/modules-2/files-2.1'
    downloads = ROOT / '.runtime-dependencies'
    downloads.mkdir(exist_ok=True)

    def jar(group: str, name: str, ver: str) -> Path:
        cached = sorted((cache / group / name / ver).rglob('*.jar'))
        if cached:
            return cached[-1]
        target = downloads / f'{name}-{ver}.jar'
        if not target.is_file():
            url = f'https://repo.maven.apache.org/maven2/{group.replace(".", "/")}/{name}/{ver}/{target.name}'
            urllib.request.urlretrieve(url, target)
        return target

    compiler = jar('org.jetbrains.kotlin', 'kotlin-compiler-embeddable', version)
    stdlib = jar('org.jetbrains.kotlin', 'kotlin-stdlib', version)
    reflect = jar('org.jetbrains.kotlin', 'kotlin-reflect', version)
    script = jar('org.jetbrains.kotlin', 'kotlin-script-runtime', version)
    trove = jar('org.jetbrains.intellij.deps', 'trove4j', '1.0.20200330')
    coroutines = jar('org.jetbrains.kotlinx', 'kotlinx-coroutines-core-jvm', '1.10.2')
    annotations = jar('org.jetbrains', 'annotations', '26.0.2-1')
    runtime = [stdlib, coroutines, annotations]
    cp = lambda entries: os.pathsep.join(map(str, entries))
    env = os.environ.copy()
    env['PATH'] = str(java) + os.pathsep + env.get('PATH', '')

    def run(command: list, **kwargs):
        return subprocess.run(list(map(str, command)), env=env, check=True, **kwargs)

    def response(name: str, arguments: list) -> str:
        path = output / name
        path.write_text('\n'.join('"' + str(x).replace('\\', '/') + '"' for x in arguments), encoding='utf-8')
        return '@' + str(path)

    inventory = migration / 'android/evaluator/probe-candidates.tsv'
    if inventory.is_file():
        choices = [line.split('\t') for line in inventory.read_text().splitlines() if line.strip() and not line.startswith('#')]
    else:
        role = project.name
        probes = sorted((migration / 'android/evaluator' / role).glob('*.kt'))
        main_file = next(p for p in probes if re.search(r'fun main\(', p.read_text()))
        package = re.search(r'^package (\S+)', main_file.read_text()).group(1)
        choices = [(role, package + '.' + main_file.stem + 'Kt', role)]
    with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lock:
        flock(lock, LOCK_EX)
        output.mkdir(exist_ok=True)
        selected = None
        for name, main_class, folder in choices:
            classes = output / 'classes'
            # Only discard generated class files under this candidate's verified output directory.
            if classes.exists():
                if not classes.resolve().is_relative_to(project):
                    raise RuntimeError('Unexpected classes output path')
                shutil.rmtree(classes)
            classes.mkdir()
            source_dirs = [project / 'immutable-src', project / 'stubs', project / 'app-owned', migration / 'android/evaluator' / folder]
            sources = sorted(p for d in source_dirs for p in d.rglob('*') if p.suffix in ('.kt', '.java'))
            bridge = Path(__file__).parent / 'android-harness/evaluator/harness/NativeUi.java'
            if bridge.is_file():
                sources.append(bridge)
            kotlin_args = ['-no-stdlib', '-no-reflect', '-jvm-target', '17', '-classpath', cp(runtime + [android]), '-d', classes, *sources]
            log = output / f'compile-{name}.log'
            try:
                with log.open('w', encoding='utf-8') as stream:
                    run([java / ('java' + suffix), '-cp', cp([compiler, stdlib, reflect, script, trove, coroutines, annotations]), 'org.jetbrains.kotlin.cli.jvm.K2JVMCompiler', response('kotlin.args', kotlin_args)], stdout=stream, stderr=subprocess.STDOUT)
                    java_sources = [p for p in sources if p.suffix == '.java']
                    if java_sources:
                        run([java / ('javac' + suffix), response('java.args', ['--release', '17', '-cp', cp([classes, android] + runtime), '-d', classes, *java_sources])], stdout=stream, stderr=subprocess.STDOUT)
                selected = {'schemaVersion': 1, 'probeCandidate': name, 'probeMainClass': main_class, 'probeSource': folder}
                break
            except subprocess.CalledProcessError:
                print(log.read_text(encoding='utf-8'), flush=True)
        if selected is None:
            raise RuntimeError('No compile-compatible evaluator probe')
        run([java / ('jar' + suffix), '--create', '--file', output / 'runtime.jar', '-C', classes, '.'])
        (output / 'runtime.classpath').write_text(cp(runtime), encoding='utf-8')
        manifest = (project / 'src/main/AndroidManifest.xml').read_text()
        bundle = re.search(r'package="([^"]+)"', manifest).group(1)
        selected['packageName'] = bundle
        harness_classes = output / 'harness-classes'
        harness_classes.mkdir(exist_ok=True)
        run([java / ('javac' + suffix), '--release', '17', '-cp', cp([android, output / 'runtime.jar']), '-d', harness_classes, Path(__file__).parent / 'android-harness/evaluator/harness/HarnessActivity.java'])
        run([java / ('jar' + suffix), '--create', '--file', output / 'harness.jar', '-C', harness_classes, '.'])
        harness_manifest = output / 'harness-manifest.xml'
        harness_manifest.write_text(f'<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="{bundle}"><application android:debuggable="true" android:label="Signal"><activity android:name="evaluator.harness.HarnessActivity" android:exported="true" /></application></manifest>', encoding='utf-8')
        run([build_tools / ('aapt2' + suffix), 'link', '-o', output / 'harness-unsigned.apk', '--manifest', harness_manifest, '-I', android, '--min-sdk-version', '26', '--target-sdk-version', '37', '--version-code', '1', '--version-name', 'evaluator'])
        dex = output / 'dex'
        dex.mkdir(exist_ok=True)
        run([build_tools / ('d8.bat' if os.name == 'nt' else 'd8'), '--release', '--min-api', '26', '--lib', android, '--output', dex, output / 'runtime.jar', output / 'harness.jar', *runtime])
        with zipfile.ZipFile(output / 'harness-unsigned.apk', 'a') as apk:
            for path in dex.glob('classes*.dex'):
                apk.write(path, path.name)
        keystore = output / 'debug.keystore'
        if not keystore.exists():
            run([java / ('keytool' + suffix), '-genkeypair', '-noprompt', '-keystore', keystore, '-storepass', 'android', '-alias', 'androiddebugkey', '-keypass', 'android', '-dname', 'CN=Android Debug,O=Benchmark,C=US', '-keyalg', 'RSA', '-keysize', '2048', '-validity', '10000'])
        signer = build_tools / ('apksigner.bat' if os.name == 'nt' else 'apksigner')
        run([signer, 'sign', '--ks', keystore, '--ks-pass', 'pass:android', '--key-pass', 'pass:android', '--out', output / 'harness.apk', output / 'harness-unsigned.apk'])
        run([signer, 'verify', output / 'harness.apk'])
        (output / 'harness-config.json').write_text(json.dumps(selected, indent=2) + '\n', encoding='utf-8')
        apk = output / 'harness.apk'
        (project / '.benchmark-build-receipt.json').write_text(json.dumps({'schemaVersion': 1, 'passed': True, 'artifacts': [{'path': 'build/harness.apk', 'bytes': apk.stat().st_size, 'sha256': hashlib.sha256(apk.read_bytes()).hexdigest()}], 'probe': selected}, indent=2) + '\n', encoding='utf-8')
        print(json.dumps(selected))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
