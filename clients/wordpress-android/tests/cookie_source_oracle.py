"""Execute the frozen FluxC manager and real OkHttp JavaNetCookieJar on JVM.

This is a policy/reference probe, not an Android CookieStore/native parity verdict.
"""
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
cache = Path('D:/longterm_benchmark/.tools/gradle-cache/caches/modules-2/files-2.1')
java_home = next(Path('D:/longterm_benchmark/.tools/temurin17').glob('jdk-*'))
sources = [ROOT / ('_sources/wordpress-wordpress-fluxc-android-' + version + '/fluxc/src/main/java/org/wordpress/android/fluxc/network/' + filename)
           for version in ('2530', '2551') for filename in ('OpenJdkCookieManager.java',)]
jars = [next((cache / package).glob('*/*.jar')) for package in (
    'com.squareup.okhttp3/okhttp/4.11.0', 'com.squareup.okhttp3/okhttp-urlconnection/4.9.0',
    'com.squareup.okio/okio-jvm/3.3.0', 'org.jetbrains.kotlin/kotlin-stdlib/1.9.10')]
report = {'passed': False, 'nativeClientPassed': False, 'cookiePortImplemented': False,
          'fullCookieParityPassed': False, 'sourceHashes': {},
          'boundary': 'Exact two-version FluxC OpenJdkCookieManager source + real OkHttp4.11.0 Cookie.parseAll + JavaNetCookieJar4.9.0; Java17 HttpCookie/CookieStore may differ from Android. No Harmony implementation/oracle comparison and no device use.'}
scenarios = [
    ('host-only', 'https://site.example/wp-login.php', ['session=one; Path=/'], ['https://site.example/a', 'https://sub.site.example/a', 'https://site.example:8443/a']),
    ('domain', 'https://site.example/wp-login.php', ['session=one; Domain=.site.example; Path=/'], ['https://site.example/a', 'https://sub.site.example/a', 'https://site.example.attacker.invalid/a']),
    ('public-suffix', 'https://site.co.uk/wp-login.php', ['session=one; Domain=co.uk; Path=/'], ['https://site.co.uk/a', 'https://other.co.uk/a']),
    ('unrelated-domain', 'https://site.example/wp-login.php', ['session=one; Domain=attacker.invalid; Path=/'], ['https://site.example/a', 'https://attacker.invalid/a']),
    ('path-and-default', 'https://site.example/blog/wp-login.php', ['default=one', 'login=two; Path=/blog/wp-admin'], ['https://site.example/blog/post', 'https://site.example/blog/wp-admin/a', 'https://site.example/blog/wp-admin-extra', 'https://site.example/other']),
    ('secure-http-only', 'https://site.example/a', ['secure=one; Secure; HttpOnly; Path=/', 'plain=two; Path=/'], ['https://site.example/a', 'http://site.example/a']),
    ('expiry-delete', 'https://site.example/a', ['session=one; Path=/', 'session=gone; Max-Age=0; Path=/'], ['https://site.example/a']),
    ('expired-date', 'https://site.example/a', ['old=one; Expires=Thu, 01 Jan 1970 00:00:00 GMT; Path=/', 'future=two; Expires=Tue, 19 Jan 2038 03:14:07 GMT; Path=/'], ['https://site.example/a']),
    ('duplicate-path', 'https://site.example/a', ['session=root; Path=/', 'session=admin; Path=/wp-admin'], ['https://site.example/wp-admin/a', 'https://site.example/a']),
    ('overwrite', 'https://site.example/a', ['session=one; Path=/', 'session=two; Path=/'], ['https://site.example/a']),
    ('equals-and-comma', 'https://site.example/a', ['encoded=a=b; Path=/', 'word=a,b; Path=/'], ['https://site.example/a']),
    ('local-ip', 'http://127.0.0.1:18767/a', ['session=one; Path=/'], ['http://127.0.0.1:18767/a', 'http://127.0.0.1:18779/a']),
]
harness = r'''
import java.io.*;
import java.net.*;
import java.util.*;
import java.nio.charset.StandardCharsets;
import okhttp3.*;
import org.wordpress.android.fluxc.network.OpenJdkCookieManager;
public class CookieOracle {
 public static void main(String[] args)throws Exception {
  BufferedReader input=new BufferedReader(new InputStreamReader(System.in,StandardCharsets.UTF_8));
  JavaNetCookieJar jar=null;String name="";String line;
  while((line=input.readLine())!=null){
   String[] part=line.split("\t",-1);
   if(part[0].equals("start")){name=part[1];jar=new JavaNetCookieJar(new OpenJdkCookieManager());}
   else if(part[0].equals("put")){
    HttpUrl url=HttpUrl.get(part[1]);String header=new String(Base64.getDecoder().decode(part[2]),StandardCharsets.UTF_8);
    jar.saveFromResponse(url,Cookie.parseAll(url,new Headers.Builder().add("Set-Cookie",header).build()));
   }else if(part[0].equals("get")){
    List<String> result=new ArrayList<>();for(Cookie cookie:jar.loadForRequest(HttpUrl.get(part[1])))result.add(cookie.name()+"="+cookie.value());
    String header=String.join("; ",result);
    System.out.println(name+"\t"+part[1]+"\t"+Base64.getEncoder().encodeToString(header.getBytes(StandardCharsets.UTF_8)));
   }
  }
 }
}
'''
try:
    assert sources[0].read_bytes() == sources[1].read_bytes(), 'Two source versions differ'
    package = out / 'src/org/wordpress/android/fluxc/network'
    package.mkdir(parents=True)
    shutil.copyfile(sources[0], package / sources[0].name)
    stub = out / 'src/androidx/annotation/NonNull.java'
    stub.parent.mkdir(parents=True)
    stub.write_text('package androidx.annotation; public @interface NonNull {}\n', encoding='utf-8')
    reference = out / 'src/CookieOracle.java'
    reference.write_text(harness, encoding='utf-8')
    classes = out / 'classes'
    classes.mkdir()
    cp = ';'.join(map(str, jars))
    compiled = subprocess.run([str(java_home / 'bin/javac.exe'), '-J-Xmx64m', '-J-XX:ActiveProcessorCount=1', '-encoding', 'UTF-8', '-cp', cp, '-d', str(classes), str(stub), str(package / sources[0].name), str(reference)], capture_output=True, text=True, encoding='utf-8', timeout=45)
    (out / 'compile.log').write_text(compiled.stdout + compiled.stderr, encoding='utf-8')
    assert compiled.returncode == 0, 'Source oracle compilation failed'
    lines = []
    for name, url, headers, queries in scenarios:
        lines.append('start\t' + name)
        lines.extend('put\t' + url + '\t' + base64.b64encode(header.encode()).decode() for header in headers)
        lines.extend('get\t' + query for query in queries)
    (out / 'scenarios.json').write_text(json.dumps(scenarios, indent=2) + '\n', encoding='utf-8')
    result = subprocess.run([str(java_home / 'bin/java.exe'), '-Xmx64m', '-XX:ActiveProcessorCount=1', '-cp', str(classes) + ';' + cp, 'CookieOracle'], input='\n'.join(lines) + '\n', capture_output=True, text=True, encoding='utf-8', timeout=30)
    (out / 'reference.log').write_text(result.stdout + result.stderr, encoding='utf-8')
    assert result.returncode == 0, 'Source cookie oracle failed'
    vectors = []
    for line in result.stdout.splitlines():
        name, url, encoded = line.split('\t')
        vectors.append({'case': name, 'url': url, 'cookie': base64.b64decode(encoded).decode()})
    assert len(vectors) == sum(len(row[3]) for row in scenarios)
    (out / 'vectors.json').write_text(json.dumps(vectors, indent=2) + '\n', encoding='utf-8')
    report.update(passed=True, cases=len(scenarios), queries=len(vectors), sameTwoVersionManager=True)
finally:
    for source in [Path(__file__), *sources, *jars]:
        report['sourceHashes'][str(source)] = hashlib.sha256(source.read_bytes()).hexdigest()
    (out / 'report.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
print(json.dumps({'passed': report['passed'], 'queries': report.get('queries', 0)}))
