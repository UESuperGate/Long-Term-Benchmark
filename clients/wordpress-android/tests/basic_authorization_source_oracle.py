"""Compare production Basic header bytes against actual pinned OkHttp Credentials.basic."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[3]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence', type=Path, required=True)
args = parser.parse_args()
out = args.evidence.resolve()
out.mkdir(parents=True, exist_ok=False)
cache = ROOT.parent / '.tools/gradle-cache/caches/modules-2/files-2.1'
jars = [next((cache / value).glob('*/*.jar')) for value in (
    'com.squareup.okhttp3/okhttp/4.11.0', 'com.squareup.okio/okio-jvm/3.3.0', 'org.jetbrains.kotlin/kotlin-stdlib/1.9.10')]
java = ROOT.parent / '.tools/temurin17/jdk-17.0.21.1+2/bin/java.exe'
cases = [{'username': name, 'password': password} for name, password in [
    ('owner', 'application password'), ('caf\u00e9', '\u00fcber'), ('\u00ff', '\u0100'),
    ('\u4e2d\u6587', 'secret'), ('owner', '\u20ac'), ('owner', '\U0001f600'),
    ('\U0001f600owner', '\U0001f600'), ('owner', '\ud83d'), ('owner', '\ude00'),
    ('owner', '\ud83dA\ude00'), ('owner', '\ud83d\ude00\ud83d\ude00'),
    ('\u0000', '\u0080\u009f'), ('colon:name', 'p:a:ss'), ('', ''),
    ('owner', '\u00a0\u00e9\u0100\u4e2d\U0001f600end')]]
harness = r'''
import java.io.*;
import java.util.*;
import java.nio.*;
import java.nio.charset.StandardCharsets;
import okhttp3.Credentials;
class BasicOracle {
 static String decode(String encoded){ByteBuffer data=ByteBuffer.wrap(Base64.getDecoder().decode(encoded));char[] chars=new char[data.remaining()/2];for(int i=0;i<chars.length;i++)chars[i]=data.getChar();return new String(chars);}
 public static void main(String[] args)throws Exception {
  BufferedReader input=new BufferedReader(new InputStreamReader(System.in,StandardCharsets.US_ASCII));String line;
  while((line=input.readLine())!=null){String[] fields=line.split("\t",-1);System.out.println(Credentials.basic(decode(fields[0]),decode(fields[1])));}
 }
}
'''
reference = out / 'BasicOracle.java'
reference.write_text(harness, encoding='utf-8')
core = ROOT / 'clients/wordpress-android/harmony/entry/src/main/ets/core/SiteRest.ts'
report = {'passed': False, 'nativePassed': False, 'formalFourWayPassed': False,
          'boundary': 'Actual OkHttp4.11.0 Credentials.basic default ISO-8859-1 with cached Okio3.3.0/JVM17; production SiteRest encoder executed unchanged on Node. No HTTP request/device. Non-Latin1 replacement and surrogate consumption are observed rather than assumed UTF8.',
          'sourceHashes': {}, 'differences': []}
try:
    (out / 'cases.json').write_text(json.dumps(cases, ensure_ascii=True, indent=2) + '\n', encoding='utf-8')
    lines = ['\t'.join(base64.b64encode(case[key].encode('utf-16-be', errors='surrogatepass')).decode() for key in ('username', 'password')) for case in cases]
    result = subprocess.run([str(java), '-Xmx64m', '-XX:ActiveProcessorCount=1', '-cp', ';'.join(map(str, jars)), str(reference)], input='\n'.join(lines) + '\n', capture_output=True, text=True, encoding='utf-8', timeout=30)
    (out / 'reference.log').write_text(result.stdout + result.stderr, encoding='utf-8')
    assert result.returncode == 0
    expected = result.stdout.splitlines()
    script = r"""const fs=require('fs'),path=require('path'),ts=require('C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor/node_modules/typescript');const cache=new Map();function load(file){if(cache.has(file))return cache.get(file);const out={};cache.set(file,out);new Function('exports','require',ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText)(out,name=>load(path.resolve(path.dirname(file),name+'.ts')));return out;}const subject=load(process.argv[1]);console.log(JSON.stringify(JSON.parse(fs.readFileSync(process.argv[2],'utf8')).map(value=>subject.basicAuthorization(value.username,value.password))));"""
    actual_run = subprocess.run(['node', '--max-old-space-size=128', '-e', script, str(core), str(out / 'cases.json')], capture_output=True, text=True, encoding='utf-8', timeout=30)
    assert actual_run.returncode == 0
    actual = json.loads(actual_run.stdout)
    assert len(expected) == len(actual) == len(cases)
    (out / 'actual.json').write_text(json.dumps(actual, indent=2) + '\n', encoding='utf-8')
    report['differences'] = [{'index': index, 'originalOkHttp': original, 'production': port} for index, (original, port) in enumerate(zip(expected, actual)) if original != port]
    report.update(passed=not report['differences'], cases=len(cases))
finally:
    for source in [Path(__file__), core, *jars]:
        report['sourceHashes'][str(source)] = hashlib.sha256(source.read_bytes()).hexdigest()
    shutil.copyfile(core, out / 'SiteRest.ts')
    (out / 'report.json').write_text(json.dumps(report, ensure_ascii=True, indent=2) + '\n', encoding='utf-8')
print(json.dumps({'passed': report['passed'], 'cases': report.get('cases'), 'differences': len(report['differences'])}))
raise SystemExit(0 if report['passed'] else 1)
