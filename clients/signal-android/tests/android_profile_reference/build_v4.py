"""Build only; never invokes adb or installs any application."""
import hashlib,json,os,re,shutil,subprocess,time,zipfile
from pathlib import Path
import sys
import psutil
ROOT=Path(__file__).resolve().parents[4]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
out=ROOT/'audits/native_dependency_migration_20261210/android-profile-reference-prepare-20261217-v4';out.mkdir(exist_ok=False)
shutil.copy2(__file__,out/'executed-build.py');src=Path(__file__).with_name('v4')/'ProfileReference.java';shutil.copy2(src,out/src.name)
report={'passed':False,'buildOnly':True,'applicationInstalled':False,'nativeCryptoExecuted':False,'gradleUsed':False,'rustBuilt':False}
start=time.monotonic();lease=None
try:
 lease=lock_path('long-term-benchmark-full-build.lock').open('a+');flock(lease,LOCK_EX)
 report['requiredAvailableMiB']=2048
 assert psutil.virtual_memory().available>=2048*1048576,'Resource deferred before tiny Android reference build'
 process=psutil.Process();process.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);process.cpu_affinity([15]);report['cpuAffinity']=process.cpu_affinity()
 java=Path('D:/longterm_benchmark/.tools/temurin21/jdk-21.0.13.1+2/bin');sdk=Path('D:/Envs/Android/Sdk');tools=sdk/'build-tools/36.0.0';android=sdk/'platforms/android-36/android.jar';assert android.exists()
 reference=ROOT/'audits/native_dependency_migration_20261210/signal-android-8300-controlled-both-native-build-20261217-v1/report.json';build=json.loads(reference.read_text());apk=Path(build['artifact']['path']);assert hashlib.sha256(apk.read_bytes()).hexdigest()==build['artifact']['sha256']=='ac62ca5c022e35208c7495261dc8c23f5bcc6c2a33ed7ea97c9e0811fb2af0bc'
 env=dict(os.environ);env['LTB_PROFILE_KS_PASS']='android'
 def run(name,args):
  result=subprocess.run([str(x) for x in args],capture_output=True,env=env,creationflags=subprocess.CREATE_NO_WINDOW,timeout=90)
  (out/(name+'.stdout')).write_bytes(result.stdout);(out/(name+'.stderr')).write_bytes(result.stderr)
  assert result.returncode==0,'Build step failed: '+name
  return result.stdout
 sign=[java/'java.exe','-Xmx128m','-XX:ActiveProcessorCount=1','-jar',tools/'lib/apksigner.jar']
 cert=run('original-signature',sign+['verify','--print-certs',apk]).decode();digest=re.search(r'Signer #1 certificate SHA-256 digest: ([0-9a-f]+)',cert).group(1)
 keystore=Path('C:/Users/user/.android/debug.keystore');assert keystore.exists()
 exported=run('existing-debug-certificate',[java/'keytool.exe','-J-Xmx128m','-exportcert','-alias','androiddebugkey','-keystore',keystore,'-storepass:env','LTB_PROFILE_KS_PASS'])
 assert hashlib.sha256(exported).hexdigest()==digest,'Existing debug keystore does not match frozen original APK'
 report['originalCertificateSha256']=digest;report['existingDebugCertificateMatchesOriginal']=True
 assets=out/'assets';assets.mkdir();incoming=ROOT/'audits/native_dependency_migration_20261210/signal-profile-avatar-device-01030-20261217-v3/native-result.json';data=json.loads(incoming.read_text());assert data['passed'] and len(data['profile']['fields'])==5
 name_inputs=[[None,None],['','Family'],['Given',''],['  Given \t',' Family\r'],['名','姓'],['愛','田中'],['민수','김'],['あ','い'],['字','A'],['A','字'],['\u00a0Given\u00a0','Family'],['a\0b','C'],['\ud800','\udc00']]
 for text in ['a','€','a\u0301','👩🏽','👩‍👩‍👧‍👦','🇨🇳']:
  for n in [1,42,43,127,128,129]:name_inputs.append([text*n,'Family'])
 assert len(data['profile']['avatars'])==5
 (assets/'incoming.json').write_text(json.dumps({'fields':data['profile']['fields'],'writePayload':data['profile']['writePayload'],'avatars':data['profile']['avatars'],'nameInputs':name_inputs}));report['nameInputCount']=len(name_inputs);report['harmonyAvatarCount']=5;report['harmonyInputSha256']=hashlib.sha256(incoming.read_bytes()).hexdigest()
 manifest=out/'AndroidManifest.xml';manifest.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="org.longterm.signal.profileref830v4"><uses-sdk android:minSdkVersion="26" android:targetSdkVersion="35"/><application android:hasCode="true" android:label="Original Profile Reference"/><instrumentation android:name="org.longterm.signal.profileref830v4.ProfileReference" android:targetPackage="org.thoughtcrime.securesms" android:functionalTest="false" android:handleProfiling="false"/></manifest>')
 classes=out/'classes';classes.mkdir();run('javac',[java/'javac.exe','-J-Xmx128m','-source','8','-target','8','-cp',android,'-d',classes,src])
 jar=out/'classes.jar'
 with zipfile.ZipFile(jar,'w',zipfile.ZIP_DEFLATED) as z:
  for q in classes.rglob('*.class'):z.write(q,str(q.relative_to(classes)).replace('\\','/'))
 dex=out/'dex';dex.mkdir();run('d8',[java/'java.exe','-Xmx256m','-XX:ActiveProcessorCount=1','-cp',tools/'lib/d8.jar','com.android.tools.r8.D8','--min-api','26','--lib',android,'--output',dex,jar])
 unsigned=out/'unsigned.apk';run('aapt-link',[tools/'aapt2.exe','link','--manifest',manifest,'-I',android,'-A',assets,'-o',unsigned])
 with zipfile.ZipFile(unsigned,'a',zipfile.ZIP_DEFLATED) as z:
  for q in dex.glob('*.dex'):z.write(q,q.name)
 aligned=out/'aligned.apk';run('zipalign',[tools/'zipalign.exe','-f','4',unsigned,aligned])
 final=out/'original-profile-reference.apk';run('sign',sign+['sign','--ks',keystore,'--ks-key-alias','androiddebugkey','--ks-pass','env:LTB_PROFILE_KS_PASS','--key-pass','env:LTB_PROFILE_KS_PASS','--out',final,aligned])
 finalcert=run('reference-signature',sign+['verify','--print-certs',final]).decode();assert re.search(r'Signer #1 certificate SHA-256 digest: ([0-9a-f]+)',finalcert).group(1)==digest
 report.update(passed=True,artifact={'path':str(final),'sha256':hashlib.sha256(final.read_bytes()).hexdigest(),'bytes':final.stat().st_size},sameCertificateVerified=True,targetApkSha256=build['artifact']['sha256'],javacMaximumMiB=128,d8MaximumMiB=256)
 report['sourceBindings']=[]
 report['nameReferenceSourceVersion']='v8.30.0'
 for relative in ['app/src/main/java/org/thoughtcrime/securesms/profiles/ProfileName.java','app/src/main/java/org/thoughtcrime/securesms/util/cjkv/CJKVUtil.java','core/util/src/main/java/org/signal/core/util/CharacterIterable.java','core/util/src/main/java/org/signal/core/util/StringUtil.kt']:
  q=ROOT/'work/signal-android-8300-20261216-v2'/relative;report['sourceBindings'].append({'path':str(q),'sha256':hashlib.sha256(q.read_bytes()).hexdigest()});shutil.copy2(q,out/('source-'+q.name))
 for q in [ROOT/'work/signal-android-8300-20261216-v2/lib/libsignal-service/src/main/java/org/whispersystems/signalservice/api/crypto/ProfileCipher.java',ROOT/'_sources/libsignal-v01030/java/shared/java/org/signal/libsignal/zkgroup/profiles/ProfileKey.java',ROOT/'_sources/libsignal-v01030/java/shared/java/org/signal/libsignal/protocol/ServiceId.java',ROOT/'work/signal-android-8300-20261216-v2/lib/libsignal-service/src/main/java/org/whispersystems/signalservice/api/crypto/ProfileCipherOutputStream.java',ROOT/'work/signal-android-8300-20261216-v2/lib/libsignal-service/src/main/java/org/whispersystems/signalservice/api/crypto/ProfileCipherInputStream.java']:
  report['sourceBindings'].append({'path':str(q),'sha256':hashlib.sha256(q.read_bytes()).hexdigest()});shutil.copy2(q,out/('source-'+q.name))
 reference_source=ROOT/'work/signal-android-8300-20261216-v2'
 assert subprocess.check_output(['git','-C',str(reference_source),'rev-parse','HEAD'],text=True).strip()=='d8d36376f480eb4669efe8bfee94b2c196a9f7bd'
 originals=[str(Path(row['path']).relative_to(reference_source)) for row in report['sourceBindings'] if Path(row['path']).is_relative_to(reference_source)]
 assert not subprocess.check_output(['git','-C',str(reference_source),'diff','--name-only','HEAD','--',*originals],text=True).strip()
 report['originalSourceFilesUnmodified']=True
except BaseException as error:report.update(passed=False,errorType=type(error).__name__,error=str(error))
finally:
 if lease is not None:lease.close()
 report['durationSeconds']=round(time.monotonic()-start,3);(out/'report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report));
raise SystemExit(0 if report['passed'] else 1)
