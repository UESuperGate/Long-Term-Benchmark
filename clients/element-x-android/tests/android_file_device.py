"""Original Android app accepts invite and decrypts Harmony encrypted file media."""
import argparse,hashlib,json,pathlib,re,subprocess,sys,time,xml.etree.ElementTree as ET
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import android_sdk
p=argparse.ArgumentParser();p.add_argument('--handoff',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--handoff-timeout',type=int,default=600);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);adb=str(android_sdk()/'platform-tools/adb.exe');package='io.element.android.x.debug'
report={'passed':False,'agentResult':False,'fullClientParity':False,'feature':'android-dual-encrypted-file','steps':[]}
def command(*args):
 r=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
 if r.returncode:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout
def dump(name):
 remote='/data/local/tmp/element-dual-file.xml'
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
def file_nodes(tree,candidates):
 # Element X file bubbles expose decrypted body as text=filename (content-desc often null).
 found=[]
 for n in tree.iter('node'):
  text=(n.get('text') or '').strip();desc=(n.get('content-desc') or '').strip()
  if text in candidates or desc in candidates:
   found.append((n,text or desc))
  # Extension/size line e.g. "TXT • 20 B" after decrypt also proves file render.
  if text.upper().startswith('TXT') and ('B' in text or 'b' in text):
   found.append((n,text))
 return found
def wait_file(candidates,name,timeout=240):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump(name);found=file_nodes(tree,candidates)
  if found:return tree,found
  time.sleep(2)
 raise AssertionError('None of native file labels appeared (text/content-desc): '+','.join(candidates))
def open_file_viewer(tree,name,body='native-test.txt'):
 # Tap the decrypted filename row to open media viewer (Open with / Save / Share).
 rows=[n for n,_ in file_nodes(tree,[body]) if (n.get('text') or '')==body]
 if not rows:
  rows=[n for n in tree.iter('node') if (n.get('text') or '')==body]
 assert rows,'Decrypted file body missing for viewer open'
 click(rows[0],name+'-open-file');time.sleep(3);viewer=dump(name+'-viewer');capture(name+'-viewer')
 descs={(n.get('content-desc') or '') for n in viewer.iter('node')}
 texts={(n.get('text') or '') for n in viewer.iter('node')}
 # File viewer uses Open with / Save / Share like image viewer.
 assert {'Save','Share'} <= descs or {'Open with','Save'} <= descs or {'Open with','Save','Share'} <= descs,'File viewer actions missing after decrypt: '+str(sorted(descs|texts))
 report[name+'ViewerActions']=sorted(x for x in (descs|texts) if x in {'Save','Share','Open with','Download','File'})
 # Leave viewer so cold-start path can reopen the room from Chats.
 if any((n.get('content-desc') or '')=='Back' for n in viewer.iter('node')):
  back=[n for n in viewer.iter('node') if (n.get('content-desc') or '')=='Back'][0];click(back,name+'-viewer-back')
 else:
  command('shell','input','keyevent','4');time.sleep(1)
 return viewer
def capture(name):
 command('shell','screencap','-p','/data/local/tmp/element-dual-file.png');command('pull','/data/local/tmp/element-dual-file.png',out/(name+'.png'))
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
  body=handoff.get('mediaBody','native-test.txt')
  label=handoff.get('mediaLabel','Encrypted file')
  candidates=[body,label,'File']
  deadline=time.monotonic()+240;matched=None;tree=None;found=[]
  while time.monotonic()<deadline:
   tree=dump('received-harmony-file')
   if not on_app(tree):foreground();continue
   found=file_nodes(tree,candidates)
   if found:matched=found[0][1];break
   time.sleep(2)
  assert matched,'None of native file labels appeared (text/content-desc): '+','.join(candidates)
  capture('received-harmony-file');report['androidDecryptedHarmonyFile']=True;report['matchedText']=matched;report['matchedVia']='content-desc-or-text'
  open_file_viewer(tree,'live-file',body);report['androidFileViewer']=True
  command('shell','am','force-stop',package);foreground();wait_text('Chats','restarted-chats')
  tree,nodes=wait_text(handoff['roomName'],'restarted-room');click(nodes[0],'reopen-conversation')
  tree,found=wait_file(candidates,'cold-decrypted-file',180);capture('cold-decrypted-file')
  open_file_viewer(tree,'cold-file',body);report['androidColdFileDecryption']=True;report['androidColdFileViewer']=True;report['passed']=True
  a.handoff.with_name('android-ready.json').write_text(json.dumps({'passed':True,'androidColdFileDecryption':True,'androidFileViewer':True,'agentResult':False}),encoding='utf8')
 except Exception as error:
  report['error']=str(error)
  try:dump('failure');capture('failure')
  except Exception:pass
  raise
 finally:
  command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
