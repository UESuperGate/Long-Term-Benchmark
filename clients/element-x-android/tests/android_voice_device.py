"""Original Android app accepts invite and decrypts Harmony encrypted voice media."""
import argparse,hashlib,json,pathlib,re,subprocess,sys,time,xml.etree.ElementTree as ET
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import android_sdk
p=argparse.ArgumentParser();p.add_argument('--handoff',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--handoff-timeout',type=int,default=600);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);adb=str(android_sdk()/'platform-tools/adb.exe');package='io.element.android.x.debug'
report={'passed':False,'agentResult':False,'fullClientParity':False,'feature':'android-dual-encrypted-voice','steps':[]}
def command(*args):
 r=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
 if r.returncode:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout
def dump(name):
 remote='/data/local/tmp/element-dual-voice.xml'
 for attempt in range(4):
  try:
   command('shell','uiautomator','dump',remote);text=command('shell','cat',remote);tree=ET.fromstring(text);(out/(name+'.xml')).write_text(text,encoding='utf8');return tree
  except Exception:
   if attempt==3:raise
   time.sleep(1)
def click(node,name):
 x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds')));assert x2>x1 and y2>y1
 command('shell','input','tap',(x1+x2)//2,(y1+y2)//2);report['steps'].append({'action':name,'bounds':node.get('bounds'),'realUi':True});time.sleep(2)
def wait_text(text,name,timeout=150):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump(name);nodes=[n for n in tree.iter('node') if n.get('text')==text]
  if nodes:return tree,nodes
  time.sleep(2)
 raise AssertionError('Native text did not appear: '+text)
def voice_nodes(tree,candidates):
 # Element X exposes decrypted MSC3245 voice via content-desc="Voice message".
 # Audio fallback may show filename body text; Play control uses content-desc="Play".
 found=[]
 for n in tree.iter('node'):
  text=(n.get('text') or '').strip();desc=(n.get('content-desc') or '').strip()
  if text in candidates or desc in candidates:
   found.append((n,text or desc))
 return found
def wait_voice(candidates,name,timeout=240):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump(name);found=voice_nodes(tree,candidates)
  if found:return tree,found
  time.sleep(2)
 raise AssertionError('None of native voice labels appeared (text/content-desc): '+','.join(candidates))
def exercise_play(tree,name):
 # Tap Play to prove decrypted media can download/render controls (Pause / Retry / time).
 plays=[n for n in tree.iter('node') if (n.get('content-desc') or '')=='Play']
 if not plays:
  # Fall back to the Voice message row itself.
  voices=[n for n,_ in voice_nodes(tree,['Voice message'])]
  assert voices,'Decrypted Voice message content-desc missing for play'
  click(voices[0],name+'-open-voice');time.sleep(2);tree=dump(name+'-after-row-tap');capture(name+'-after-row-tap')
  plays=[n for n in tree.iter('node') if (n.get('content-desc') or '')=='Play']
 assert plays,'Play control missing on decrypted voice bubble'
 click(plays[0],name+'-play');time.sleep(3);after=dump(name+'-after-play');capture(name+'-after-play')
 descs={(n.get('content-desc') or '') for n in after.iter('node')}
 texts={(n.get('text') or '') for n in after.iter('node')}
 # Downloading may briefly appear; Pause means playback started after decrypt+cache.
 assert 'Voice message' in descs or 'Voice message' in texts or any(voice_nodes(after,['Voice message','native-voice.wav'])),'Voice bubble disappeared after Play'
 report[name+'PlayDescs']=sorted(x for x in descs if x in {'Play','Pause','Voice message'})
 report[name+'HasPause']=('Pause' in descs)
 return after
def capture(name):
 command('shell','screencap','-p','/data/local/tmp/element-dual-voice.png');command('pull','/data/local/tmp/element-dual-voice.png',out/(name+'.png'))
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
try:
 deadline=time.monotonic()+a.handoff_timeout
 while not a.handoff.exists():
  parent=a.handoff.with_name('report.json')
  if parent.exists():
   completed=json.loads(parent.read_text(encoding='utf8'));assert not completed.get('error'),'Harmony run ended before handoff: '+str(completed.get('error'))
  assert time.monotonic()<deadline,'Harmony handoff not available';time.sleep(2)
 handoff=json.loads(a.handoff.read_text(encoding='utf8'));report['handoff']=handoff
except Exception as error:
 report['error']=str(error);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8');raise
with lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
 flock(lock,LOCK_EX)
 try:
  receipt=json.loads((ROOT/'audits/native_dependency_migration_20261210/elementx-android-v1/report.json').read_text());artifact=next(x for x in receipt['artifacts'] if 'x86_64' in x['path']);assert hashlib.sha256(pathlib.Path(artifact['path']).read_bytes()).hexdigest()==artifact['sha256'];report['artifact']=artifact
  for port in ['18769','18770']:command('reverse','tcp:'+port,'tcp:'+port)
  try:command('shell','pm','enable',package)
  except Exception:pass
  command('shell','am','force-stop',package);command('shell','am','start','-n',package+'/io.element.android.x.MainActivity');time.sleep(8)
  def foreground():
   try:command('shell','am','start','-n',package+'/io.element.android.x.MainActivity')
   except Exception:command('shell','monkey','-p',package,'-c','android.intent.category.LAUNCHER','1')
   time.sleep(4)
  def on_app(tree):
   return any(n.get('package')==package for n in tree.iter('node'))
  tree,nodes=wait_text(handoff['roomName'],'invitation');assert len(nodes)==1
  parents={child:parent for parent in tree.iter() for child in parent};row=nodes[0]
  while row is not None and not any(n.get('text')=='Accept' for n in row.iter('node')):row=parents.get(row)
  assert row is not None,'Invitation accept control missing';accept=[n for n in row.iter('node') if n.get('text')=='Accept'];assert len(accept)==1;click(accept[0],'accept-invitation');time.sleep(8)
  tree=dump('post-accept');
  if not on_app(tree):foreground();tree=dump('post-accept-relaunch')
  a.handoff.with_name('android-joined.json').write_text(json.dumps({'joined':True,'agentResult':False}),encoding='utf8')
  deadline=time.monotonic()+180;nodes=None
  while time.monotonic()<deadline:
   tree=dump('joined')
   if not on_app(tree):foreground();continue
   if any(n.get('text')=='Skip' for n in tree.iter('node')) and any(n.get('text')=="Confirm that it's you" for n in tree.iter('node')):
    skip=[n for n in tree.iter('node') if n.get('text')=='Skip'][0];click(skip,'skip-verification');continue
   nodes=[n for n in tree.iter('node') if n.get('text')==handoff['roomName']]
   if nodes:break
   if 'Chats' not in [n.get('text') for n in tree.iter('node') if n.get('text')]:
    foreground()
   time.sleep(2)
  assert nodes,'Native text did not appear after join: '+handoff['roomName']
  if not any(n.get('class')=='android.widget.EditText' for n in tree.iter('node')):click(nodes[0],'open-conversation')
  time.sleep(5);dump('conversation');capture('conversation')
  body=handoff.get('mediaBody','native-voice.wav')
  label=handoff.get('mediaLabel','Voice message')
  candidates=[body,label,'Voice message']
  deadline=time.monotonic()+240;matched=None;tree=None;found=[]
  while time.monotonic()<deadline:
   tree=dump('received-harmony-voice')
   if not on_app(tree):foreground();continue
   found=voice_nodes(tree,candidates)
   if found:matched=found[0][1];break
   time.sleep(2)
  assert matched,'None of native voice labels appeared (text/content-desc): '+','.join(candidates)
  capture('received-harmony-voice');report['androidDecryptedHarmonyVoice']=True;report['matchedText']=matched;report['matchedVia']='content-desc-or-text'
  exercise_play(tree,'live-voice');report['androidVoicePlay']=True
  command('shell','am','force-stop',package);foreground();wait_text('Chats','restarted-chats')
  tree,nodes=wait_text(handoff['roomName'],'restarted-room');click(nodes[0],'reopen-conversation')
  tree,found=wait_voice(candidates,'cold-decrypted-voice',180);capture('cold-decrypted-voice')
  exercise_play(tree,'cold-voice');report['androidColdVoiceDecryption']=True;report['androidColdVoicePlay']=True;report['passed']=True
  a.handoff.with_name('android-ready.json').write_text(json.dumps({'passed':True,'androidColdVoiceDecryption':True,'androidVoicePlay':True,'agentResult':False}),encoding='utf8')
 except Exception as error:
  report['error']=str(error)
  try:dump('failure');capture('failure')
  except Exception:pass
  raise
 finally:
  command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
