"""Prepare a tiny APK using the exact original ZXing-C++ Android dependency.

No Gradle or production app changes. This is a bitmap/reader component, not a
camera, SDK pairing or complete-task test. Run only in the coordinated window.
"""
from pathlib import Path
import argparse,ctypes,hashlib,json,os,re,shutil,subprocess,sys,time,zipfile,psutil
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--role',choices=['base','final'],required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
reader_version,kotlin_version,camera_version=('3.0.2','2.3.21','1.6.0') if a.role=='base' else ('3.1.1','2.4.10','1.6.1')
source=ROOT/f'work/elementx-android-task05-{a.role}-20261216'
dependency_file=source/'gradle/libs.versions.toml';dependency_text=dependency_file.read_text(encoding='utf8')
assert f'io.github.zxing-cpp:android:{reader_version}' in dependency_text
assert re.search(r'^kotlin\s*=\s*"'+re.escape(kotlin_version)+'"',dependency_text,re.M)
cache=Path('D:/longterm_benchmark/.tools/gradle-cache/caches/modules-2/files-2.1')
def one(folder,pattern):
 values=list(folder.rglob(pattern));assert len(values)==1,(folder,pattern,len(values));return values[0]
aar=one(cache/f'io.github.zxing-cpp/android/{reader_version}','*.aar')
camera_aar=one(cache/f'androidx.camera/camera-core/{camera_version}','*.aar')
stdlib=one(cache/f'org.jetbrains.kotlin/kotlin-stdlib/{kotlin_version}',f'kotlin-stdlib-{kotlin_version}.jar')
sdk=Path('D:/longterm_benchmark/.tools/android-sdk-wikipedia');build=sdk/'build-tools/36.0.0';platform=sdk/'platforms/android-36/android.jar'
java=Path('D:/longterm_benchmark/.tools/temurin21/jdk-21.0.13.1+2/bin')
fixtures=ROOT/'audits/elementx_modern_20261216/qr-binary-original-zxing-host-interop-v3'
host=json.loads((fixtures/'report.json').read_text(encoding='utf8'))
assert host['productionCoreSha256']==hashlib.sha256((ROOT/'clients/element-x-android/native/qr_codec_core.hpp').read_bytes()).hexdigest()
bundle='ltb.elementx.qrreader.'+a.role
report={'passed':False,'kind':'original-android-native-qr-reader-component-build','role':a.role,'bundle':bundle,'readerVersion':reader_version,'kotlinVersion':kotlin_version,'cameraCoreVersion':camera_version,'cameraCoreAarSha256':hashlib.sha256(camera_aar.read_bytes()).hexdigest(),'androidCommit':subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip(),'aarSha256':hashlib.sha256(aar.read_bytes()).hexdigest(),'kotlinStdlibSha256':hashlib.sha256(stdlib.read_bytes()).hexdigest(),'productionCoreSha256':host['productionCoreSha256'],'cameraClaim':False,'sdkLoginClaim':False,'devicePass':False,'completeTaskPass':False,'fullClientParity':False,'agentResult':False}
activity=Path(__file__).parent/'android-qr-reader/ReaderActivity.java'
shutil.copy2(activity,out/activity.name);activity=out/activity.name;report['activitySha256']=hashlib.sha256(activity.read_bytes()).hexdigest()
report['buildSourceSha256']=hashlib.sha256(Path(__file__).read_bytes()).hexdigest();(out/'build-source.py').write_bytes(Path(__file__).read_bytes())
logs=out/'build.log';phase='shared-build-lock'
def run(args):
 with logs.open('a',encoding='utf8') as stream:
  result=subprocess.run(list(map(str,args)),stdout=stream,stderr=subprocess.STDOUT)
 assert result.returncode==0,'Component build failed: '+phase
try:
 if os.name=='nt':
  from ctypes import wintypes
  kernel=ctypes.windll.kernel32;kernel.GetCurrentProcess.restype=wintypes.HANDLE;kernel.SetPriorityClass.argtypes=[wintypes.HANDLE,wintypes.DWORD];assert kernel.SetPriorityClass(kernel.GetCurrentProcess(),0x4000)
 with lock_path('long-term-benchmark-android-tiny-build.lock').open('a+') as lock:
  flock(lock,LOCK_EX)
  while psutil.virtual_memory().available//1048576<2500:time.sleep(10)
  own_process=psutil.Process();allowed_processors=own_process.cpu_affinity();own_process.cpu_affinity([allowed_processors[-1]]);report['inheritedProcessorAffinity']=own_process.cpu_affinity()
  report['minimumAvailableMiB']=2500;report['availableMiBBeforeBuild']=psutil.virtual_memory().available//1048576;report['buildLock']='long-term-benchmark-android-tiny-build.lock';report['maximumJavaHeapMiB']=256;report['activeProcessorCount']=1
  assert hashlib.sha256(aar.read_bytes()).hexdigest()==report['aarSha256'] and hashlib.sha256(stdlib.read_bytes()).hexdigest()==report['kotlinStdlibSha256'] and hashlib.sha256(camera_aar.read_bytes()).hexdigest()==report['cameraCoreAarSha256'],'Frozen dependency changed'
  phase='original-aar';classes=out/'reader-classes.jar'
  with zipfile.ZipFile(aar) as archive:
   classes.write_bytes(archive.read('classes.jar'))
   natives={name.removeprefix('jni/'):archive.read(name) for name in archive.namelist() if name.startswith('jni/x86_64/') and name.endswith('.so')}
  assert natives
  camera_classes=out/'camera-core-classes.jar'
  with zipfile.ZipFile(camera_aar) as archive:camera_classes.write_bytes(archive.read('classes.jar'))
  phase='java-compile';compiled=out/'classes';compiled.mkdir()
  run([java/'javac.exe','-J-Xmx128m','-J-XX:ActiveProcessorCount=1','-encoding','UTF-8','-source','8','-target','8','-classpath',os.pathsep.join(map(str,[platform,classes,camera_classes,stdlib])),'-d',compiled,activity])
  phase='d8';dex=out/'dex';dex.mkdir()
  run([java/'java.exe','-Xmx256m','-XX:ActiveProcessorCount=1','-cp',build/'lib/d8.jar','com.android.tools.r8.D8','--min-api','28','--lib',platform,'--output',dex,classes,camera_classes,stdlib,*compiled.rglob('*.class')])
  phase='package';manifest=out/'AndroidManifest.xml';manifest.write_text(f'<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="{bundle}"><uses-sdk android:minSdkVersion="28" android:targetSdkVersion="36"/><application android:label="Owned QR reader fixture" android:theme="@android:style/Theme.Material.Light.NoActionBar" android:extractNativeLibs="true"><activity android:name="ltb.elementx.qrreader.ReaderActivity" android:exported="true"><intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent-filter></activity></application></manifest>',encoding='utf8')
  unsigned=out/'unsigned.apk';run([build/'aapt2.exe','link','-I',platform,'--manifest',manifest,'-o',unsigned])
  fixture_rows=[]
  with zipfile.ZipFile(unsigned,'a',compression=zipfile.ZIP_DEFLATED) as archive:
   for path in dex.glob('*.dex'):archive.write(path,path.name)
   for name,data in natives.items():archive.writestr('lib/'+name,data)
   archive.writestr('assets/third_party/Apache-2.0.txt',(ROOT/'work/elementx-zxing-v2.3.0-20261216/LICENSE').read_bytes())
   archive.writestr('assets/third_party/dependencies.json',json.dumps({'zxingCppAndroid':reader_version,'kotlinStdlib':kotlin_version,'androidxCameraCore':camera_version,'licenses':'Apache-2.0'},indent=2))
   with zipfile.ZipFile(stdlib) as kotlin_archive:
    for name in kotlin_archive.namelist():
     if name.startswith('META-INF/') and ('LICENSE' in name.upper() or 'NOTICE' in name.upper()):archive.writestr('assets/third_party/kotlin/'+Path(name).name,kotlin_archive.read(name))
   for index in range(5):
    for suffix in ['bytes','rgba']:
     path=fixtures/'project'/f'case{index}.{suffix}';data=path.read_bytes();archive.writestr('assets/'+path.name,data);fixture_rows.append({'name':path.name,'sha256':hashlib.sha256(data).hexdigest()})
  report['publicFixtures']=fixture_rows
  phase='test-signing';private=ROOT/'work/elementx-qr-reader-private';private.mkdir(exist_ok=True);(private/'.gitignore').write_text('*\n',encoding='utf8');key=private/'test.keystore'
  if not key.exists():run([java/'keytool.exe','-J-Xmx128m','-genkeypair','-keystore',key,'-alias','owned-test','-storepass','android','-keypass','android','-keyalg','RSA','-keysize','2048','-validity','3650','-dname','CN=Owned migration test'])
  aligned=out/'aligned.apk';run([build/'zipalign.exe','-f','4',unsigned,aligned]);apk=out/'subject.apk'
  run([java/'java.exe','-Xmx128m','-jar',build/'lib/apksigner.jar','sign','--ks',key,'--ks-key-alias','owned-test','--ks-pass','pass:android','--key-pass','pass:android','--out',apk,aligned])
  run([java/'java.exe','-Xmx128m','-jar',build/'lib/apksigner.jar','verify',apk])
  report['artifactSha256']=hashlib.sha256(apk.read_bytes()).hexdigest();report['artifactBytes']=apk.stat().st_size;report['passed']=True
except BaseException as error:report['failedPhase']=phase;report['errorType']=type(error).__name__
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
