"""Prepare (never build/run) a frozen real-Android Cookie/Reader-title reference."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import zipfile

ROOT = Path(__file__).resolve().parents[3]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--project', required=True, type=Path)
parser.add_argument('--evidence', required=True, type=Path)
parser.add_argument('--extended-reader',action='store_true',help='Add independent cookie-stage and original Reader excerpt observations')
parser.add_argument('--reader-slug',action='store_true',help='Add unchanged ReaderUtils methods using actual Android URI and Unicode regex')
args = parser.parse_args()
project, out = args.project.resolve(), args.evidence.resolve()
assert project.parent == ROOT / 'work' and project.name.startswith('wordpress-parallel-')
project.mkdir(parents=True, exist_ok=False)
out.mkdir(parents=True, exist_ok=False)
package = 'org.wordpress.reference.cookiehtml237'
cache = ROOT.parent / '.tools/gradle-cache/caches/modules-2/files-2.1'
coordinates = ['com.squareup.okhttp3/okhttp/4.11.0', 'com.squareup.okhttp3/okhttp-urlconnection/4.9.0',
               'com.squareup.okio/okio-jvm/3.3.0', 'org.jetbrains.kotlin/kotlin-stdlib/1.9.10',
               'org.apache.commons/commons-text/1.10.0', 'org.apache.commons/commons-lang3/3.12.0']
sources = {}
for version in ('2530', '2551'):
    source = ROOT / ('_sources/wordpress-wordpress-fluxc-android-' + version + '/fluxc/src/main/java/org/wordpress/android/fluxc/network/OpenJdkCookieManager.java')
    sources[str(source.relative_to(ROOT))] = hashlib.sha256(source.read_bytes()).hexdigest()
    if version == '2530':
        destination = project / 'src/org/wordpress/android/fluxc/network/OpenJdkCookieManager.java'
        destination.parent.mkdir(parents=True)
        destination.write_bytes(source.read_bytes())
assert len(set(sources.values())) == 1
for coordinate in coordinates:
    jar = next((cache / coordinate).glob('*/*.jar'))
    target = project / 'libs' / jar.name
    target.parent.mkdir(exist_ok=True)
    shutil.copyfile(jar, target)
    sources[str(jar)] = hashlib.sha256(jar.read_bytes()).hexdigest()
utils_aar = next((cache / 'org.wordpress/utils/3.10.0').glob('*/*.aar'))
with zipfile.ZipFile(utils_aar) as archive:
    utils_classes = archive.read('classes.jar')
assert utils_classes == (ROOT / '_sources/wordpress-utils-3.10.0/classes.jar').read_bytes()
(project / 'libs/wordpress-utils-3.10.0.jar').write_bytes(utils_classes)
sources[str(utils_aar)] = hashlib.sha256(utils_aar.read_bytes()).hexdigest()
url_source_hashes = []
for version in ('236', '237'):
    source = ROOT / ('_sources/wordpress-cloud-fixture-' + version + '-20261216/WordPress/src/main/java/org/wordpress/android/util/WPUrlUtils.java')
    sources[str(source.relative_to(ROOT))] = hashlib.sha256(source.read_bytes()).hexdigest()
    url_source_hashes.append(hashlib.sha256(source.read_bytes()).hexdigest())
    if version == '236':
        target = project / 'src/org/wordpress/android/util/WPUrlUtils.java'
        target.parent.mkdir(parents=True)
        target.write_bytes(source.read_bytes())
assert len(set(url_source_hashes)) == 1
date_methods = {}
for version in ('236', '237'):
    source = ROOT / ('_sources/wordpress-cloud-fixture-' + version + '-20261216/WordPress/src/main/java/org/wordpress/android/ui/stats/refresh/utils/StatsDateUtils.kt')
    data = source.read_text(encoding='utf-8')
    methods = []
    for name in ('getWeekDay', 'getHour'):
        start = data.index('fun ' + name + '(')
        opening = data.index('{', start)
        balance, end = 1, opening + 1
        while balance:
            balance += (data[end] == '{') - (data[end] == '}')
            end += 1
        methods.append(data[start:end])
    date_methods[version] = methods
    sources[str(source.relative_to(ROOT))] = hashlib.sha256(source.read_bytes()).hexdigest()
    destination = project / ('source-reference/' + version + '-StatsDateUtils.kt')
    destination.parent.mkdir(exist_ok=True)
    destination.write_bytes(source.read_bytes())
assert date_methods['236'] == date_methods['237']
# Type-only adapters for unrelated terms-of-service helper, never called by the
# unchanged source URL predicates. Android Context remains the real OS class.
(project / 'src/org/wordpress/android/Constants.java').write_text('package org.wordpress.android; public final class Constants { public static final String URL_TOS="https://wordpress.com/tos/"; }\n', encoding='utf-8')
stub = project / 'src/androidx/annotation/NonNull.java'
stub.parent.mkdir(parents=True)
stub.write_text('package androidx.annotation; public @interface NonNull {}\n', encoding='utf-8')
assets = project / 'assets'
assets.mkdir()
shutil.copyfile(ROOT / 'audits/wordpress_parallel_20261216/cookie-manager-source-oracle-v2/scenarios.json', assets / 'cookie-cases.json')
if args.extended_reader:
    cases=json.loads((assets/'cookie-cases.json').read_text(encoding='utf-8'))
    for name,header in [('secure-only','one=secure; Secure; Path=/'),('httponly-only','one=http; HttpOnly; Path=/'),('both-attributes','one=both; Secure; HttpOnly; Path=/'),('both-order','one=reverse; HttpOnly; Secure; Path=/')]:
        cases.append([name,'https://site.example/a',[header],['https://site.example/a','http://site.example/a','https://sub.site.example/a']])
    (assets/'cookie-cases.json').write_text(json.dumps(cases,indent=2)+'\n',encoding='utf-8')
shutil.copyfile(ROOT / 'clients/wordpress-android/vendor/html-text/cases.json', assets / 'title-cases.json')
image_cases = [{'url': url, 'privateSite': private, 'blogHttps': secure, 'tokenPresent': token}
               for url in ['https://site.wordpress.com/photo.jpg?size=100', 'http://site.wordpress.com/photo.PNG',
                           'https://wordpress.com/a.jpeg', 'https://site.wordpress.com.attacker.invalid/a.jpg',
                           'https://attackerwordpress.com/a.jpg', 'https://i0.wp.com/a.jpg',
                           'https://public-api.wordpress.com/wpcom/v2/sites/701/atomic-auth-proxy/file?url=public',
                           'https://site.wordpress.com/a.jpg#fragment', 'https://site.wordpress.com/a.webp',
                           'https://SITE.WORDPRESS.COM/a.jpg', 'https://site.wordpress.com/a.png?size=1#fragment']
               for private, secure, token in [(True, True, True), (False, True, True), (True, False, True), (True, True, False)]]
(assets / 'private-image-cases.json').write_text(json.dumps(image_cases, indent=2) + '\n', encoding='utf-8')
licenses = assets / 'licenses'
licenses.mkdir()
shutil.copyfile(ROOT / '_sources/wordpress-wordpress-fluxc-android-2551/LICENSE.md', licenses / 'FluxC-GPL-2.0.md')
shutil.copyfile(ROOT / 'clients/wordpress-android/harmony/entry/src/main/resources/rawfile/licenses/wordpress-html-text/commons-text-LICENSE.txt', licenses / 'Apache-2.0.txt')
shutil.copyfile(ROOT / 'clients/wordpress-android/harmony/entry/src/main/resources/rawfile/licenses/wordpress-html-text/commons-text-NOTICE.txt', licenses / 'commons-text-NOTICE.txt')
(licenses / 'dependencies.json').write_text(json.dumps({'originalManager': {'project': 'WordPress-FluxC-Android', 'versions': ['2.53.0', '2.55.1'], 'license': 'GPL-2.0'}, 'jars': [{'coordinate': coordinate, 'license': 'Apache-2.0'} for coordinate in coordinates], 'referenceSource': 'Original OpenJdkCookieManager.java is packaged as frozen input and retains its upstream source reference; harness title body is bound to ReaderPost/JSONUtils/HtmlUtils sources and bytecode separately.'}, indent=2) + '\n', encoding='utf-8')
activity = r'''
package org.wordpress.reference.cookiehtml237;
import android.app.Activity;
import android.os.Bundle;
import android.widget.TextView;
import java.io.*;
import java.util.*;
import java.nio.charset.StandardCharsets;
import okhttp3.*;
import org.json.*;
import org.wordpress.android.util.JSONUtils;
import org.wordpress.android.util.HtmlUtils;
import org.wordpress.android.util.UrlUtils;
import org.wordpress.android.util.WPUrlUtils;
import org.wordpress.android.fluxc.network.OpenJdkCookieManager;
public class MainActivity extends Activity {
 private TextView label;
 public void onCreate(Bundle state){super.onCreate(state);label=new TextView(this);label.setText("Running original Android Cookie/Reader references");setContentView(label);new Thread(()->runReference(),"wordpress-cookie-html-reference").start();}
 private String asset(String name)throws Exception {try(InputStream input=getAssets().open(name);ByteArrayOutputStream output=new ByteArrayOutputStream()){byte[] buffer=new byte[8192];int n;while((n=input.read(buffer))!=-1)output.write(buffer,0,n);return output.toString("UTF-8");}}
 @SuppressWarnings("deprecation") private void runReference(){
  JSONObject result=new JSONObject();
  try{
   JSONArray cases=new JSONArray(asset("cookie-cases.json")),vectors=new JSONArray();
   for(int i=0;i<cases.length();i++){
    JSONArray test=cases.getJSONArray(i);String name=test.getString(0);HttpUrl origin=HttpUrl.get(test.getString(1));
    JavaNetCookieJar jar=new JavaNetCookieJar(new OpenJdkCookieManager());
    JSONArray headers=test.getJSONArray(2),queries=test.getJSONArray(3);
    for(int j=0;j<headers.length();j++)jar.saveFromResponse(origin,Cookie.parseAll(origin,new Headers.Builder().add("Set-Cookie",headers.getString(j)).build()));
    for(int j=0;j<queries.length();j++){
     String url=queries.getString(j);List<String> cookies=new ArrayList<>();
     for(Cookie cookie:jar.loadForRequest(HttpUrl.get(url)))cookies.add(cookie.name()+"="+cookie.value());
     vectors.put(new JSONObject().put("case",name).put("url",url).put("cookie",String.join("; ",cookies)));
    }
   }
   JSONArray inputs=new JSONArray(asset("title-cases.json")),titles=new JSONArray();
   for(int i=0;i<inputs.length();i++){
    String raw=inputs.getString(i);JSONObject vector=new JSONObject().put("input",raw);
    try{
     // ReaderPost.fromJson -> JSONUtils.getStringDecoded (CommonsText HTML4),
     // then only when both angle brackets occur -> HtmlUtils.stripHtml:
     // Android Html.fromHtml(str).toString().trim(). No Stats Jsoup substitute.
     String title=JSONUtils.getStringDecoded(new JSONObject().put("title",raw),"title");
     if(!title.isEmpty()&&title.contains("<")&&title.contains(">"))title=HtmlUtils.stripHtml(title);
     vector.put("title",title);
    }catch(Throwable error){vector.put("errorClass",error.getClass().getName());}
    titles.put(vector);
   }
   JSONArray imageInputs=new JSONArray(asset("private-image-cases.json")),images=new JSONArray();
   for(int i=0;i<imageInputs.length();i++){
    JSONObject value=imageInputs.getJSONObject(i),vector=new JSONObject(value.toString());
    boolean eligible=value.getBoolean("privateSite")&&value.getBoolean("blogHttps")&&UrlUtils.isImageUrl(value.getString("url"));
    String upgraded=eligible?UrlUtils.makeHttps(value.getString("url")):value.getString("url");
    boolean authorized=false;
    if(eligible)authorized=WPUrlUtils.safeToAddWordPressComAuthToken(new java.net.URL(upgraded))&&value.getBoolean("tokenPresent");
    vector.put("eligible",eligible).put("requestedUrl",upgraded).put("attachBearer",authorized);images.put(vector);
   }
   JSONArray days=new JSONArray(),hours=new JSONArray();
   int[] weekday={Calendar.MONDAY,Calendar.TUESDAY,Calendar.WEDNESDAY,Calendar.THURSDAY,Calendar.FRIDAY,Calendar.SATURDAY,Calendar.SUNDAY};
   for(String language:new String[]{"en-US","fr-FR","de-DE","zh-Hans","ka-GE"}){
    Locale locale=Locale.forLanguageTag(language);
    android.content.res.Configuration config=new android.content.res.Configuration(getResources().getConfiguration());config.setLocale(locale);
    android.content.Context context=createConfigurationContext(config);
    boolean use24=android.text.format.DateFormat.is24HourFormat(context);
    for(int day=0;day<7;day++){
     Calendar calendar=Calendar.getInstance();calendar.setFirstDayOfWeek(Calendar.MONDAY);calendar.setTimeInMillis(System.currentTimeMillis());calendar.set(Calendar.DAY_OF_WEEK,weekday[day]);
     java.text.SimpleDateFormat formatter=new java.text.SimpleDateFormat("EEEE",locale);
     String text=kotlin.text.StringsKt.capitalize(formatter.format(calendar.getTime()),locale);
     days.put(new JSONObject().put("locale",language).put("day",day).put("weekday",text));
    }
    for(int hour:new int[]{0,1,9,12,14,23}){
     // Exact getHour source body with its injected ContextProvider resolved to
     // a real locale ConfigurationContext; OS12/24 preference is read unchanged.
     java.text.DateFormat formatter=android.text.format.DateFormat.getTimeFormat(context);
     Calendar calendar=Calendar.getInstance();calendar.set(Calendar.HOUR_OF_DAY,hour);calendar.set(Calendar.MINUTE,0);
     hours.put(new JSONObject().put("locale",language).put("hour",hour).put("use24Hours",use24).put("text",formatter.format(calendar.getTime())));
    }
   }
   result.put("completed",true).put("cookieVectors",vectors).put("readerTitleVectors",titles).put("privateImageVectors",images)
    .put("weekdayVectors",days).put("hourVectors",hours)
    .put("androidSdk",android.os.Build.VERSION.SDK_INT).put("androidRelease",android.os.Build.VERSION.RELEASE)
    .put("fullClientParityPassed",false);
  }catch(Throwable error){try{result.put("completed",false).put("errorClass",error.getClass().getName()).put("error",String.valueOf(error.getMessage()));}catch(Exception ignored){}}
  try{
   File temporary=new File(getFilesDir(),"reference.tmp"),target=new File(getFilesDir(),"reference.json");
   try(FileOutputStream output=new FileOutputStream(temporary)){output.write(result.toString(2).getBytes(StandardCharsets.UTF_8));}
   if(!temporary.renameTo(target))throw new IOException("Could not commit reference report");
   final boolean complete=result.optBoolean("completed");runOnUiThread(()->label.setText(complete?"Original Android references completed":"Original Android reference failed"));
  }catch(Exception failure){runOnUiThread(()->label.setText("Could not save reference evidence"));}
 }
}
'''
if args.extended_reader:
    activity=activity.replace('JavaNetCookieJar jar=new JavaNetCookieJar(new OpenJdkCookieManager());','OpenJdkCookieManager manager=new OpenJdkCookieManager();JavaNetCookieJar jar=new JavaNetCookieJar(manager);')
    activity=activity.replace('vector.put("title",title);','vector.put("title",title);\n     vector.put("excerpt",HtmlUtils.fastStripHtml(raw).trim());')
    activity=activity.replace('JSONArray cases=new JSONArray(asset("cookie-cases.json")),vectors=new JSONArray();','JSONArray stages=new JSONArray();\n   JSONArray cases=new JSONArray(asset("cookie-cases.json")),vectors=new JSONArray();')
    stage='''JSONArray stored=new JSONArray();
    for(java.net.HttpCookie item:manager.getCookieStore().getCookies())stored.put(new JSONObject().put("serialized",item.toString()).put("secure",item.getSecure()).put("httpOnly",item.isHttpOnly()).put("domain",item.getDomain()).put("path",item.getPath()).put("version",item.getVersion()).put("expired",item.hasExpired()));
    stages.put(new JSONObject().put("case",name).put("stored",stored));
    for(int j=0;j<queries.length();j++){'''
    activity=activity.replace('for(int j=0;j<queries.length();j++){',stage)
    activity=activity.replace('.put("cookieVectors",vectors)','.put("cookieVectors",vectors).put("cookieStages",stages)')

slug_binding=None
if args.reader_slug:
    methods=[]
    for version in ('236','237'):
        source=ROOT/f'_sources/wordpress-cloud-fixture-{version}-20261216/WordPress/src/main/java/org/wordpress/android/ui/reader/utils/ReaderUtils.java'
        data=source.read_text(encoding='utf-8');original=[]
        for signature in ('public static String sanitizeWithDashes(final String title)','private static boolean isValidUrlEncodedString(String title)'):
            start=data.index(signature);end=data.index('{',start)+1;balance=1
            while balance:
                balance+=(data[end]=='{')-(data[end]=='}');end+=1
            original.append(data[start:end])
        methods.append(original);sources[str(source.relative_to(ROOT))]=hashlib.sha256(source.read_bytes()).hexdigest()
        shutil.copyfile(source,project/f'source-reference/{version}-ReaderUtils.java')
    assert methods[0]==methods[1]
    generated=ROOT/'clients/wordpress-android/harmony/entry/src/main/ets/core/vendor/WordPressReaderSlug.js'
    slug_binding={'methodBodiesUnchanged':True,'methodSha256':[hashlib.sha256(x.encode()).hexdigest() for x in methods[0]],'generatedModuleSha256':hashlib.sha256(generated.read_bytes()).hexdigest(),'actualAndroidParityPassed':False,'boundary':'Original ReaderUtils methods with real Android java.net.URI and java.util.regex. Component only, not original full Reader UI.'}
    original_inputs=ROOT/'audits/wordpress_parallel_20261216/reader-slug-original-codegen-v3/inputs.txt'
    shutil.copyfile(original_inputs,assets/'reader-slug-inputs.txt');slug_binding['inputSha256']=hashlib.sha256(original_inputs.read_bytes()).hexdigest()
    helper=project/('src/'+package.replace('.','/')+'/ReaderSlug.java');helper.parent.mkdir(parents=True,exist_ok=True)
    helper.write_text('package '+package+';\nimport java.net.URI;\npublic final class ReaderSlug {\n'+'\n'.join(methods[0])+'\n}\n',encoding='utf-8')
    code=r'''JSONArray slugVectors=new JSONArray();
   String[] slugInputs=asset("reader-slug-inputs.txt").split("\n");
   for(String encoded:slugInputs){
    byte[] raw=android.util.Base64.decode(encoded,android.util.Base64.DEFAULT);char[] chars=new char[raw.length/2];
    for(int i=0;i<chars.length;i++)chars[i]=(char)((raw[i*2]&255)|((raw[i*2+1]&255)<<8));
    String resultSlug=ReaderSlug.sanitizeWithDashes(new String(chars));byte[] encodedOutput=new byte[resultSlug.length()*2];
    for(int i=0;i<resultSlug.length();i++){encodedOutput[i*2]=(byte)resultSlug.charAt(i);encodedOutput[i*2+1]=(byte)(resultSlug.charAt(i)>>>8);}
    slugVectors.put(new JSONObject().put("inputBase64",encoded).put("outputBase64",android.util.Base64.encodeToString(encodedOutput,android.util.Base64.NO_WRAP)));
   }
   result.put("readerSlugVectors",slugVectors);
   result.put("completed",true)'''
    assert activity.count('result.put("completed",true)')==1;activity=activity.replace('result.put("completed",true)',code)
destination = project / ('src/' + package.replace('.', '/') + '/MainActivity.java')
destination.parent.mkdir(parents=True,exist_ok=True)
destination.write_text(activity.strip() + '\n', encoding='utf-8')
(project / 'AndroidManifest.xml').write_text('''<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="''' + package + '''"><uses-sdk android:minSdkVersion="26" android:targetSdkVersion="35"/><application android:label="WordPress original references" android:theme="@android:style/Theme.Material.Light.NoActionBar" android:debuggable="true" android:allowBackup="false"><activity android:name=".MainActivity" android:exported="true"><intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent-filter></activity></application></manifest>\n''', encoding='utf-8')
binding = {'package': package, 'prepared': True, 'built': False, 'nativePassed': False,
           'sourceHashes': sources, 'resourceIsolation': {'maxHeapMiB': 768, 'maxWorkers': 1,
           'kotlinCompiler': 'in-process', 'projectOutput': str(project.relative_to(ROOT)),
           'dependencyResolution': 'Frozen copied cached real JARs; no Gradle or download'},
           'libraryBoundary': 'OkHttp4.11.0 + JavaNetCookieJar4.9.0 + cached Okio3.3.0. OkHttp4.11 declares3.2.0; no3.2 JAR cached. This reference harness dependency choice is explicit and not a claim about every full APK resolved runtime.',
           'cookieBoundary': 'Exact identical FluxC2.53/2.55 manager source, real Android HttpCookie/CookieStore and real OkHttp Cookie.parseAll/JavaNetCookieJar; no network request or product state substitution.',
           'readerTitleBoundary': 'Original JSONUtils CommonsText HTML4 decode then conditional original Android Html.fromHtml/trim body; does not replace full Reader UI/body/media/actions or four roles.',
           'actualUtilsDependency': 'Verified classes.jar from cached original org.wordpress:utils:3.10.0 AAR. JSONUtils/HtmlUtils/UrlUtils/LanguageUtils are original binary methods; WPUrlUtils.java is unchanged source with a type-only Constants adapter for an uncalled terms helper.',
           'privateImageBoundary': 'Exact original ReaderWebView eligibility/upgrade/WPUrlUtils bearer predicate with real Android Uri and original Utils methods; synthetic token-presence Boolean only. No image network fetch, actual private-site credential or complete media claim.',
           'dateFormattingBoundary': 'Source-identical getWeekDay/getHour bodies transcribed to Java, original Kotlin1.9.10 capitalize and real Android DateFormat/ICU. ContextProvider/LocaleManager injected via real per-locale ConfigurationContext, without changing global OS locale/12-24 settings. Records real is24HourFormat with each vector; component/reference proof only, not full UI.',
           'extendedReader':args.extended_reader, 'readerSlug':slug_binding, 'harnessInputManifest': []}
binding['harnessInputManifest'] = [{'path': str(p.relative_to(project)).replace('\\', '/'), 'sha256': hashlib.sha256(p.read_bytes()).hexdigest()} for p in sorted(project.rglob('*')) if p.is_file()]
(project / 'source-binding.json').write_text(json.dumps(binding, indent=2) + '\n', encoding='utf-8')
shutil.copyfile(Path(__file__), out / 'prepare-source.py')
shutil.copyfile(project / 'source-binding.json', out / 'source-binding.json')
(out / 'report.json').write_text(json.dumps({'passed': False, 'prepared': True, 'built': False, 'nativePassed': False, 'package': package, 'project': str(project), 'sourceBindingSha256': hashlib.sha256((project / 'source-binding.json').read_bytes()).hexdigest()}, indent=2) + '\n', encoding='utf-8')
print(json.dumps({'prepared': True, 'built': False, 'package': package}))
