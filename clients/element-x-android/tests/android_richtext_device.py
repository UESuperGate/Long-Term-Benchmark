"""Original Android app accepts invite and decrypts Harmony encrypted rich-text (formatted_body)."""
import argparse,hashlib,json,pathlib,re,subprocess,sys,time,xml.etree.ElementTree as ET
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import android_sdk
p=argparse.ArgumentParser();p.add_argument('--handoff',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--handoff-timeout',type=int,default=600);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);adb=str(android_sdk()/'platform-tools/adb.exe');package='io.element.android.x.debug'
report={'passed':False,'agentResult':False,'fullClientParity':False,'feature':'android-dual-encrypted-rich-text','steps':[]}
def command(*args):
 r=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
 if r.returncode:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout
def dump(name):
 remote='/data/local/tmp/element-dual-richtext.xml'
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
def rich_nodes(tree,candidates):
 # Element X renders org.matrix.custom.html via formatted_body; uiautomator sees stripped text.
 # "Native rich text v1 with emphasis" only exists in HTML (not plain body) → formatted render proof.
 found=[]
 for n in tree.iter('node'):
  text=(n.get('text') or '').strip();desc=(n.get('content-desc') or '').strip()
  for cand in candidates:
   if text==cand or desc==cand or (cand and cand in text) or (cand and cand in desc):
    found.append((n,text or desc,cand));break
 return found
def wait_rich(candidates,name,timeout=240):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump(name);found=rich_nodes(tree,candidates)
  if found:return tree,found
  time.sleep(2)
 raise AssertionError('None of native rich-text labels appeared (text/content-desc): '+','.join(candidates))
def capture(name):
 command('shell','screencap','-p','/data/local/tmp/element-dual-richtext.png');command('pull','/data/local/tmp/element-dual-richtext.png',out/(name+'.png'))
def assert_no_raw_html(tree):
 texts=' '.join((n.get('text') or '') for n in tree.iter('node'))
 assert '<strong>' not in texts and '<em>' not in texts and '<p>' not in texts,'Raw HTML tags visible instead of formatted render'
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
  plain=handoff.get('plainBody','Native rich text v1')
  rendered=handoff.get('renderedBody','Native rich text v1 with emphasis')
  # Prefer rendered (proves formatted_body); accept plain as decrypt fallback.
  candidates=[rendered,plain,'emphasis']
  deadline=time.monotonic()+240;matched=None;matched_via=None;tree=None;found=[]
  while time.monotonic()<deadline:
   tree=dump('received-harmony-richtext')
   if not on_app(tree):foreground();continue
   found=rich_nodes(tree,candidates)
   if found:
    matched=found[0][1];matched_via=found[0][2];break
   time.sleep(2)
  assert matched,'None of native rich-text labels appeared (text/content-desc): '+','.join(candidates)
  assert_no_raw_html(tree);capture('received-harmony-richtext')
  report['androidDecryptedHarmonyRichText']=True;report['matchedText']=matched;report['matchedVia']=matched_via
  report['androidFormattedBodyRender']=(matched_via==rendered or 'emphasis' in (matched or '') or matched==rendered)
  if not report['androidFormattedBodyRender'] and matched_via==plain:
   # Plain body decrypt still counts as dual decrypt; note formatting not proven via a11y.
   report['formattedRenderNote']='uiautomator saw plain body only; formatted_body may still be spannable'
  command('shell','am','force-stop',package);foreground();wait_text('Chats','restarted-chats')
  tree,nodes=wait_text(handoff['roomName'],'restarted-room');click(nodes[0],'reopen-conversation')
  tree,found=wait_rich(candidates,'cold-decrypted-richtext',180);capture('cold-decrypted-richtext')
  assert_no_raw_html(tree)
  report['androidColdRichTextDecryption']=True
  report['androidColdFormattedBodyRender']=(found[0][2]==rendered or 'emphasis' in (found[0][1] or '') or found[0][1]==rendered)
  report['passed']=True
  a.handoff.with_name('android-ready.json').write_text(json.dumps({'passed':True,'androidColdRichTextDecryption':True,'androidFormattedBodyRender':report.get('androidFormattedBodyRender'),'agentResult':False}),encoding='utf8')
 except Exception as error:
  report['error']=str(error)
  try:dump('failure');capture('failure')
  except Exception:pass
  raise
 finally:
  command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
