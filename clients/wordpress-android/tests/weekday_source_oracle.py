"""Independent JVM vectors for the pinned getWeekDay source method, not getHour."""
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
reference = ROOT / 'work/wordpress-parallel-weekday-source-oracle-20261216-v1/WeekdayOracle.java'
java = next(Path('D:/longterm_benchmark/.tools/temurin17').rglob('java.exe'))
jar = next(Path('D:/longterm_benchmark/.tools/gradle-cache/caches/modules-2/files-2.1/org.jetbrains.kotlin/kotlin-stdlib/1.9.10').glob('*/*.jar'))
locales = ['en-US', 'fr-FR', 'de-DE', 'zh-Hans', 'ka-GE']
report = {'passed': False, 'nativeClientPassed': False, 'independentSourceWeekdayVectors': True,
          'androidHourLocaleParityPassed': False, 'fullLocaleParity': False,
          'boundary': 'Source-derived getWeekDay JVM body with original Kotlin1.9.10 capitalize; explicit UTC anchor replaces irrelevant current date. Java17 locale data is not Android ICU. getHour/Android DateFormat is excluded.',
          'sourceHashes': {}, 'differences': []}
try:
    result = subprocess.run([str(java), '-Xmx64m', '-XX:ActiveProcessorCount=1', '-cp', str(jar), str(reference), *locales],
                            capture_output=True, text=True, encoding='utf-8', timeout=30)
    (out / 'reference.log').write_text(result.stdout + result.stderr, encoding='utf-8')
    assert result.returncode == 0, 'Original weekday-method JVM reference failed'
    expected = []
    for line in result.stdout.splitlines():
        locale, day, encoded = line.split('\t')
        expected.append({'locale': locale, 'day': int(day), 'weekday': base64.b64decode(encoded).decode()})
    assert len(expected) == len(locales) * 7
    (out / 'expected.json').write_text(json.dumps(expected, ensure_ascii=True), encoding='utf-8')
    script = """const fs=require('fs'),ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');const exportsForTest={};new Function('exports',ts.transpileModule(fs.readFileSync(process.argv[1],'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(exportsForTest);const cases=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));console.log(JSON.stringify(cases.map(item=>({...item,weekday:exportsForTest.statsPopularDay(item.day,item.locale)}))));"""
    core = ROOT / 'clients/wordpress-android/harmony/entry/src/main/ets/core/StatsFormatting.ts'
    result = subprocess.run(['node', '--max-old-space-size=128', '-e', script, str(core), str(out / 'expected.json')],
                            capture_output=True, text=True, encoding='utf-8', timeout=30)
    assert result.returncode == 0, 'Production formatter failed'
    actual = json.loads(result.stdout)
    (out / 'actual.json').write_text(json.dumps(actual, ensure_ascii=True, indent=2), encoding='utf-8')
    report['differences'] = [{'locale': left['locale'], 'day': left['day'], 'originalJvm': left['weekday'], 'actual': right['weekday']}
                             for left, right in zip(expected, actual) if left != right]
    report['cases'] = len(expected)
    report['passed'] = not report['differences']
finally:
    for path in [Path(__file__), reference, jar, ROOT / 'clients/wordpress-android/harmony/entry/src/main/ets/core/StatsFormatting.ts']:
        report['sourceHashes'][str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
        shutil.copyfile(path, out / path.name)
    for version in ('236', '237'):
        directory = ROOT / ('_sources/wordpress-cloud-fixture-' + version + '-20261216/WordPress/src/main/java/org/wordpress/android')
        date_source = directory / 'ui/stats/refresh/utils/StatsDateUtils.kt'
        extension_source = directory / 'util/extensions/StringExtensions.kt'
        for source in (date_source, extension_source):
            report['sourceHashes'][str(source)] = hashlib.sha256(source.read_bytes()).hexdigest()
            shutil.copyfile(source, out / (version + '-' + source.name))
    (out / 'report.json').write_text(json.dumps(report, ensure_ascii=True, indent=2) + '\n', encoding='utf-8')
print(json.dumps({'passed': report['passed'], 'differences': report['differences']}, ensure_ascii=True))
raise SystemExit(0 if report['passed'] else 1)
