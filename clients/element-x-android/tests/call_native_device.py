"""Native Matrix m.call.notify stub against real local Dendrite (no RingRTC/VoIP media)."""
import argparse,hashlib,json,pathlib,re,shlex,shutil,subprocess,sys,time,urllib.parse,urllib.request,urllib.error
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--project',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();bundle='io.element.x.harmony.integration';binary=str(hdc_bin())
password=(ROOT/'_sources/integration-services/private/matrix-alice-password.txt').read_text().strip();redactions=[password]
report={'passed':False,'agentResult':False,'platform':'harmony','kind':'real-vendor-service-native-ui','feature':'matrix-call-notify-stub','voipMedia':False,'ringRtc':False}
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
        elif scroll and not target and value in ['logout','call-notify-send','call-refresh','room-leave','room-details-back']:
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
            on_app=any(item.get('id') in ['login-title','rooms-title','room-details-title','homeserver-next',value,'new-room-name'] for item in keyboard)
            if not on_app:
                start();wait(value,f'{name}-refocus-{attempt}');command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));continue
            if value=='login-password' and any(item.get('id')=='login-submit' and item.get('enabled')!='false' for item in keyboard):
                if any(item.get('id')=='KeyboardCanvas' and item.get('visible')=='true' for item in keyboard):command('shell','uitest','uiInput','keyEvent','2')
                break
            if any(item.get('id')==value and (item.get('text')==text or value in ['new-room-name','new-room-topic']) for item in keyboard):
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
        if any(r.get('id') in ['homeserver-next','login-title','rooms-title','client-error','room-details-title'] for r in tree):return
    raise AssertionError('Client startup did not settle')
def text_of(tree,value):
    row=next((r for r in tree if r.get('id')==value and r.get('visible')=='true'),None)
    assert row,value;return row.get('text') or ''
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes());shutil.copyfile(project/'integration-source-binding.json',out/'integration-source-binding.json')
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));observer_token=''
def api(path,body=None,method=None):
    headers={'Content-Type':'application/json'}
    if observer_token:headers['Authorization']='Bearer '+observer_token
    data=None if body is None else json.dumps(body).encode()
    request=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,data=data,headers=headers,method=method)
    with opener.open(request,timeout=40) as response:return json.load(response) if response.length!=0 else {}
def observe_room(name):
    deadline=time.monotonic()+60
    while time.monotonic()<deadline:
        for room in api('/joined_rooms')['joined_rooms']:
            try:value=api('/rooms/'+urllib.parse.quote(room,safe='')+'/state/m.room.name/')
            except urllib.error.HTTPError as error:
                if error.code==404:continue
                raise
            if value.get('name')==name:return room
        time.sleep(1)
    raise AssertionError('Native room creation not found on real server')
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
        observer_token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':'alice'},'password':password,'initial_device_display_name':'Private call observer'})['access_token'];redactions.append(observer_token)
        tap('security-open','open-security');wait('security-title','security-screen')
        deadline=time.monotonic()+60
        while time.monotonic()<deadline:
            tree=dump('security-device')
            device=next((r.get('text','') for r in tree if r.get('id')=='session-device-id' and r.get('visible')=='true'),'')
            if device and device!='Device id unavailable':
                report['sessionDeviceId']=device;report['nativeDeviceId']=True;break
            tap('security-refresh','refresh-security');time.sleep(1)
        else:
            raise AssertionError('Device id unavailable on Security screen')
        tap('security-back','back-from-security');wait('rooms-title','rooms-after-security')
        tap('new-room','new-room');name='Native call '+str(int(time.time()));topic='Matrix call notify stub'
        tap('new-room-name','room-name',name);tap('new-room-topic','room-topic',topic);tap('create-room-submit','create-room');room=observe_room(name);report['roomId']=room
        deadline=time.monotonic()+120
        while time.monotonic()<deadline:
            tree=dump('created-room')
            if any(r.get('id')=='room-details-id' for r in tree):break
            if any(r.get('id')=='room-'+room for r in tree):tap('room-'+room,'open-created-room');break
            error=next((r.get('text') for r in tree if r.get('id')=='client-error'),None)
            if error:raise AssertionError(error)
            time.sleep(1)
        assert wait('room-details-id','created-id')[0]['text']==room
        deadline=time.monotonic()+45
        while time.monotonic()<deadline:
            tree=dump('call-status-ready')
            err=next((r.get('text','') for r in tree if r.get('id')=='client-error' and r.get('visible')=='true'),None)
            if err:raise AssertionError(err)
            if any(r.get('id')=='call-status' and r.get('visible')=='true' for r in tree):
                report['callStatusBefore']=text_of(tree,'call-status');break
            tap('call-refresh','refresh-call-status');time.sleep(1)
        else:
            raise AssertionError('Call status UI missing')
        assert report['callStatusBefore']=='No active MatrixRTC call',report['callStatusBefore']
        assert text_of(dump('call-notify-before'),'call-notify-status')=='Call notify not sent'
        tap('call-notify-send','send-call-notify')
        deadline=time.monotonic()+60
        while time.monotonic()<deadline:
            tree=dump('call-notify-sent')
            err=next((r.get('text','') for r in tree if r.get('id')=='client-error' and r.get('visible')=='true'),None)
            if err:raise AssertionError('Send call notify failed: '+err)
            if text_of(tree,'call-notify-status')=='Call notify sent':
                report['callStatusAfter']=text_of(tree,'call-status');break
            time.sleep(.7)
        else:
            raise AssertionError('UI did not show Call notify sent')
        report['nativeCallNotifyUi']=True;capture('call-notify-sent')
        # MatrixRTC membership is separate from m.call.notify; active may stay false.
        report['matrixRtcActiveAfterNotify']=report['callStatusAfter']=='MatrixRTC call active'
        deadline=time.monotonic()+60;chunk=[];notify_events=[];encrypted=[]
        while time.monotonic()<deadline:
            chunk=api('/rooms/'+urllib.parse.quote(room,safe='')+'/messages?dir=b&limit=30').get('chunk') or []
            notify_events=[e for e in chunk if e.get('type')=='m.call.notify']
            encrypted=[e for e in chunk if e.get('type')=='m.room.encrypted']
            if notify_events or encrypted:break
            time.sleep(1)
        # Encrypted rooms wrap m.call.notify as m.room.encrypted (no plaintext call leak).
        if notify_events:
            event=notify_events[0];content=event.get('content') or {}
            report['serverCallNotify']={'eventId':event.get('event_id'),'type':event.get('type'),'application':content.get('application'),'notifyType':content.get('notify_type'),'callId':content.get('call_id')}
            assert content.get('application')=='m.call',content
            assert content.get('notify_type') in ['ring','notify'],content
            report['serverPlaintextCallNotify']=True
        else:
            assert encrypted,'Homeserver missing call notify ciphertext after native send'
            dumped=json.dumps(chunk)
            assert 'm.call' not in dumped and 'notify_type' not in dumped,'Call notify plaintext leaked to room events'
            report['serverCallNotify']={'eventId':encrypted[0].get('event_id'),'type':'m.room.encrypted','count':len(encrypted)}
            report['serverCiphertextOnly']=True
        report['nativeCallNotifyServer']=True
        tap('room-conversation','open-conversation');wait('timeline-title','timeline-open')
        deadline=time.monotonic()+90;call_row=None
        while time.monotonic()<deadline:
            tree=dump('timeline-call')
            call_row=next((r for r in tree if r.get('id','').startswith('message-body-') and 'Call' in (r.get('text') or '') and r.get('visible')=='true'),None)
            if call_row:break
            time.sleep(1)
        assert call_row,'Decrypted call notify missing from native timeline'
        report['timelineCallBody']=call_row.get('text');report['nativeCallTimeline']=True;capture('call-timeline')
        report['passed']=True
        try:
            tap('timeline-details','close-conversation');wait('room-details-title','details-after-timeline')
            tap('room-leave','leave-room');tap('Leave','confirm-leave');wait('rooms-title','rooms-after-leave')
            tap('logout','final-logout');wait('homeserver-next','final-logged-out')
        except Exception as optional:
            report['optionalCleanupError']=safe(str(optional))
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
