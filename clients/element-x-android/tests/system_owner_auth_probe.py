"""Read genuine OS credential availability; never enroll, unlock or fabricate owner auth."""
from pathlib import Path
import argparse,hashlib,json,re,shlex,subprocess,sys,time
ROOT=Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
from freeze_component import freeze
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');a=p.parse_args();project=a.project.resolve();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
bundle=json.loads((project/'AppScope/app.json5').read_text())['app']['bundleName'];assert bundle=='io.element.x.harmony.modern.qrfinal';hdc=str(hdc_bin());digest,receipt=freeze(project,out)
report={'passed':False,'kind':'real-useriam-credential-availability','agentResult':False,'fullClientParity':False,'completeTaskPass':False,'ownerAuthenticationSuccessClaim':False,'credentialsChanged':False,'artifactSha256':digest,'testSourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest()};(out/'test-source.py').write_bytes(Path(__file__).read_bytes())
def command(*args):
 if args and args[0]=='shell':args=('shell',' '.join(shlex.quote(str(x)) for x in args[1:]))
 r=subprocess.run([hdc,'-t',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=90);assert r.returncode==0,'Device command failed';return r.stdout

def installed():return bool(re.search(r'^\s*'+re.escape(bundle)+r'\s*$',command('shell','bm','dump','-a'),re.M))
def walk(node):
 yield node.get('attributes',{})
 for child in node.get('children',[]):yield from walk(child)
existed=None;attempted=False
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 try:
  existed=installed();report['packageExistedBefore']=existed;assert not existed,'Pre-existing application protected';attempted=True
  report['install']=command('install','-r',out/'subject.hap');assert 'success' in report['install'].lower(),'Installation failed';report['launch']=command('shell','aa','start','-a','EntryAbility','-b',bundle);time.sleep(3)
  for attempt in range(30):
   report['action']=tap_control(hdc,a.serial,'system-auth-check','availability',out/'before.json',action_type='click')
   if report['action']['performed']:break
   time.sleep(1)
  assert report['action']['performed']
  remote=re.search(r'/data/\S+\.json',command('shell','uitest','dumpLayout'));assert remote;payload=command('shell','cat',remote.group());tree=json.loads(payload)
  # No OAuth flow or SDK session is started in this probe, so layout has no codes/tokens.
  (out/'result.json').write_text(payload,encoding='utf8');value=next(x['text'] for x in walk(tree) if x.get('id')=='system-auth-availability');report['availability']=json.loads(value);assert set(report['availability'])=={'pin','face','fingerprint'};report['passed']=True
 except BaseException as error:
  report['errorType']=type(error).__name__
  logs=command('shell','hilog','-z','10000');private=ROOT/'work/elementx-oauth-runtime-private'/('startup-'+out.name+'.log');private.write_text(logs,encoding='utf8');report['startupLogSha256']=hashlib.sha256(logs.encode()).hexdigest()
 finally:
  if existed is False:
   try:
    if attempted and installed():command('shell','aa','force-stop',bundle);command('uninstall',bundle)
    report['absenceVerified']=not installed()
    if not report['absenceVerified']:report['passed']=False
   except BaseException:report['absenceVerified']=False;report['passed']=False
  else:report['absenceVerified']=False
  (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
