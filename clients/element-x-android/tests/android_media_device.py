"""Original Android app accepts invite and decrypts Harmony encrypted image media.

Requires Element X session as @bob (not @alice). Prior EX-01 media-dual-v1
Android miss was alice still logged in — room appeared without Accept.
"""
import argparse,hashlib,json,pathlib,re,subprocess,sys,time,xml.etree.ElementTree as ET
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import android_sdk
p=argparse.ArgumentParser();p.add_argument('--handoff',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--handoff-timeout',type=int,default=600);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);adb=str(android_sdk()/'platform-tools/adb.exe');package='io.element.android.x.debug'
bob_pw=(ROOT/'_sources/integration-services/private/matrix-bob-password.txt').read_text().strip()
BOB='@bob:127.0.0.1:18769';ALICE='@alice:127.0.0.1:18769'
report={'passed':False,'agentResult':False,'fullClientParity':False,'feature':'android-dual-encrypted-image','steps':[],'acceptPath':'ui'}
def command(*args):
 r=subprocess.run([adb,'-s',a.serial,*map(str,args)],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
 if r.returncode:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout
def dump(name):
 remote='/sdcard/element-dual-media.xml'
 for attempt in range(4):
  try:
   command('shell','uiautomator','dump',remote);command('pull',remote,out/(name+'.xml'));tree=ET.fromstring((out/(name+'.xml')).read_text(encoding='utf8'));return tree
  except Exception:
   if attempt==3:raise
   time.sleep(1)
def click(node,name):
 x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds')));assert x2>x1 and y2>y1
 command('shell','input','tap',(x1+x2)//2,(y1+y2)//2);report['steps'].append({'action':name,'bounds':node.get('bounds'),'realUi':True});time.sleep(2)
def clickable(node,tree):
 parents={child:parent for parent in tree.iter() for child in parent};cur=node
 while cur is not None:
  if cur.get('clickable')=='true':return cur
  cur=parents.get(cur)
 return node
def texts(tree):
 return {(n.get('text') or '').strip() for n in tree.iter('node') if (n.get('text') or '').strip()}
def tap_text(tree,value,name=None):
 nodes=[n for n in tree.iter('node') if n.get('text')==value]
 assert nodes,'Native text missing: '+value
 click(clickable(nodes[0],tree),name or value);return dump('after-'+(name or value).replace(' ','-'))
def fill(rid,value,name):
 tree=dump('fill-'+name);field=next(n for n in tree.iter('node') if n.get('resource-id')==rid)
 click(field,name);command('shell','input','keycombination','113','29');command('shell','input','keyevent','67')
 command('shell','input','text',value.replace(' ','%s'));time.sleep(1)
def wait_text(text,name,timeout=150):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump(name);nodes=[n for n in tree.iter('node') if n.get('text')==text]
  if nodes:return tree,nodes
  time.sleep(2)
 raise AssertionError('Native text did not appear: '+text)
def media_nodes(tree,candidates):
 found=[]
 for n in tree.iter('node'):
  text=(n.get('text') or '').strip();desc=(n.get('content-desc') or '').strip()
  if text in candidates or desc in candidates:found.append((n,text or desc))
 return found
def wait_media(candidates,name,timeout=240):
 deadline=time.monotonic()+timeout
 while time.monotonic()<deadline:
  tree=dump(name);found=media_nodes(tree,candidates)
  if found:return tree,found
  time.sleep(2)
 raise AssertionError('None of native media labels appeared (text/content-desc): '+','.join(candidates))
def open_media_viewer(tree,name):
 images=[n for n,_ in media_nodes(tree,['Image']) if (n.get('content-desc') or '')=='Image']
 if not images:images=[n for n in tree.iter('node') if (n.get('content-desc') or '').lower()=='image']
 assert images,'Decrypted Image content-desc missing for media viewer'
 click(images[0],name+'-open-image');time.sleep(2);viewer=dump(name+'-viewer');capture(name+'-viewer')
 descs={(n.get('content-desc') or '') for n in viewer.iter('node')}
 assert {'Save','Share'} <= descs or {'Open with','Save','Share'} <= descs,'Media viewer actions missing after decrypt: '+str(sorted(descs))
 report[name+'ViewerActions']=sorted(x for x in descs if x)
 if any((n.get('content-desc') or '')=='Back' for n in viewer.iter('node')):
  back=[n for n in viewer.iter('node') if (n.get('content-desc') or '')=='Back'][0];click(back,name+'-viewer-back')
 else:
  command('shell','input','keyevent','4');time.sleep(1)
def capture(name):
 command('shell','screencap','-p','/sdcard/element-dual-media.png');command('pull','/sdcard/element-dual-media.png',out/(name+'.png'))
def drain_ftue(tree):
 labels=texts(tree)
 if 'Skip' in labels and "Confirm that it's you" in labels:return tap_text(tree,'Skip','skip-verification')
 if 'OK' in labels and any('notification' in t.lower() for t in labels):
  tree=tap_text(tree,'OK','notif-ok');tree=dump('notif-perm')
  if 'Allow' in texts(tree):tree=tap_text(tree,'Allow','notif-allow')
  return tree
 if any(t.startswith('Help improve Element X') for t in labels) and 'Not now' in labels:
  return tap_text(tree,'Not now','decline-analytics')
 if 'Device verified' in labels and 'Continue' in labels:return tap_text(tree,'Continue','verified-continue')
 return tree
def login_bob():
 tree=dump('login-start');labels=texts(tree)
 if 'Sign in manually' in labels:tree=tap_text(tree,'Sign in manually','manual-sign-in')
 if 'Change account provider' in texts(tree):tree=tap_text(tree,'Change account provider','change-provider')
 if 'Other' in texts(tree):tree=tap_text(tree,'Other','other-provider')
 tree=dump('provider-form')
 field=next((n for n in tree.iter('node') if n.get('resource-id')=='change_server-server'),None)
 if field is None:field=next(n for n in tree.iter('node') if n.get('class')=='android.widget.EditText')
 click(field,'hs-field');command('shell','input','text','http://127.0.0.1:18769');command('shell','input','keyevent','4');time.sleep(2)
 tree=dump('provider-entered')
 if '127.0.0.1:18769' in texts(tree):tree=tap_text(tree,'127.0.0.1:18769','provider-result')
 if 'Continue' in texts(tree):tree=tap_text(tree,'Continue','provider-continue');time.sleep(6)
 fill('login-email_username','bob','username');fill('login-password',bob_pw,'password')
 command('shell','input','keyevent','4');time.sleep(1)
 tree=dump('before-signin')
 cont=next((n for n in tree.iter('node') if n.get('resource-id')=='login-continue'),None)
 if cont is None:cont=next(n for n in tree.iter('node') if n.get('text')=='Continue')
 click(clickable(cont,tree),'sign-in');time.sleep(10)
 deadline=time.monotonic()+180
 while time.monotonic()<deadline:
  tree=dump('post-login');tree=drain_ftue(tree);labels=texts(tree)
  if 'Chats' in labels:report['bobLogin']=True;return tree
  time.sleep(2)
 raise AssertionError('Bob login did not reach Chats')
def ensure_bob(tree):
 # Already on Chats as bob: quick settings identity check.
 if 'Chats' in texts(tree):
  settings=[n for n in tree.iter('node') if n.get('resource-id')=='home_screen-settings']
  if settings:
   click(settings[0],'open-settings-identity');tree=dump('identity-settings');labels=texts(tree)
   if BOB in labels:
    report['androidIdentity']=BOB
    backs=[n for n in tree.iter('node') if (n.get('content-desc') or '')=='Back']
    if backs:click(backs[0],'identity-back')
    return dump('bob-chats')
   if ALICE in labels or any(t.startswith('@alice') for t in labels):
    report['androidIdentityWrong']=ALICE
    capture('wrong-identity-alice')
    tree=tap_text(tree,'Sign out','sign-out')
    if 'Sign out' in texts(tree):
     # confirm dialog — prefer right-side Sign out
     outs=[n for n in tree.iter('node') if n.get('text')=='Sign out']
     click(clickable(outs[-1],tree),'sign-out-confirm');time.sleep(4)
    tree=dump('after-alice-signout')
    return login_bob()
   # Unknown identity with Sign out available
   if 'Sign out' in labels:
    report['androidIdentityUnknown']=sorted(labels)[:20]
    tree=tap_text(tree,'Sign out','sign-out-unknown')
    outs=[n for n in tree.iter('node') if n.get('text')=='Sign out']
    if outs:click(clickable(outs[-1],tree),'sign-out-confirm-unknown');time.sleep(4)
    return login_bob()
  backs=[n for n in tree.iter('node') if (n.get('content-desc') or '')=='Back']
  if backs:click(backs[0],'settings-back-fallback')
 if 'Sign in manually' in texts(tree) or 'Be in your element' in texts(tree):
  return login_bob()
 raise AssertionError('Unable to establish Bob session; labels='+str(sorted(texts(tree))[:30]))
def find_accept(tree,room_name):
 parents={child:parent for parent in tree.iter() for child in parent}
 nodes=[n for n in tree.iter('node') if n.get('text')==room_name]
 if not nodes:return None
 row=nodes[0]
 while row is not None and not any(n.get('text')=='Accept' for n in row.iter('node')):row=parents.get(row)
 if row is None:return None
 accepts=[n for n in row.iter('node') if n.get('text')=='Accept']
 return accepts[0] if len(accepts)==1 else None
def wait_accept(room_name,timeout=180):
 deadline=time.monotonic()+timeout;last=None
 while time.monotonic()<deadline:
  tree=dump('invitation');last=tree;tree=drain_ftue(tree)
  accept=find_accept(tree,room_name)
  if accept is not None:return tree,accept
  # Invites filter (may be clipped at right edge) — clickable parent.
  inv=[n for n in tree.iter('node') if n.get('clickable')=='true' and any(c.get('text')=='Invites' for c in n.iter('node'))]
  if inv and 'Accept' not in texts(tree):
   click(inv[0],'invites-filter');time.sleep(2);continue
  if room_name in texts(tree) and 'Accept' not in texts(tree):
   # Room visible without Accept usually means wrong account (alice) — recheck once.
   report['acceptMissSnapshot']=True
  time.sleep(2)
 capture('invitation-failure')
 if last is not None:dump('invitation')
 raise AssertionError('Invitation accept control missing (need Bob session + invite row Accept/Decline)')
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
  tree=dump('startup');tree=drain_ftue(tree);tree=ensure_bob(tree);report['androidIdentity']=report.get('androidIdentity',BOB)
  tree,accept=wait_accept(handoff['roomName']);click(clickable(accept,tree),'accept-invitation');time.sleep(8)
  tree=dump('post-accept')
  if not on_app(tree):foreground();tree=dump('post-accept-relaunch')
  a.handoff.with_name('android-joined.json').write_text(json.dumps({'joined':True,'via':'ui-accept','identity':BOB,'agentResult':False}),encoding='utf8')
  report['uiAccept']=True
  deadline=time.monotonic()+180;nodes=None
  while time.monotonic()<deadline:
   tree=dump('joined')
   if not on_app(tree):foreground();continue
   tree=drain_ftue(tree)
   nodes=[n for n in tree.iter('node') if n.get('text')==handoff['roomName']]
   if nodes:break
   if 'Chats' not in texts(tree):foreground()
   time.sleep(2)
  assert nodes,'Native text did not appear after join: '+handoff['roomName']
  if not any(n.get('class')=='android.widget.EditText' for n in tree.iter('node')):click(nodes[0],'open-conversation')
  time.sleep(5);dump('conversation');capture('conversation')
  body=handoff.get('mediaBody','native-test.png');label=handoff.get('mediaLabel','Image');candidates=[body,label,'Image']
  deadline=time.monotonic()+240;matched=None;tree=None;found=[]
  while time.monotonic()<deadline:
   tree=dump('received-harmony-media')
   if not on_app(tree):foreground();continue
   found=media_nodes(tree,candidates)
   if found:matched=found[0][1];break
   time.sleep(2)
  assert matched,'None of native media labels appeared (text/content-desc): '+','.join(candidates)
  capture('received-harmony-media');report['androidDecryptedHarmonyMedia']=True;report['matchedText']=matched;report['matchedVia']='content-desc-or-text'
  images=[n for n in tree.iter('node') if 'Image' in (n.get('class') or '') or (n.get('content-desc') or '').lower().find('image')>=0]
  report['androidImageNodes']=len(images)
  open_media_viewer(tree,'live-media');report['androidMediaViewer']=True
  command('shell','am','force-stop',package);foreground();wait_text('Chats','restarted-chats')
  tree,nodes=wait_text(handoff['roomName'],'restarted-room');click(nodes[0],'reopen-conversation')
  tree,found=wait_media(candidates,'cold-decrypted-media',180);capture('cold-decrypted-media')
  open_media_viewer(tree,'cold-media');report['androidColdMediaDecryption']=True;report['androidColdMediaViewer']=True;report['passed']=True
  a.handoff.with_name('android-ready.json').write_text(json.dumps({'passed':True,'androidColdMediaDecryption':True,'androidMediaViewer':True,'uiAccept':True,'identity':BOB,'agentResult':False}),encoding='utf8')
 except Exception as error:
  report['error']=str(error)
  try:dump('failure');capture('failure')
  except Exception:pass
  raise
 finally:
  command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
