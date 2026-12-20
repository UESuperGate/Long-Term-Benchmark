"""Real Android native reader against public byte fixtures; no camera/pair claim."""
import psutil
from pathlib import Path
import argparse,hashlib,json,re,secrets,shutil,subprocess,sys,time,xml.etree.ElementTree as ET
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import adb_bin
p=argparse.ArgumentParser();p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='emulator-5554');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
build=json.loads(a.build_report.read_text(encoding='utf8'));assert build['passed'] and build['kind']=='original-android-native-qr-reader-component-build'
bundle=build['bundle'];assert bundle in ['ltb.elementx.qrreader.base','ltb.elementx.qrreader.final']
apk=a.build_report.resolve().parent/'subject.apk';assert hashlib.sha256(apk.read_bytes()).hexdigest()==build['artifactSha256']
shutil.copy2(apk,out/'subject.apk');shutil.copy2(a.build_report,out/'build-report.json');(out/'test-source.py').write_bytes(Path(__file__).read_bytes())
private=ROOT/'work/elementx-qr-reader-private'/('device-'+secrets.token_hex(8));private.mkdir(parents=True);(private/'.gitignore').write_text('*\n',encoding='utf8')
report={'passed':False,'kind':'original-android-native-qr-reader-component-device','bundle':bundle,'readerVersion':build['readerVersion'],'artifactSha256':build['artifactSha256'],'testSourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'cameraClaim':False,'sdkLoginClaim':False,'completeTaskPass':False,'fullClientParity':False,'agentResult':False}
adb=str(adb_bin());remote='/data/local/tmp/ltb-elementx-qr-reader-'+secrets.token_hex(8)+'.xml'
def command(*args):
 result=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90)
 assert result.returncode==0,'Android device command failed';return result.stdout
def installed():return bool(re.search(r'^package:'+re.escape(bundle)+r'\s*$',command('shell','pm','list','packages',bundle),re.M))
def tree(name):
 command('shell','uiautomator','dump',remote);raw=command('shell','cat',remote);(private/(name+'.xml')).write_text(raw,encoding='utf8');report['lastLayoutSha256']=hashlib.sha256(raw.encode()).hexdigest();return ET.fromstring(raw)
phase='shared-device-lock';existed=None;attempted=False
with lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 try:
  phase='memory-before-install';report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576;report['minimumAvailableMiB']=2048;assert report['availableMiBBeforeInstall']>=2048,'Insufficient memory before installation'
  phase='protect-preexisting-app';existed=installed();report['packageExistedBefore']=existed;assert not existed,'Pre-existing application protected'
  phase='install';attempted=True;assert 'Success' in command('install','-r',out/'subject.apk'),'APK install failed'
  phase='launch';launch=command('shell','am','start','-W','-n',bundle+'/ltb.elementx.qrreader.ReaderActivity');report['launchStatusOk']='Status: ok' in launch;assert report['launchStatusOk'],'Activity did not start successfully'
  phase='real-ui-reader';deadline=time.monotonic()+60
  while time.monotonic()<deadline:
   layout=tree('ready');matches=[node for node in layout.iter('node') if node.get('text','').casefold()=='verify original qr reader' and node.get('enabled')=='true' and node.get('class')=='android.widget.Button' and node.get('package')==bundle]
   if len(matches)==1:
    coords=list(map(int,re.findall(r'\d+',matches[0].get('bounds',''))));assert len(coords)==4
    command('shell','input','tap',(coords[0]+coords[2])//2,(coords[1]+coords[3])//2);report['realUiClickPerformed']=True;break
   time.sleep(1)
  assert report.get('realUiClickPerformed'),'Original reader fixture button unavailable'
  phase='native-reader-byte-results';deadline=time.monotonic()+90
  while time.monotonic()<deadline:
   layout=tree('result');values=[node.get('text','') for node in layout.iter('node') if node.get('text','').startswith('{"')]
   if values:
    result=json.loads(values[0]);report['readerResult']=result;assert result['passed'] and len(result['checks'])==5 and all(row['bytesEqual'] for row in result['checks']);report['passed']=True;break
   time.sleep(1)
  assert report['passed'],'Native reader component timed out'
 except BaseException as error:
  report['errorType']=type(error).__name__;report['failedPhase']=phase
  try:
   log=command('logcat','-d','-v','brief');(private/'device-log.txt').write_text(log,encoding='utf8');report['deviceLogSha256']=hashlib.sha256(log.encode()).hexdigest()
  except BaseException:pass
 finally:
  if existed is False:
   try:
    if attempted and installed():command('shell','am','force-stop',bundle);command('uninstall',bundle)
    report['absenceVerified']=not installed()
    if not report['absenceVerified']:report['passed']=False
   except BaseException:report['absenceVerified']=False;report['passed']=False
  else:report['absenceVerified']=None
  try:command('shell','rm','-f',remote)
  except BaseException:report['ownedLayoutCleanupFailed']=True
  (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
