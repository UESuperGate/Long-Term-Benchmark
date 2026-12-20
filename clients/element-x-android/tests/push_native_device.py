"""Native HTTP pusher register/unregister against real local Dendrite."""
import argparse,hashlib,json,pathlib,re,shlex,shutil,subprocess,sys,time
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--project',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();bundle='io.element.x.harmony.integration';binary=str(hdc_bin())
password=(ROOT/'_sources/integration-services/private/matrix-alice-password.txt').read_text().strip();redactions=[password]
PUSH_KEY='harmony-native-pushkey-v1';APP_ID='io.element.x.harmony.integration';GATEWAY='https://push.element.harmony.invalid/_matrix/push/v1/notify'
report={'passed':False,'agentResult':False,'platform':'harmony','kind':'real-vendor-service-native-ui','feature':'notifications-push-http-pusher','pushKey':PUSH_KEY,'appId':APP_ID,'gateway':GATEWAY}
def safe(text):
    for secret in redactions:text=text.replace(secret,'[redacted]')
    return text
def command(*values):
    args=[binary,'-t',a.serial,*values] if values[0]!='shell' else [binary,'-t',a.serial,'shell',shlex.join(values[1:])]
    r=subprocess.run(args,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
    if r.returncode or '[Fail]' in r.stdout:raise RuntimeError(safe(r.stdout+r.stderr))
    return r.stdout
def rows(node):
    yield node.get('attributes',{})
    for child in node.get('children',[]):yield from rows(child)
def dump(name):
    for _ in range(5):
        result=command('shell','uitest','dumpLayout');remote=re.search(r'/data/\S+\.json',result)
        if remote:break
        time.sleep(1)
    assert remote,'No UI hierarchy'
    raw=command('shell','cat',remote.group());(out/(name+'.json')).write_text(safe(raw),encoding='utf8');return list(rows(json.loads(raw)))
def wait(value,name,timeout=150):
    deadline=time.monotonic()+timeout
    while time.monotonic()<deadline:
        tree=dump(name);found=[r for r in tree if (r.get('id')==value or r.get('text')==value) and r.get('visible')=='true' and r.get('enabled')!='false']
        if found:return found
        target=next((r for r in tree if r.get('id')==value or r.get('text')==value),None);scroll=next((r for r in tree if r.get('type')=='Scroll' and r.get('visible')=='true'),None)
        if target and scroll:
            bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))));original=list(map(int,re.findall(r'-?\d+',target.get('origBounds',''))))
            if len(bounds)==4 and len(original)==4:
                x1,y1,x2,y2=bounds;up=original[1]>=y1;command('shell','uitest','uiInput','swipe',str(x1+12),str(y2-120 if up else y1+120),str(x1+12),str(y1+120 if up else y2-120),'600')
        elif scroll and not target and value in ['logout','notifications-open','push-register','push-unregister','notifications-back']:
            bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))))
            if len(bounds)==4:
                x1,y1,x2,y2=bounds;command('shell','uitest','uiInput','swipe',str(x1+12),str(y2-120),str(x1+12),str(y1+120),'600')
        time.sleep(.7)
    raise AssertionError('Timed out: '+value)
def tap(value,name,text=None):
    found=wait(value,name+'-before')
    if len(found)>1:
        def dialogs(node):
            if node.get('attributes',{}).get('type')=='AlertDialog':yield node
            for child in node.get('children',[]):yield from dialogs(child)
        dialog=list(dialogs(json.loads((out/(name+'-before.json')).read_text(encoding='utf8'))))
        if len(dialog)==1:found=[r for r in rows(dialog[0]) if r.get('text')==value and r.get('visible')=='true']
    assert len(found)==1,(value,len(found));r=found[0];x1,y1,x2,y2=map(int,re.findall(r'-?\d+',r['bounds']));assert x2>x1 and y2>y1
    command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2))
    if text is not None:
        for attempt in range(1,4):
            command('shell','uitest','uiInput','keyEvent','2072','2017');command('shell','uitest','uiInput','keyEvent','2055');command('shell','uitest','uiInput','text',text);time.sleep(.6)
            keyboard=dump(f'{name}-keyboard-{attempt}')
            on_app=any(item.get('id') in ['login-title','rooms-title','notifications-title','homeserver-next',value] for item in keyboard)
            if not on_app:
                start();wait(value,f'{name}-refocus-{attempt}');command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));continue
            if value=='login-password' and any(item.get('id')=='login-submit' and item.get('enabled')!='false' for item in keyboard):
                if any(item.get('id')=='KeyboardCanvas' and item.get('visible')=='true' for item in keyboard):command('shell','uitest','uiInput','keyEvent','2')
                break
            if any(item.get('id')==value and item.get('text')==text for item in keyboard):
                if any(item.get('id')=='KeyboardCanvas' and item.get('visible')=='true' for item in keyboard):command('shell','uitest','uiInput','keyEvent','2')
                break
            if any(item.get('id')=='KeyboardCanvas' and item.get('visible')=='true' for item in keyboard):
                command('shell','uitest','uiInput','keyEvent','2');time.sleep(.3)
            command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2))
        else:
            raise AssertionError('Failed to enter text into '+value)
    report.setdefault('steps',[]).append({'name':name,'id':value,'bounds':r['bounds'],'realUi':True,'input':text is not None});time.sleep(.5)
def capture(name):
    command('shell','uitest','screenCap','-p','/data/local/tmp/element-client.png');command('file','recv','/data/local/tmp/element-client.png',str(out/(name+'.png')))
def start():
    command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');deadline=time.monotonic()+90
    while time.monotonic()<deadline:
        time.sleep(1);tree=dump('startup-ready')
        if any(r.get('id') in ['homeserver-next','login-title','rooms-title','client-error','notifications-title'] for r in tree):return
    raise AssertionError('Client startup did not settle')
def text_of(tree,value):
    row=next((r for r in tree if r.get('id')==value and r.get('visible')=='true'),None)
    assert row,value;return row.get('text') or ''
def list_pushers():
    return api('/pushers').get('pushers') or []
def matching_pushers(pushers=None):
    rows=list_pushers() if pushers is None else pushers
    return [p for p in rows if p.get('pushkey')==PUSH_KEY and p.get('app_id')==APP_ID]
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes());shutil.copyfile(project/'integration-source-binding.json',out/'integration-source-binding.json')
import urllib.request
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));observer_token=''
def api(path,body=None,method=None):
    headers={'Content-Type':'application/json'}
    if observer_token:headers['Authorization']='Bearer '+observer_token
    data=None if body is None else json.dumps(body).encode()
    request=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,data=data,headers=headers,method=method)
    with opener.open(request,timeout=40) as response:return json.load(response) if response.length!=0 else {}
with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock,LOCK_EX);shutil.copyfile(project/'entry/build/default/outputs/default/entry-default-unsigned.hap',out/'subject.hap');shutil.copyfile(project/'.benchmark-build-receipt.json',out/'build-receipt.json')
    digest=hashlib.sha256((out/'subject.hap').read_bytes()).hexdigest();assert any(x['sha256']==digest for x in json.loads((out/'build-receipt.json').read_text())['artifacts']);report['artifactSha256']=digest
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock,LOCK_EX)
    try:
        for port in ['18769','18770']:
            if a.serial+'    tcp:'+port+' tcp:'+port+'    [Reverse]' not in command('fport','ls'):command('rport','tcp:'+port,'tcp:'+port)
        report['reset']=command('uninstall',bundle)
        report['install']=command('install','-r',str(out/'subject.hap'));start();tree=dump('initial')
        if any(r.get('id')=='logout' for r in tree):tap('logout','initial-logout')
        tap('homeserver-next','connect');wait('login-title','login-discovery');tap('login-username','username','alice');tap('login-password','password',password);tap('login-submit','sign-in');wait('rooms-title','authenticated')
        observer_token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':'alice'},'password':password,'initial_device_display_name':'Private push observer'})['access_token'];redactions.append(observer_token)
        before=matching_pushers();report['pushersBefore']=before
        for stale in before:
            try:api('/pushers/set',{'pushkey':PUSH_KEY,'app_id':APP_ID,'kind':None},method='POST')
            except Exception as error:report.setdefault('staleCleanupErrors',[]).append(safe(str(error)))
        tap('notifications-open','open-notifications');wait('notifications-title','notifications-screen')
        assert text_of(dump('notifications-status'),'push-status')=='Not registered'
        assert text_of(dump('notifications-key'),'push-key')==PUSH_KEY
        tap('push-register','register-pusher')
        deadline=time.monotonic()+60
        while time.monotonic()<deadline:
            tree=dump('push-registered')
            err=next((r.get('text','') for r in tree if r.get('id')=='client-error' and r.get('visible')=='true'),None)
            if err:raise AssertionError('Register pusher failed: '+err)
            if text_of(tree,'push-status')=='Registered':break
            time.sleep(.7)
        else:
            raise AssertionError('UI did not show Registered')
        report['nativeRegisterUi']=True;capture('push-registered')
        deadline=time.monotonic()+45;matched=[]
        while time.monotonic()<deadline:
            matched=matching_pushers()
            if matched:break
            time.sleep(1)
        assert matched,'Homeserver GET /pushers missing registered pusher'
        report['serverPusher']=matched[0];report['nativeSetPusher']=True
        assert matched[0].get('data',{}).get('url')==GATEWAY or matched[0].get('data',{}).get('url','').startswith('http'),matched[0]
        tap('push-unregister','unregister-pusher')
        deadline=time.monotonic()+60
        while time.monotonic()<deadline:
            tree=dump('push-unregistered')
            err=next((r.get('text','') for r in tree if r.get('id')=='client-error' and r.get('visible')=='true'),None)
            if err:raise AssertionError('Unregister pusher failed: '+err)
            if text_of(tree,'push-status')=='Not registered':break
            time.sleep(.7)
        else:
            raise AssertionError('UI did not show Not registered')
        report['nativeUnregisterUi']=True;capture('push-unregistered')
        deadline=time.monotonic()+45
        while time.monotonic()<deadline:
            if not matching_pushers():break
            time.sleep(1)
        else:
            raise AssertionError('Homeserver still lists pusher after delete')
        report['nativeDeletePusher']=True
        report['passed']=True
        tap('notifications-back','back-rooms');wait('rooms-title','rooms-after-notifications')
        tap('logout','final-logout');wait('homeserver-next','final-logged-out')
    except Exception as error:
        report['error']=safe(str(error))
        try:dump('failure');capture('failure')
        except Exception:pass
        raise
    finally:
        if observer_token:
            try:api('/logout',{})
            except Exception:pass
        command('shell','aa','force-stop',bundle);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
