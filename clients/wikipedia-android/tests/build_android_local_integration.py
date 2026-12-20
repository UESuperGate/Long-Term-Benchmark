"""Build complete pinned Android source with audited loopback/package bindings only."""
import argparse,hashlib,json,os,pathlib,shutil,subprocess,sys,tarfile
import psutil
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--output',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--bundle',default='org.wikipedia.integration');p.add_argument('--role',choices=['first_version','task04_base','task04_final'],default='first_version')
p.add_argument('--include-french-loopback',action='store_true',help='Anonymous canonical French fixture on separate localhost:81 authority; English login stays localhost:80')
p.add_argument('--include-subscription-probe',action='store_true',help='Also compile the real final Saved UI/Room subscription AndroidTest APK')
p.add_argument('--prepare-only',action='store_true')
p.add_argument('--min-available-mib',type=int,default=4096)
a=p.parse_args()
assert not a.include_subscription_probe or a.role=='task04_final'
assert a.bundle.startswith('org.wikipedia.integration') and all(c.isalnum() or c=='.' for c in a.bundle)
source=ROOT/'_sources/wikipedia-baseline-50566';target=a.output.resolve();out=a.evidence.resolve();commit={'first_version':'6a085362ecf74ff69a3abf689038ba2882976c07','task04_base':'8b7427f178b619aeb585fbcbb8a02e5ea0f0b68c','task04_final':'12d1dd2bffea3db7ead5a69b2025bcbf287fe64d'}[a.role]
assert target.is_relative_to(ROOT/'_sources') and not target.exists();out.mkdir(parents=True,exist_ok=False)
assert subprocess.check_output(['git','-C',str(source),'rev-parse',commit+'^{commit}'],text=True).strip()==commit
archive=out/'source.tar';subprocess.run(['git','-C',str(source),'archive','--format=tar','-o',str(archive),commit],check=True)
target.mkdir()
with tarfile.open(archive) as tar:tar.extractall(target,filter='data')
changes=[]
def replace(relative,old,new):
 f=target/relative;s=f.read_text(encoding='utf8');assert s.count(old)==1,(relative,s.count(old));before=hashlib.sha256(f.read_bytes()).hexdigest();f.write_text(s.replace(old,new),encoding='utf8');changes.append({'file':relative,'before':before,'after':hashlib.sha256(f.read_bytes()).hexdigest(),'old':old,'new':new})
replace('app/build.gradle',"applicationId 'org.wikipedia'","applicationId '"+a.bundle+"'")
replace('app/google-services.json','"package_name": "org.wikipedia"','"package_name": "'+a.bundle+'"')
replace('app/src/main/res/values/strings_no_translate.xml','>org.wikimedia</string>','>'+a.bundle.replace('org.wikipedia','org.wikimedia')+'</string>')
# Use localhost (not 127.0.0.1): Chromium HTTPS-First upgrades bare IP http://127.0.0.1 to :443.
# localhost remains cleartext-eligible behind adb reverse tcp:80 -> host MediaWiki.
replace('app/src/main/java/org/wikipedia/WikipediaApp.kt','defaultWikiSite = WikiSite.forLanguageCode(lang)','defaultWikiSite = WikiSite("http://localhost", "en")')
replace('app/src/main/java/org/wikipedia/dataclient/WikiSite.kt','fun forLanguageCode(languageCode: String): WikiSite {','fun forLanguageCode(languageCode: String): WikiSite {\n            if (languageCode == "en") return WikiSite("http://localhost", "en")')
# The frozen Room converter stores only authority. Normal public authorities
# recover HTTPS plus their language subdomain; the English loopback alias must
# recover its declared HTTP/en identity too. Keep converter/equality/business
# logic untouched rather than forcing bookmark state after a failed round trip.
replace('app/src/main/java/org/wikipedia/dataclient/WikiSite.kt','url.startsWith("http") -> Uri.parse(url)','url == "localhost" -> Uri.parse("http://localhost")\n            url.startsWith("http") -> Uri.parse(url)')
replace('app/src/main/java/org/wikipedia/dataclient/WikiSite.kt','languageCode = UriUtil.getLanguageVariantFromUri(tempUri).ifEmpty { authorityToLanguageCode(authority) }','languageCode = UriUtil.getLanguageVariantFromUri(tempUri).ifEmpty { authorityToLanguageCode(authority) }\n        if (authority == "localhost") languageCode = "en"')
if a.include_french_loopback:
 # Room persists authority alone, so each declared language needs a distinct
 # authority and exact round-trip normalization. This alias is anonymous only:
 # the frozen cookie jar compares authority (including port) to cookie domain.
 replace('app/src/main/java/org/wikipedia/dataclient/WikiSite.kt','if (languageCode == "en") return WikiSite("http://localhost", "en")','if (languageCode == "fr") return WikiSite("http://localhost:81", "fr")\n            if (languageCode == "en") return WikiSite("http://localhost", "en")')
 replace('app/src/main/java/org/wikipedia/dataclient/WikiSite.kt','url == "localhost" -> Uri.parse("http://localhost")','url == "localhost:81" -> Uri.parse("http://localhost:81")\n            url == "localhost" -> Uri.parse("http://localhost")')
 replace('app/src/main/java/org/wikipedia/dataclient/WikiSite.kt','if (authority == "localhost") languageCode = "en"','if (authority == "localhost:81") languageCode = "fr"\n        if (authority == "localhost") languageCode = "en"')
replace('app/src/main/res/xml/network_security_config.xml','</network-security-config>','    <domain-config cleartextTrafficPermitted="true"><domain includeSubdomains="true">localhost</domain><domain>127.0.0.1</domain></domain-config>\n</network-security-config>')
# BuildConfig DEFAULT_RESTBASE_URI_FORMAT is always non-empty, so getRestBasePath formats with a hardcoded
# "https" scheme and ignores WikiSite("http://..."). Use the bound wiki scheme for private loopback.
replace('app/src/main/java/org/wikipedia/dataclient/ServiceFactory.kt','else String.format(Prefs.restbaseUriFormat, "https", wiki.authority())','else String.format(Prefs.restbaseUriFormat, wiki.scheme(), wiki.authority())')
sdk_dir=next((pathlib.Path(p) for p in [os.environ.get('ANDROID_HOME'),os.environ.get('ANDROID_SDK_ROOT'),'D:/Envs/Android/Sdk','D:/longterm_benchmark/.tools/android-sdk-wikipedia'] if p and (pathlib.Path(p)/'platforms/android-36/android.jar').exists()), pathlib.Path('D:/longterm_benchmark/.tools/android-sdk-wikipedia'))
(target/'local.properties').write_text('sdk.dir='+sdk_dir.as_posix()+'\n')
report={'passed':False,'agentResult':False,'androidCommit':commit,'sourceArchiveSha256':hashlib.sha256(archive.read_bytes()).hexdigest(),'integrationBindings':changes,'variant':'prodDebug','productionReferenceUnchanged':True,'reversePort':80,'hostPort':18765,'loopbackAuthority':'localhost','standardPortReason':'Pinned CookieManager compares URI authority to cookie domain; reverse tcp:80 keeps authority as localhost (Chromium HTTPS-First exempt) while host MediaWiki stays on 18765.'}
report.update(project=str(target),prepared=True,buildStarted=False,requiredAvailableMiB=a.min_available_mib)
report['languageOrigins']={'en':'http://localhost'}
if a.include_french_loopback:
 report['languageOrigins']['fr']='http://localhost:81'
 report['anonymousFixtureOnlyLanguages']=['fr']
 report['additionalReverseBindings']=[{'devicePort':81,'hostPort':18765}]
if a.include_subscription_probe:
 probe_source=pathlib.Path(__file__).with_name('android_instrumentation')/'org/wikipedia/readinglist/Task04SubscriptionProbe.kt'
 probe_target=target/'app/src/androidTest/java/org/wikipedia/readinglist/Task04SubscriptionProbe.kt'
 probe_target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(probe_source,probe_target)
 report['androidTestOnlyAddition']={'path':str(probe_target.relative_to(target)),'sha256':hashlib.sha256(probe_source.read_bytes()).hexdigest(),'canonicalCaseVerdict':False}
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
env=dict(os.environ);env.update(JAVA_HOME='D:/longterm_benchmark/.tools/temurin17/jdk-17.0.21.1+2',ANDROID_HOME=str(sdk_dir),ANDROID_SDK_ROOT=str(sdk_dir),GRADLE_USER_HOME='D:/longterm_benchmark/.tools/gradle-cache');env['PATH']=env['JAVA_HOME']+'/bin;'+env['PATH']
for k in list(env):
 if k.lower() in ['http_proxy','https_proxy','all_proxy']:del env[k]
command=[str(target/'gradlew.bat') if a.role!='first_version' else 'D:/longterm_benchmark/.tools/gradle-8.14.3/bin/gradle.bat','--no-daemon','--no-configuration-cache','--max-workers=1','-Pkotlin.compiler.execution.strategy=in-process','-Dfile.encoding=UTF-8','-Dhttp.proxyHost=','-Dhttps.proxyHost=',':app:assembleProdDebug'];report['command']=command
command.insert(1,'-Dorg.gradle.jvmargs=-Xmx4g -XX:+UseParallelGC -XX:ActiveProcessorCount=1')
if a.include_subscription_probe:command.append(':app:assembleProdDebugAndroidTest')
if a.prepare_only:
 (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
 print(json.dumps({'prepared':True,'buildStarted':False,'project':str(target)}));raise SystemExit(0)
try:
 with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lock:
  flock(lock,LOCK_EX)
  report['availableMiBBeforeLaunch']=psutil.virtual_memory().available//1048576
  if report['availableMiBBeforeLaunch']<a.min_available_mib:
   report['resourceDeferred']=True
   raise RuntimeError('Insufficient available host memory; deferred before Gradle')
  own=psutil.Process();own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);own.cpu_affinity([own.cpu_affinity()[0]])
  report['buildStarted']=True
  with (out/'build.log').open('w',encoding='utf8') as log:r=subprocess.run(command,cwd=target,env=env,stdout=log,stderr=subprocess.STDOUT)
  assert r.returncode==0,'Build failed; see build.log'
  apk=target/'app/build/outputs/apk/prod/debug/app-prod-debug.apk';report['artifact']={'path':str(apk),'sha256':hashlib.sha256(apk.read_bytes()).hexdigest(),'bytes':apk.stat().st_size}
  if a.include_subscription_probe:
   artifacts=list((target/'app/build/outputs/apk/androidTest').rglob('*.apk'));assert len(artifacts)==1
   probe_apk=artifacts[0]
   probe_report={'passed':True,'androidCommit':commit,'artifact':{'path':str(probe_apk),'sha256':hashlib.sha256(probe_apk.read_bytes()).hexdigest(),'bytes':probe_apk.stat().st_size},'productionApk':report['artifact'],'testSourceSha256':report['androidTestOnlyAddition']['sha256'],'canonicalCaseVerdict':False,'nativeValidationPending':True,'historicalAcceptanceChanged':False}
   (out/'subscription-probe-build-report.json').write_text(json.dumps(probe_report,indent=2),encoding='utf8')
   report['subscriptionProbeBuildReport']=str(out/'subscription-probe-build-report.json')
  report['passed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
