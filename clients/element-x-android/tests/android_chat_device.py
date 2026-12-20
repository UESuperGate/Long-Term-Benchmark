"""Original Android app accepts a private invite and exchanges encrypted text with Harmony."""
import argparse,hashlib,json,pathlib,re,subprocess,sys,time,xml.etree.ElementTree as ET
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import android_sdk
p=argparse.ArgumentParser();p.add_argument('--handoff',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--handoff-timeout',type=int,default=600);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);adb=str(android_sdk()/'platform-tools/adb.exe');package='io.element.android.x.debug'
report={'passed':False,'agentResult':False,'fullClientParity':False,'steps':[]}
def command(*args):
 r=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
 if r.returncode:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout
def dump(name):
 remote='/data/local/tmp/element-dual-chat.xml'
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
def capture(name):
 command('shell','screencap','-p','/data/local/tmp/element-dual.png');command('pull','/data/local/tmp/element-dual.png',out/(name+'.png'))
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
# Waiting for another platform must not hold the Android device lease.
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
  command('shell','am','force-stop',package);command('shell','monkey','-p',package,'-c','android.intent.category.LAUNCHER','1');time.sleep(8)
  tree,nodes=wait_text(handoff['roomName'],'invitation');assert len(nodes)==1
  parents={child:parent for parent in tree.iter() for child in parent};row=nodes[0]
  while row is not None and not any(n.get('text')=='Accept' for n in row.iter('node')):row=parents.get(row)
  assert row is not None,'Invitation accept control missing';accept=[n for n in row.iter('node') if n.get('text')=='Accept'];assert len(accept)==1;click(accept[0],'accept-invitation');time.sleep(8)
  tree,nodes=wait_text(handoff['roomName'],'joined')
  if not any(n.get('class')=='android.widget.EditText' for n in tree.iter('node')):click(nodes[0],'open-conversation')
  time.sleep(5);dump('conversation');capture('conversation')
  wait_text(handoff['harmonyMessage'],'received-harmony-message',180);capture('received-harmony-message');report['androidDecryptedHarmonyMessage']=True
  tree=dump('composer');fields=[n for n in tree.iter('node') if n.get('class')=='android.widget.EditText'];assert len(fields)==1,[n.get('resource-id') for n in fields]
  click(fields[0],'compose');command('shell','input','text',handoff['androidMessage'].replace(' ','%s'));command('shell','input','keyevent','4');tree=dump('send-ready')
  buttons=[n for n in tree.iter('node') if n.get('content-desc') in ['Send','Send message'] or n.get('text')=='Send'];assert len(buttons)==1,'Inspect native send control';click(buttons[0],'send-reply')
  wait_text(handoff['androidMessage'],'sent-reply');capture('sent-reply');report['androidNativeReply']=True
  command('shell','am','force-stop',package);command('shell','monkey','-p',package,'-c','android.intent.category.LAUNCHER','1');wait_text('Chats','restarted-chats')
  tree,nodes=wait_text(handoff['roomName'],'restarted-room');click(nodes[0],'reopen-conversation')
  wait_text(handoff['harmonyMessage'],'cold-decrypted');report['androidColdDecryption']=True;report['passed']=True
  a.handoff.with_name('android-ready.json').write_text(json.dumps({'passed':True,'androidColdDecryption':True,'agentResult':False}),encoding='utf8')
 except Exception as error:
  report['error']=str(error)
  try:dump('failure');capture('failure')
  except Exception:pass
  raise
 finally:
  command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
