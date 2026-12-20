"""Compile the complete Android17 TagSoup title pipeline, bounded256MiB/one CPU."""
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
import psutil

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence', type=Path, required=True)
parser.add_argument('--tooling-version', choices=['0.12.3', '0.14.1'], default='0.12.3')
args = parser.parse_args()
out = args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
workspace = ROOT / 'work/wordpress-parallel-reader-transpiler-20261217-v1'
upstream = ROOT / '_sources/wordpress-tagsoup-android17-20261217-v1'
java = ROOT.parent / '.tools/temurin17/jdk-17.0.21.1+2/bin'
cache = ROOT.parent / '.tools/gradle-cache/caches/modules-2/files-2.1'
tooling = workspace / ('maven' if args.tooling_version == '0.12.3' else 'maven-' + args.tooling_version)
jars = sorted(tooling.rglob('*.jar'))
jars += [next((cache / module).glob('*/*.jar')) for module in ('org.apache.commons/commons-text/1.10.0', 'org.apache.commons/commons-lang3/3.12.0')]
report = {'passed': False, 'agentResult': False, 'nativeClientPassed': False,
          'formalFourWayPassed': False, 'maxJvmHeapMiB': 256, 'maxWorkers': 1,
          'teaVmVersion': args.tooling_version,
          'sourceHashes': {}, 'resources': [], 'phase': 'preflight',
          'boundary': 'Complete unchanged Android17 TagSoup scanner/parser/schema + original CommonsText1.10/CommonsLang3.12. Android legacy Html converter text projection only; span drawing is unobserved by ReaderPost.toString. Compare against independent real Android37 device title vectors; full Reader UI/body/native VM parity remains separate.'}
phase = 'preflight'

def save():
    (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')

def run(command):
    with (out / (phase + '.log')).open('w', encoding='utf-8') as log:
        child = subprocess.Popen(list(map(str, command)), stdout=log, stderr=subprocess.STDOUT)
        while child.poll() is None:
            try:
                process = psutil.Process(child.pid)
                report['resources'].append({'phase': phase, 'pid': process.pid,
                    'rssMiB': round(process.memory_info().rss / 1048576, 2), 'affinity': process.cpu_affinity()})
            except (psutil.NoSuchProcess, psutil.AccessDenied):
                pass
            try:
                child.wait(timeout=.25)
            except subprocess.TimeoutExpired:
                pass
    assert child.returncode == 0, phase + ' failed; exact log/source retained'

try:
    assert json.loads((tooling / 'dependency-lock.json').read_text(encoding='utf-8'))['passed']
    head = subprocess.check_output(['git', '-C', str(upstream), 'rev-parse', 'HEAD'], text=True).strip()
    assert head == '2f796dab146419542a7d44da9035bb3853fd6361'
    assert subprocess.run(['git', '-C', str(upstream), 'diff', '--quiet']).returncode == 0
    report['tagSoupAndroidTag'] = 'android-17.0.0_r1'
    report['tagSoupCommit'] = head
    files = [Path(__file__), Path(__file__).with_name('CompileReaderTitle.java'), Path(__file__).with_name('WordPressReaderTitle.java'), workspace / 'android17-Html.java', workspace / 'android17-SAXException.java', workspace / 'android17-InvalidParameterException.java', tooling / 'dependency-lock.json', *jars, *sorted((upstream / 'src').rglob('*.java'))]
    for source in files:
        report['sourceHashes'][str(source)] = hashlib.sha256(source.read_bytes()).hexdigest()
    shutil.copyfile(Path(__file__), out / 'build-source.py')
    for source in [Path(__file__).with_name('CompileReaderTitle.java'), Path(__file__).with_name('WordPressReaderTitle.java'), workspace / 'android17-Html.java']:
        shutil.copyfile(source, out / source.name)
    classes, generated = out / 'classes', out / 'generated'
    classes.mkdir()
    generated.mkdir()
    sax = out / 'compat/org/wordpress/reader/compat/SAXException.java'
    sax.parent.mkdir(parents=True)
    sax.write_text((workspace / 'android17-SAXException.java').read_text(encoding='utf-8').replace('package org.xml.sax;', 'package org.wordpress.reader.compat;'), encoding='utf-8')
    invalid = out / 'compat/org/teavm/classlib/java/security/TInvalidParameterException.java'
    invalid.parent.mkdir(parents=True)
    original = (workspace / 'android17-InvalidParameterException.java').read_text(encoding='utf-8')
    adapted = original.replace('package java.security;', 'package org.teavm.classlib.java.security;\nimport org.teavm.classlib.java.lang.TIllegalArgumentException;')
    adapted = adapted.replace('public class InvalidParameterException extends IllegalArgumentException', 'public class TInvalidParameterException extends TIllegalArgumentException').replace('public InvalidParameterException(', 'public TInvalidParameterException(')
    invalid.write_text(adapted, encoding='utf-8')
    annotation = out / 'compat/android/compat/annotation/UnsupportedAppUsage.java'
    annotation.parent.mkdir(parents=True)
    annotation.write_text('package android.compat.annotation; public @interface UnsupportedAppUsage {}\n', encoding='utf-8')
    metadata = classes / 'META-INF/teavm.properties'
    metadata.parent.mkdir()
    metadata.write_text('includeClass|org.xml.sax.SAXException=false\nmapClass|org.wordpress.reader.compat.SAXException=org.xml.sax.SAXException\n', encoding='utf-8')
    report['standardLibraryCompatibility'] = {'saxException': 'Exact Android17 body, mechanical package alias selected through TeaVM resource mapping instead of host JDK17 serialization-specific class', 'invalidParameterException': 'Exact Android17 body/constructors, mechanically namespace/base-class adapted to TeaVM classlib naming convention only', 'unsupportedAppUsage': 'Type-only hidden-API annotation declaration; no runtime behavior or parser logic', 'parserSourceChanged': False}
    report['generatedCompatibilitySources'] = {str(path.relative_to(out)): hashlib.sha256(path.read_bytes()).hexdigest() for path in (sax, invalid, annotation, metadata)}
    if os.name == 'nt':
        from ctypes import wintypes
        kernel = ctypes.windll.kernel32
        kernel.GetCurrentProcess.restype = wintypes.HANDLE
        kernel.SetPriorityClass.argtypes = [wintypes.HANDLE, wintypes.DWORD]
        assert kernel.SetPriorityClass(kernel.GetCurrentProcess(), 0x4000)
    own = psutil.Process()
    own.cpu_affinity([own.cpu_affinity()[-1]])
    report['affinity'] = own.cpu_affinity()
    report['availableMiBBeforeBuild'] = psutil.virtual_memory().available // 1048576
    assert report['availableMiBBeforeBuild'] >= 2048, 'Reader host compile resource window unavailable'
    with lock_path('long-term-benchmark-wordpress-reader-host-build.lock').open('a+') as lease:
        flock(lease, LOCK_EX)
        phase = report['phase'] = 'javac'
        save()
        run([java / 'javac.exe', '-J-Xmx128m', '-J-XX:ActiveProcessorCount=1', '-encoding', 'UTF-8', '-source', '8', '-target', '8', '-cp', os.pathsep.join(map(str, jars)), '-d', classes,
             *sorted((upstream / 'src').rglob('*.java')), sax, invalid, annotation, out / 'CompileReaderTitle.java', out / 'WordPressReaderTitle.java'])
        phase = report['phase'] = 'teavm'
        save()
        run([java / 'java.exe', '-Xmx256m', '-XX:ActiveProcessorCount=1', '-Dfile.encoding=UTF-8', '-cp', os.pathsep.join(map(str, [classes, *jars])), 'CompileReaderTitle', generated, classes, *jars])
        phase = report['phase'] = 'native-vector-comparison'
        source = generated / 'WordPressReaderTitle.js'
        module = generated / 'WordPressReaderTitle.mjs'
        module.write_bytes(source.read_bytes())
        native_file = ROOT / 'audits/wordpress_parallel_20261216/cookie-reader-original-android-native-v4/native-reference.json'
        script = r"""const fs=require('fs'),{pathToFileURL}=require('url');(async()=>{const module=await import(pathToFileURL(process.argv[1]).href);if(typeof module.wordPressReaderTitleText!=='function')throw Error('Reader export missing');const cases=JSON.parse(fs.readFileSync(process.argv[2],'utf8')).readerTitleVectors;console.log(JSON.stringify(cases.map(value=>({input:value.input,title:module.wordPressReaderTitleText(value.input)}))));})().catch(error=>{console.error(error);process.exitCode=1;});"""
        result = subprocess.run(['node', '--max-old-space-size=128', '-e', script, str(module), str(native_file)], capture_output=True, text=True, encoding='utf-8', timeout=30)
        (out / 'comparison.log').write_text(result.stdout + result.stderr, encoding='utf-8')
        assert result.returncode == 0, 'Generated complete parser failed to execute'
        expected = json.loads(native_file.read_text(encoding='utf-8'))['readerTitleVectors']
        actual = json.loads(result.stdout)
        assert len(expected) == len(actual) == 295
        report['differences'] = [{'index': index, 'android': left, 'generated': right} for index, (left, right) in enumerate(zip(expected, actual)) if left != right]
        report['nativeReferenceSha256'] = hashlib.sha256(native_file.read_bytes()).hexdigest()
        report['nativeReferenceCases'] = len(expected)
        report['generatedSha256'] = hashlib.sha256(source.read_bytes()).hexdigest()
        report['generatedBytes'] = source.stat().st_size
        assert not report['differences'], 'Generated parser differs from actual Android title vectors'
        report['passed'] = True
        report['phase'] = 'finished'
except BaseException as error:
    report['failedPhase'] = phase
    report['error'] = str(error)
    raise
finally:
    report['observedPeakChildRssMiB'] = max((row['rssMiB'] for row in report['resources']), default=None)
    report['singleCpuObserved'] = bool(report['resources']) and all(len(row['affinity']) == 1 for row in report['resources'])
    report['sourceInputsUnchanged'] = all(Path(path).is_file() and hashlib.sha256(Path(path).read_bytes()).hexdigest() == value for path, value in report['sourceHashes'].items())
    if not report['sourceInputsUnchanged']:
        report['passed'] = False
    save()
print(json.dumps({'passed': report['passed'], 'cases': report.get('nativeReferenceCases'), 'differences': len(report.get('differences', []))}))
