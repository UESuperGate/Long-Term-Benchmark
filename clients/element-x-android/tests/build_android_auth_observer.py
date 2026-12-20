"""Tiny same-debug-signer observer APK; production APK remains byte-identical."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,re,shutil,subprocess,sys,time,zipfile
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--reference-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--keystore',type=Path,required=True);p.add_argument('--prepare-only',action='store_true');a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
reference=json.loads(a.reference_report.read_text());assert reference['passed'];artifact=next(row for row in reference['artifacts'] if row['abis']==['x86_64']);apk=Path(artifact['path']);assert hashlib.file_digest(apk.open('rb'),'sha256').hexdigest()==artifact['sha256']
source=Path(__file__).with_name('android-auth-observer')/'OriginalAuthIntentObserver.java';shutil.copy2(source,out/source.name);(out/'build-source.py').write_bytes(Path(__file__).read_bytes())
manifest=out/'AndroidManifest.xml';manifest.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="ltb.elementx.authobserver"><uses-sdk android:minSdkVersion="28" android:targetSdkVersion="36"/><instrumentation android:name="ltb.elementx.authobserver.OriginalAuthIntentObserver" android:targetPackage="io.element.android.x.debug" android:functionalTest="true"/><application android:label="Owned authorization intent observer" android:debuggable="true"/></manifest>',encoding='utf8')
report={'passed':False,'prepared':True,'kind':'same-signer-original-sdk-intent-observer-build','referenceApkSha256':artifact['sha256'],'sourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'bundle':'ltb.elementx.authobserver','productionApkChanged':False,'browserGlobalSettingsChanged':False,'devicePass':False,'sdkPass':False,'completeTaskPass':False}
sdk=Path('D:/longterm_benchmark/.tools/android-sdk-wikipedia');tools=sdk/'build-tools/36.0.0';platform=sdk/'platforms/android-36/android.jar';java=Path('D:/longterm_benchmark/.tools/temurin21/jdk-21.0.13.1+2/bin')
def run(args,capture=False,environment=None):
 r=subprocess.run(list(map(str,args)),capture_output=True,text=True,encoding='utf8',errors='replace',env=environment)
 if not capture:
  with (out/'build.log').open('a',encoding='utf8') as stream:stream.write(r.stdout+r.stderr)
 assert r.returncode==0,'Tiny observer build failed';return r.stdout
def certificate(path):
 raw=run([java/'java.exe','-Xmx128m','-XX:ActiveProcessorCount=1','-jar',tools/'lib/apksigner.jar','verify','--print-certs',path],capture=True)
 rows=re.findall(r'^Signer #\d+ certificate SHA-256 digest: ([a-f0-9]+)$',raw,re.M);assert len(rows)==1;return rows[0]
try:
 if not a.prepare_only:
  own=psutil.Process();own.cpu_affinity([own.cpu_affinity()[-1]])
  if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
  with lock_path('long-term-benchmark-android-tiny-build.lock').open('a+') as lock:
   flock(lock,LOCK_EX)
   while psutil.virtual_memory().available//1048576<2500:time.sleep(10)
   report['availableMiBBeforeBuild']=psutil.virtual_memory().available//1048576;report['maximumJavaHeapMiB']=256;report['processorAffinity']=own.cpu_affinity()
   classes=out/'classes';classes.mkdir();run([java/'javac.exe','-J-Xmx128m','-J-XX:ActiveProcessorCount=1','-encoding','UTF-8','-source','8','-target','8','-classpath',platform,'-d',classes,out/source.name])
   dex=out/'dex';dex.mkdir();run([java/'java.exe','-Xmx256m','-XX:ActiveProcessorCount=1','-cp',tools/'lib/d8.jar','com.android.tools.r8.D8','--min-api','28','--lib',platform,'--output',dex,*classes.rglob('*.class')])
   unsigned=out/'unsigned.apk';run([tools/'aapt2.exe','link','-I',platform,'--manifest',manifest,'-o',unsigned])
   with zipfile.ZipFile(unsigned,'a',compression=zipfile.ZIP_DEFLATED) as archive:
    for item in dex.glob('*.dex'):archive.write(item,item.name)
   aligned=out/'aligned.apk';run([tools/'zipalign.exe','-f','4',unsigned,aligned]);signed=out/'subject.apk'
   environment=os.environ.copy();environment['LTB_OWNED_DEBUG_KEY_PASSWORD']=environment.get('ANDROID_DEBUG_KEY_PASSWORD','android')
   run([java/'java.exe','-Xmx128m','-XX:ActiveProcessorCount=1','-jar',tools/'lib/apksigner.jar','sign','--ks',a.keystore,'--ks-key-alias','androiddebugkey','--ks-pass','env:LTB_OWNED_DEBUG_KEY_PASSWORD','--key-pass','env:LTB_OWNED_DEBUG_KEY_PASSWORD','--out',signed,aligned],environment=environment)
   reference_cert=certificate(apk);fixture_cert=certificate(signed);assert reference_cert==fixture_cert,'Observer signer does not match the unchanged reference APK'
   report.update(passed=True,artifactSha256=hashlib.file_digest(signed.open('rb'),'sha256').hexdigest(),artifactBytes=signed.stat().st_size,sameSignerCertificateSha256=reference_cert)
except BaseException as error:report['errorType']=type(error).__name__
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report));raise SystemExit(0 if report['passed'] or a.prepare_only else 1)
