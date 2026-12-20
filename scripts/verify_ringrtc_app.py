"""Exercise real native factory lifecycles inside an OHOS application."""
from pathlib import Path
import argparse,hashlib,json,re,shutil,subprocess,time
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
p=argparse.ArgumentParser();p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');p.add_argument('--grant-microphone',action='store_true');p.add_argument('--require-concurrent',action='store_true');p.add_argument('--require-offer',action='store_true');p.add_argument('--require-video',action='store_true');p.add_argument('--require-camera',action='store_true');p.add_argument('--require-ice',action='store_true');p.add_argument('--grant-camera',action='store_true');a=p.parse_args()
if a.require_video:a.require_offer=True
if a.require_camera:a.require_offer=True;a.grant_camera=True
out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
build=json.loads(a.build_report.read_text());assert build['passed'];hap=Path(build['hap']['path'])
with hap.open('rb') as stream:assert hashlib.file_digest(stream,'sha256').hexdigest()==build['hap']['sha256']
shutil.copyfile(hap,out/'subject.hap');hap=out/'subject.hap'
bundle='org.signal.ringrtc.ohos.audit';hdc=str(hdc_bin());report={'passed':False,'agentResult':False,'productParityClaim':False,'build':build,'scope':'Application-process OHAudio device enumeration and factory lifetime, no calls or capture'}
owned_install=False;owned_dumps=set()
(out/'executed-script.py').write_bytes(Path(__file__).read_bytes())
def command(*values):
 r=subprocess.run([hdc,'-t',a.serial,*map(str,values)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
 if r.returncode or '[Fail]' in r.stdout:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout
def installed_bundles():
 lines=[line.strip() for line in command('shell','bm','dump','-a').splitlines() if line.strip()]
 assert lines and re.fullmatch(r'ID: \d+:',lines[0]), 'Cannot verify complete package-list format'
 packages=set()
 for line in lines:
  if re.fullmatch(r'ID: \d+:',line):continue
  assert re.fullmatch(r'[A-Za-z0-9_]+(?:\.[A-Za-z0-9_-]+)+',line), 'Unexpected package-list row'
  packages.add(line)
 assert 'com.ohos.permissionmanager' in packages, 'Missing independent system-package anchor'
 return packages
def dump(name):
 remote=re.search(r'/data/\S+\.json',command('shell','uitest','dumpLayout'));assert remote
 owned_dumps.add(remote.group())
 value=command('shell','cat',remote.group());(out/(name+'.json')).write_text(value,encoding='utf8');return value
def result_text(payload):
 def walk(n):
  at=n.get('attributes',{});rows=[at.get('text','')] if at.get('id')=='ringrtc-result' else []
  for c in n.get('children',[]):rows.extend(walk(c))
  return rows
 return '\n'.join(walk(json.loads(payload)))
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 before=installed_bundles()
 assert bundle not in before, 'Preserve preexisting package'
 try:
  owned_install=True
  report['install']=command('install',hap);assert 'successfully' in report['install'];command('shell','aa','force-stop',bundle)
  command('shell','aa','start','-a','EntryAbility','-b',bundle)
  deadline=time.monotonic()+50
  while time.monotonic()<deadline:
   if 'ringrtc-run' in dump('startup'):break
   time.sleep(1)
  else:raise AssertionError('Application did not open')
  own_pid=command('shell','pidof',bundle).strip()
  assert re.fullmatch(r'\d+',own_pid),'Cannot identify the owned application process'
  report['ownPidBeforeRun']=own_pid
  action=tap_control(hdc,a.serial,'ringrtc-run','factory',out/'before.json');assert action['performed'];report['action']=action
  deadline=time.monotonic()+(120 if a.require_ice else 90);output=''
  while time.monotonic()<deadline:
   payload=dump('running');output=result_text(payload)
   if not command('shell','pidof',bundle).strip():
    report['ownedProcessExitedBeforeResult']=True
    raise RuntimeError('The owned native process exited before returning its result')
   if a.grant_microphone and not report.get('permissionAction'):
    def controls(node):
     rows=[node.get('attributes',{})]
     for child in node.get('children',[]):rows.extend(controls(child))
     return rows
    allow=[r for r in controls(json.loads(payload)) if r.get('text') in ['允许','仅在使用中允许','仅使用期间允许','While in use','Allow only while in use','Allow'] and r.get('visible')=='true']
    if len(allow)==1:
     row=allow[0];x1,y1,x2,y2=map(int,re.findall(r'-?\d+',row['bounds']));command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));report['permissionAction']={'text':row['text'],'bounds':row['bounds'],'realUi':True}
   if a.grant_camera and not report.get('cameraPermissionAction'):
    def controls(node):
     rows=[node.get('attributes',{})]
     for child in node.get('children',[]):rows.extend(controls(child))
     return rows
    allow=[r for r in controls(json.loads(payload)) if r.get('text') in ['允许','仅在使用中允许','仅使用期间允许','While in use','Allow only while in use','Allow'] and r.get('visible')=='true']
    if len(allow)==1:
     row=allow[0];x1,y1,x2,y2=map(int,re.findall(r'-?\d+',row['bounds']));command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));report['cameraPermissionAction']={'text':row['text'],'bounds':row['bounds'],'realUi':True}
   if output.startswith(('PASS','FAIL')):break
   time.sleep(1)
  (out/'execution.txt').write_text(output,encoding='utf8')
  if a.require_ice:
   assert output.startswith('PASS factory/device/ice lifecycle'),output
  elif a.require_video:
   assert output.startswith('PASS 3 factory/device/video lifecycles'),output
  elif a.require_camera:
   assert output.startswith('PASS 3 factory/device/offer/camera lifecycles'),output
  elif a.require_offer:
   assert output.startswith('PASS 3 factory/device/offer lifecycles'),output
  else:
   assert output.startswith('PASS 3 factory/device lifecycles'),output
  records=[json.loads(line) for line in output.splitlines()[1:] if line.startswith('{')]
  if a.require_ice:
   devices=[r for r in records if 'inputs' in r];ices=[r for r in records if r.get('iceConnected') is True]
   assert len(devices)==1 and len(ices)==1,records
   assert devices[0]['backend']=='ohaudio' and devices[0]['inputs'] and devices[0]['outputs'],devices
   ice=ices[0]
   assert ice.get('hasAudio') and ice.get('candidatesA',0)>0 and ice.get('candidatesB',0)>0,ice
   assert ice.get('turn') is False and ice.get('rtpMediaClaim') is False and ice.get('productParityClaim') is False,ice
   report['iceExecution']=ice
   report['scope']='Native same-process host ICE connected; not TURN/RTP/Signal call'
  elif a.require_offer:
   devices=[r for r in records if 'inputs' in r];offers=[r for r in records if r.get('localOfferAnswer') is True]
   assert len(devices)==3 and len(offers)==3,records
   assert all(r['backend']=='ohaudio' and r['inputs'] and r['outputs'] for r in devices),devices
   assert all(r.get('hasAudio') and r.get('offerBytes',0)>0 and r.get('answerBytes',0)>0 for r in offers),offers
   if a.require_video:
    assert all(r.get('hasVideo') and r.get('framesPushed',0)>=1 for r in offers),offers
    report['scope']='Native PeerConnection audio+video offer/answer; synthetic VideoSource frames (not OH Camera)'
   elif a.require_camera:
    camera=[line for line in output.splitlines() if line.startswith('PASS OHCamera')]
    assert camera and 'open-close' in camera[0],output
    report['cameraExecution']=camera[0]
    report['scope']='Native PeerConnection offer/answer; OH Camera manager open-close'
   else:
    report['scope']='Native PeerConnection createOffer/answer local exchange; OHAudio factory'
   report['offerExecution']=offers[0]
  else:
   assert len(records)==3
   assert all(r['backend']=='ohaudio' and r['inputs'] and r['outputs'] for r in records),records
  audio=[line for line in output.splitlines() if line.startswith('PASS OHAudio')]
  if audio:report['audioExecution']=audio[0];report['scope']='Native factory and OHAudio output lifecycle; '+('permission-granted input callback/mute/restart' if a.grant_microphone else 'microphone permission rejection')
  if a.grant_microphone:
   assert audio and 'capture callbacks=' in audio[0],audio
   if a.require_concurrent:
    assert 'concurrent input_cb=' in audio[0] and 'output_cb=' in audio[0] and 'call-pattern' in audio[0],audio
    report['scope']='Native factory and OHAudio concurrent call-pattern input+output; permission-granted capture'
   else:
    assert 'mute-unmute-stop-restart' in audio[0],audio
  # UI dumps already preserve the result without leaving a shared screenshot.
  report.update(passed=True,devices=(devices if (a.require_offer or a.require_ice) else records))
 except Exception as error:
  report['error']=type(error).__name__+': '+str(error)
  try:dump('failure')
  except Exception:pass
  try:
   if report.get('ownPidBeforeRun'):
    (out/'owned-process-hilog.txt').write_text(command('shell','hilog','-x','-P',report['ownPidBeforeRun']),encoding='utf8')
  except Exception:pass
  raise
 finally:
  errors=[]
  if owned_install:
   for values in [('shell','aa','force-stop',bundle),('uninstall',bundle)]:
    try:command(*values)
    except Exception as error:errors.append(str(error))
   try:
    report['absenceVerified']=bundle not in installed_bundles()
   except Exception as error:errors.append(str(error));report['absenceVerified']=False
  for remote in sorted(owned_dumps):
   try:command('shell','rm','-f',remote)
   except Exception as error:errors.append(str(error))
  report['cleanupErrors']=errors
  if errors or (owned_install and not report.get('absenceVerified')):report['passed']=False
  (out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
  if not report['passed'] and not report.get('error'):raise RuntimeError('Owned package cleanup failed')
print(json.dumps(report,ensure_ascii=False))
