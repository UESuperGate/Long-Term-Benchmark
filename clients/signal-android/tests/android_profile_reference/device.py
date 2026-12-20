"""Execute only on an explicitly restored emulator; never starts or resumes a VM."""
import argparse,base64,hashlib,json,re,shutil,subprocess,sys,time,xml.etree.ElementTree as ET
from pathlib import Path
import psutil
ROOT=Path(__file__).resolve().parents[4];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import flock,LOCK_EX,lock_path
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--reference-version',choices=[1,2,3,4],type=int,default=3);a=p.parse_args()
out=a.evidence.resolve();assert out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False);shutil.copy2(__file__,out/'executed-device.py')
serial='emulator-5554';sdk=Path('D:/Envs/Android/Sdk');adb=sdk/'platform-tools/adb.exe'
build=ROOT/('audits/native_dependency_migration_20261210/android-profile-reference-prepare-20261217-v'+str(a.reference_version));shutil.copy2(build/'report.json',out/'observer-build-reference.json')
build_report=json.loads((build/'report.json').read_text());assert build_report['passed'] and build_report['sameCertificateVerified'] and build_report['originalCertificateSha256']=='3ec6690a93236768c2ba592594927c0c482c62ef18a28bb6de84ab276ec1300f'
target=ROOT/'audits/native_dependency_migration_20261210/signal-android-8300-controlled-both-native-build-20261217-v1/Signal-Android-play-prod-x86_64-debug-8.30.0.apk';observer=build/'original-profile-reference.apk'
expected={str(target):'ac62ca5c022e35208c7495261dc8c23f5bcc6c2a33ed7ea97c9e0811fb2af0bc',str(observer):{1:'39fccf0e6a77401f389581136bc164bf48d1e0e9b6ccb2e50080c4745994f67c',2:'11da76caf7f671046811c3d7b651d3dd1ec485f8329c18fc648733f4e63f6bc4',3:'e24e2fa182955a08d0f04562355f688eae860781971b4aa47e847280287b58f7',4:'5b7a9487b34521b62f33f1fab4cba685a9da439ed5afa681abd75cfa257c6c96'}[a.reference_version]}
target_package='org.thoughtcrime.securesms';observer_package='org.longterm.signal.profileref830'+('v'+str(a.reference_version) if a.reference_version>=2 else '');packages=[target_package,observer_package];attempted=[];preexisting={};held=False
remote='/sdcard/ltb-profile-reference-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]+'.xml'
report={'passed':False,'buildOnly':False,'applicationInstalled':False,'originalClassesOnly':True,'cryptoImplementationCopied':False,'publicKeyHex':''.join('%02x'%n for n in range(32)),'aci':'659aa5f4-a28d-fcc1-1ea1-b997537a3d95','startedAtEpoch':time.time()}
def command(*args,timeout=45):
 r=subprocess.run([str(adb),'-s',serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
 assert r.returncode==0,'Android command failed: '+str(args[:3]);return r.stdout
def inventory(name):
 raw=command('shell','pm','list','packages');lines=raw.splitlines();assert 'package:android' in lines and all(x.startswith('package:') for x in lines if x.strip())
 (out/(name+'.txt')).write_text(raw,encoding='utf8');return set(x[8:] for x in lines)
def fresh(name):
 command('shell','rm','-f',remote);command('shell','uiautomator','dump',remote,timeout=35)
 command('shell','test','-f',remote);raw=command('shell','cat',remote);tree=ET.fromstring(raw);(out/(name+'.xml')).write_text(raw,encoding='utf8');return tree
def own_dialog(tree):
 titles=[n for n in tree.iter('node') if n.get('resource-id')=='android:id/alertTitle' and n.get('package')=='android']
 return any(n.get('text') in ["Signal isn't responding",'Signal isn\u2019t responding'] for n in titles)
def cleanup_anr():
 tree=fresh('cleanup-system-dialog');value={'ownedSignalDialogDetected':own_dialog(tree)}
 if value['ownedSignalDialogDetected']:
  nodes=[n for n in tree.iter('node') if n.get('resource-id')=='android:id/aerr_close' and n.get('package')=='android'];assert len(nodes)==1
  box=list(map(int,re.findall(r'\d+',nodes[0].get('bounds',''))));assert len(box)==4;command('shell','input','tap',(box[0]+box[2])//2,(box[1]+box[3])//2)
 value['ownedDialogAbsenceVerified']=not own_dialog(fresh('cleanup-system-dialog-after'));return value
try:
 for path,wanted in expected.items():
  with Path(path).open('rb') as f:assert hashlib.file_digest(f,'sha256').hexdigest()==wanted
 identity=[]
 for apk in [target,observer]:
  r=subprocess.run([str(sdk/'build-tools/36.0.0/aapt.exe'),'dump','xmltree',str(apk),'AndroidManifest.xml'],capture_output=True,text=True,encoding='utf8',timeout=30);assert r.returncode==0
  name=re.search(r'A: package="([A-Za-z0-9_.]+)"',r.stdout).group(1);declared=re.search(r'android:targetPackage\([^)]*\)="([A-Za-z0-9_.]+)"',r.stdout);identity.append({'package':name,'targetPackage':declared.group(1) if declared else None})
 assert identity==[{'package':target_package,'targetPackage':None},{'package':observer_package,'targetPackage':target_package}]
 report['compiledIdentities']=identity;report['frozenSha256']=expected
 incoming=ROOT/('audits/native_dependency_migration_20261210/signal-profile-avatar-device-01030-20261217-v3/native-result.json' if a.reference_version>=4 else 'audits/native_dependency_migration_20261210/signal-profile-registration-device-01030-20261217-v1/native-result.json')
 expected_input='bd9217840ef10750d0fe2ed526bc88157693aeffb1bf5ddd9ba45afcc1bc864b' if a.reference_version>=4 else '8bbd813282912224e00e38f1c481ca5f34401ce9d804bc85cd2474690997e745'
 assert hashlib.sha256(incoming.read_bytes()).hexdigest()==expected_input==build_report['harmonyInputSha256']
 harm=json.loads(incoming.read_text())['profile'];assert harm['publicFixtureKeyHex']==report['publicKeyHex'];shutil.copy2(incoming,out/'harmony-input.json')
 with lock_path('ltb-android-device-'+hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lease:
  flock(lease,LOCK_EX);held=True
  try:
   assert command('get-state').strip()=='device','Emulator must already be restored by the coordinator'
   before=inventory('packages-before');preexisting={pkg:pkg in before for pkg in packages};report['preInstallPresent']=preexisting;assert not any(preexisting.values()),'Preserving preexisting target or observer app and data'
   assert not own_dialog(fresh('preinstall-system-dialog')),'Preserving a preexisting Signal ANR'
   report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeInstall']>=2048,'Resource deferred before installation'
   for apk,pkg in zip([target,observer],packages):
    attempted.append(pkg);r=command('install',apk,timeout=180);(out/(pkg+'-install.txt')).write_text(r,encoding='utf8');assert 'Success' in r and pkg in inventory('packages-after-install-'+pkg)
    report['applicationInstalled']=True
    paths=command('shell','pm','path',pkg).splitlines();assert len(paths)==1 and paths[0].startswith('package:/data/app/') and paths[0].endswith('/base.apk')
    base=paths[0][8:];assert re.fullmatch(r'/[A-Za-z0-9_./~+=-]+',base)
    assert command('shell','sha256sum',base).split()[0]==expected[str(apk)],'Actual installed base.apk differs from frozen artifact'
   instrument=subprocess.run([str(adb),'-s',serial,'shell','am','instrument','-w',observer_package+'/.ProfileReference'],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=120)
   (out/'instrumentation.stdout.log').write_text(instrument.stdout,encoding='utf8');(out/'instrumentation.stderr.log').write_text(instrument.stderr,encoding='utf8')
   pull=subprocess.run([str(adb),'-s',serial,'exec-out','run-as',target_package,'cat','files/profile-reference-result.json'],capture_output=True,timeout=30)
   (out/'native-result.json').write_bytes(pull.stdout);assert pull.returncode==0,'Original target result was unavailable'
   result=json.loads(pull.stdout);assert result['passed'] and result['cryptoImplementation']=='frozen-target-apk-reflection-only'
   assert instrument.returncode==0 and 'INSTRUMENTATION_CODE: -1' in instrument.stdout
   assert len(result['fields'])==5
   for actual,wanted in zip(result['fields'],harm['fields']):
    plain=base64.b64decode(wanted['plain']);pad=len(base64.b64decode(wanted['encrypted']))-28
    assert actual['field']==wanted['field'] and actual['harmonyDecryptedByOriginalAndroid'] and base64.b64decode(actual['paddedPlain'])==plain+b'\0'*(pad-len(plain))
    assert actual['paddedLength']==pad and len(base64.b64decode(actual['encrypted']))==pad+28
   assert result['metadata']['version']==harm['writePayload']['version'] and base64.b64decode(result['metadata']['commitment'])==base64.b64decode(harm['writePayload']['commitment'])
   expected_bounds=[('name',0,53),('name',53,53),('name',54,257),('name',257,257),('about',0,128),('about',128,128),('about',129,254),('about',253,254),('about',254,512),('about',512,512)]
   assert [(x['field'],x['bytes'],x['paddedLength']) for x in result['lengthBoundaries']]==expected_bounds
   payment=result['payment'];plain=base64.b64decode(payment['plain']);assert payment['paddedLength']==554 and base64.b64decode(payment['paddedPlain'])==len(plain).to_bytes(4,'little')+plain+bytes(554-4-len(plain)) and len(base64.b64decode(payment['encrypted']))==582
   report.update(passed=True,harmonyFiveFieldsDecryptedByOriginalTarget=True,paddedBytesIndependentlyCompared=True,originalAndroidFreshVectorsProduced=True,sdkVersionAndCommitmentMatchHarmony=True,accessKeyOriginalSdkOutputRecorded=True,harmonyAccessKeyComparison='not supplied by this frozen HARM result',originalPaymentLength554AndLittleEndianChecked=True)
   if a.reference_version>=2:
    assert result['schemaVersion']==2 and base64.b64decode(result['harmonyPaymentDecryptedByOriginalWithLength'])==bytes([19,0,2,0])
    avatar=result['avatar'];binary=bytes((n*17)%256 for n in range(43))
    assert base64.b64decode(avatar['plain'])==binary and len(base64.b64decode(avatar['encrypted']))==avatar['ciphertextLength']==len(binary)+28
    assert avatar['noTextPadding'] and avatar['originalInputStreamReadChunkSizes']==[1,7,16,17,64] and avatar['tamperRejectedByOriginalInputStream']
    report.update(harmonyPaymentDecryptedByOriginalTarget=True,originalAndroidAvatarStreamVectorsProduced=True,originalAvatarStreamChunkingAndTamperPassed=True)
   if a.reference_version>=4:
    from zipfile import ZipFile
    with ZipFile(observer) as archive:original_inputs=json.loads(archive.read('assets/incoming.json'))['nameInputs']
    assert len(result['profileNames'])==len(original_inputs)==49
    for row,parts in zip(result['profileNames'],original_inputs):
     assert row['givenInput']==parts[0] and row['familyInput']==parts[1]
     assert all(isinstance(row[field],str) for field in ['givenName','familyName','joinedName','serializedName']) and isinstance(row['isCJKV'],bool)
    avatars=result['harmonyAvatarsDecryptedByOriginal'];assert len(avatars)==len(harm['avatars'])==5
    for actual,vector in zip(avatars,harm['avatars']):
     assert actual['allFiveChunkReadsMatch'] and actual['plainBytes']==len(base64.b64decode(vector['plain'])) and actual['cipherBytes']==len(base64.b64decode(vector['encrypted']))==actual['plainBytes']+28
    report.update(harmonyFiveAvatarsDecryptedByOriginalTarget=True,actualOriginalProfileNamesProduced=True,
                  profileNameInputCount=49,originalIcuVersion=result['originalIcuVersion'])
  except BaseException as error:report.update(errorType=type(error).__name__,error=str(error),passed=False)
  finally:
   cleanup={}
   for pkg in packages:
    entry={'attemptedInstall':pkg in attempted,'preservedPreexisting':preexisting.get(pkg,False)};cleanup[pkg]=entry
    if pkg in attempted and not preexisting.get(pkg,True):
     try:command('shell','am','force-stop',pkg)
     except BaseException as e:entry['forceStopErrorType']=type(e).__name__
     try:entry['uninstallOutput']=command('uninstall',pkg)
     except BaseException as e:entry['uninstallErrorType']=type(e).__name__
     try:entry['absenceVerified']=pkg not in inventory('packages-after-cleanup-'+pkg);entry['uninstalled']=entry['absenceVerified']
     except BaseException as e:entry['absenceCheckErrorType']=type(e).__name__
   report['packageCleanup']=cleanup
   if target_package in attempted and not preexisting.get(target_package,True):
    try:report['ownedAnrCleanup']=cleanup_anr()
    except BaseException as e:report['ownedAnrCleanupErrorType']=type(e).__name__
   try:command('shell','rm','-f',remote)
   except BaseException as e:report['ownUiDumpCleanupErrorType']=type(e).__name__
   report['passed']=report['passed'] and all(cleanup[pkg].get('absenceVerified',False) for pkg in attempted)
   if target_package in attempted:report['passed']=report['passed'] and report.get('ownedAnrCleanup',{}).get('ownedDialogAbsenceVerified',False)
  held=False
except BaseException as error:report.update(errorType=type(error).__name__,error=str(error),passed=False)
finally:
 report['endedAtEpoch']=time.time();(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8');print(json.dumps({k:report.get(k) for k in ['passed','applicationInstalled','harmonyFiveFieldsDecryptedByOriginalTarget','sdkVersionAndCommitmentMatchHarmony','errorType','error']}))
raise SystemExit(0 if report['passed'] else 1)
