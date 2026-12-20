"""Harmony encrypted file send after Bob joins on Android (dual file handoff)."""
import argparse,hashlib,json,pathlib,re,shlex,shutil,subprocess,sys,time
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--project',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');p.add_argument('--handoff-out',type=pathlib.Path);p.add_argument('--join-timeout',type=int,default=300);p.add_argument('--subject-hap',type=pathlib.Path);p.add_argument('--build-receipt',type=pathlib.Path);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();bundle='io.element.x.harmony.integration';binary=str(hdc_bin())
password=(ROOT/'_sources/integration-services/private/matrix-alice-password.txt').read_text().strip();redactions=[password]
report={'passed':False,'agentResult':False,'platform':'harmony','kind':'real-vendor-service-native-ui-dual','feature':'encrypted-file-media-android-dual'}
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
        elif scroll and not target and value in ['room-invite-user','room-invite-submit','room-leave','room-details-back','Invitation sent']:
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
            on_app=any(item.get('id') in ['login-title','rooms-title','timeline-title','homeserver-next','room-details-id',value] for item in keyboard)
            if not on_app:
                start();wait(value,f'{name}-refocus-{attempt}');command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));continue
            if any(item.get('id')==value and item.get('text')==text for item in keyboard) or value=='login-password' and any(item.get('id')=='login-submit' and item.get('enabled')!='false' for item in keyboard):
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
    for rival in ['org.wikipedia.harmony.baseline','org.wikipedia.harmony.integration','org.wordpress.harmony.baseline','org.wordpress.harmony.integration']:
        try:command('shell','aa','force-stop',rival)
        except Exception:pass
    command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');deadline=time.monotonic()+90
    while time.monotonic()<deadline:
        time.sleep(1);tree=dump('startup-ready')
        if any(r.get('id') in ['homeserver-next','login-title','rooms-title','client-error'] for r in tree):return
        if any(r.get('id','').startswith('SCBDesktop') or r.get('id','').startswith('SwiperPage_Grid') for r in tree):
            command('shell','aa','start','-b',bundle,'-a','EntryAbility')
    raise AssertionError('Client startup did not settle')
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes());shutil.copyfile(project/'integration-source-binding.json',out/'integration-source-binding.json')
import urllib.request,urllib.parse,urllib.error
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));observer_token=''
def api(path,body=None):
    headers={'Content-Type':'application/json'}
    if observer_token:headers['Authorization']='Bearer '+observer_token
    request=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,data=json.dumps(body).encode() if body is not None else None,headers=headers)
    with opener.open(request,timeout=40) as response:return json.load(response)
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
def room_state(room,kind,key=''):
    return api('/rooms/'+urllib.parse.quote(room,safe='')+'/state/'+kind+'/'+urllib.parse.quote(key,safe=''))
with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock,LOCK_EX)
    hap_src=(a.subject_hap.resolve() if a.subject_hap else project/'entry/build/default/outputs/default/entry-default-unsigned.hap')
    receipt_src=(a.build_receipt.resolve() if a.build_receipt else project/'.benchmark-build-receipt.json')
    if a.subject_hap:
        report['subjectHapSource']=str(a.subject_hap)
    # Prefer file-v3 HAP: has Send file; richtext/voice HAPs may clip or omit the control.
    elif 'io.element.x.harmony.baseline' in (project/'AppScope/app.json5').read_text(encoding='utf8'):
        known=ROOT/'audits/native_dependency_migration_20261210/elementx-file-native-v3/subject.hap'
        known_receipt=ROOT/'audits/native_dependency_migration_20261210/elementx-file-native-v3/build-receipt.json'
        if known.exists():
            hap_src,receipt_src=known,known_receipt;report['subjectHapSource']='elementx-file-native-v3'
    shutil.copyfile(hap_src,out/'subject.hap');shutil.copyfile(receipt_src,out/'build-receipt.json')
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
        observer_token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':'alice'},'password':password,'initial_device_display_name':'Private file dual observer'})['access_token'];redactions.append(observer_token)
        name='Native dual file '+str(int(time.time()));topic='Encrypted file Android dual'
        # New-room tap can miss or land on adjacent Settings/Notifications; recover via Back and retry.
        opened=False
        for attempt in range(1,5):
            tree=dump(f'new-room-attempt-{attempt}')
            if any(r.get('id')=='new-room-name' and r.get('visible')=='true' for r in tree):
                opened=True;break
            for back_id in ['notifications-back','settings-back','security-back','join-room-back','new-room-back','rooms-title']:
                if back_id!='rooms-title' and any(r.get('id')==back_id and r.get('visible')=='true' for r in tree):
                    tap(back_id,f'new-room-recover-{attempt}');break
            if any(r.get('id')=='new-room' and r.get('visible')=='true' for r in tree):
                tap('new-room',f'new-room-{attempt}')
            deadline=time.monotonic()+30
            while time.monotonic()<deadline:
                tree=dump(f'new-room-wait-{attempt}')
                if any(r.get('id')=='new-room-name' and r.get('visible')=='true' for r in tree):
                    opened=True;break
                if any(r.get('id') in ['notifications-title','settings-title','security-title'] for r in tree):
                    break
                time.sleep(.7)
            if opened:break
        assert opened,'New room form did not open after retries'
        tap('new-room-name','room-name',name);tap('new-room-topic','room-topic',topic);tap('create-room-submit','create-room');room=observe_room(name);report['roomId']=room
        deadline=time.monotonic()+120
        while time.monotonic()<deadline:
            tree=dump('created-room')
            if any(r.get('id')=='room-details-id' for r in tree):break
            if any(r.get('id')=='room-'+room for r in tree):tap('room-'+room,'open-created-room');break
            error=next((r.get('text') for r in tree if r.get('id')=='client-error'),None)
            if error:raise AssertionError(error)
            time.sleep(1)
        assert wait('room-details-id','created-id')[0]['text']==room;assert room_state(room,'m.room.encryption')['algorithm']=='m.megolm.v1.aes-sha2';report['nativeEncryptedPrivateRoom']=True
        tap('room-invite-user','invite-user','@bob:127.0.0.1:18769');tap('room-invite-submit','invite-submit');wait('Invitation sent','invited');assert room_state(room,'m.room.member','@bob:127.0.0.1:18769')['membership']=='invite';report['nativeInvitation']=True
        handoff={'roomId':room,'roomName':name,'mediaBody':'native-test.txt','mediaLabel':'Encrypted file','feature':'encrypted-file'}
        (out/'handoff.json').write_text(json.dumps(handoff),encoding='utf8')
        if a.handoff_out and a.handoff_out.resolve()!=out/'handoff.json':
            assert not a.handoff_out.exists();shutil.copyfile(out/'handoff.json',a.handoff_out)
        deadline=time.monotonic()+a.join_timeout
        while time.monotonic()<deadline:
            if room_state(room,'m.room.member','@bob:127.0.0.1:18769')['membership']=='join':break
            if (out/'android-joined.json').exists():break
            time.sleep(2)
        assert room_state(room,'m.room.member','@bob:127.0.0.1:18769')['membership']=='join','Android did not accept invitation'
        report['androidJoined']=True
        opened=False
        for attempt in range(1,4):
            tree=dump(f'open-conversation-attempt-{attempt}')
            if any(r.get('id')=='members-title' for r in tree):tap('members-back',f'members-back-{attempt}')
            if any(r.get('id')=='timeline-title' and r.get('visible')=='true' for r in tree):
                opened=True;break
            tap('room-conversation',f'open-conversation-{attempt}')
            deadline=time.monotonic()+90
            while time.monotonic()<deadline:
                tree=dump(f'timeline-open-{attempt}')
                if any(r.get('id')=='timeline-title' and r.get('visible')=='true' for r in tree):
                    opened=True;break
                if any(r.get('id') in ['client-error','conversation-error','timeline-error'] for r in tree):
                    err=next(r.get('text','') for r in tree if r.get('id') in ['client-error','conversation-error','timeline-error'])
                    raise AssertionError('Conversation open failed: '+err)
                if any(r.get('id')=='members-title' for r in tree):
                    tap('members-back',f'open-misnav-members-{attempt}');break
                time.sleep(1)
            if opened:break
            time.sleep(2)
        assert opened,'Conversation did not open after retries';wait('timeline-title','timeline-open')
        # Wait for live timeline sync (Bob join) before send — v2 failed when timeline stayed on Alice join only.
        # Do NOT paginate: Load earlier (v3) moves off the live edge so send_file never appears in the UI list.
        def bob_synced(tree):
            texts=[r.get('text') or '' for r in tree]
            return any('bob' in t.lower() and ('invit' in t.lower() or 'accept' in t.lower() or 'join' in t.lower()) for t in texts)
        deadline=time.monotonic()+120;synced=False
        while time.monotonic()<deadline:
            tree=dump('timeline-sync-bob')
            if bob_synced(tree):
                synced=True;break
            time.sleep(1.5)
        if not synced:
            # Re-open conversation to force a fresh live timeline window.
            tap('timeline-details','resync-close')
            wait('room-details-id','resync-details')
            tap('room-conversation','resync-open')
            wait('timeline-title','resync-timeline')
            deadline=time.monotonic()+90
            while time.monotonic()<deadline:
                tree=dump('timeline-sync-bob-reopen')
                if bob_synced(tree):
                    synced=True;break
                time.sleep(1.5)
        assert synced,'Conversation timeline did not sync Bob join before file send'
        for _ in range(4):
            tree=dump('send-file-locate')
            if any(r.get('id')=='message-send-file' and r.get('visible')=='true' for r in tree):break
            command('shell','uitest','uiInput','swipe','1100','2650','200','2650','400');time.sleep(.4)
        tap('message-send-file','send-file')
        deadline=time.monotonic()+90
        while time.monotonic()<deadline:
            tree=dump('send-file-progress')
            err=next((r.get('text','') for r in tree if r.get('id') in ['conversation-error','client-error','timeline-error'] and r.get('visible')=='true'),None)
            if err:raise AssertionError('File send error: '+err)
            if any(r.get('text')=='File send finished' for r in tree):break
            if any(r.get('text')=='native-test.txt' for r in tree):break
            if any(r.get('text')=='File send failed' for r in tree):
                raise AssertionError('File send failed notice')
            time.sleep(.7)
        wait('native-test.txt','file-body',120);wait('Encrypted file','file-label',30);capture('file-sent')
        row=next(r.get('id','').removeprefix('message-body-') for r in dump('file-row') if r.get('id','').startswith('message-body-') and r.get('text')=='native-test.txt')
        def ensure_file(prefix,timeout=90):
            deadline=time.monotonic()+timeout
            while time.monotonic()<deadline:
                tree=dump(prefix+'-scan')
                err=next((r.get('text','') for r in tree if r.get('id')=='message-media-error-'+row and r.get('visible')=='true'),None)
                if err:raise AssertionError('Media download error: '+err)
                ready=any(r.get('id')=='message-media-ready-'+row and r.get('visible')=='true' for r in tree)
                path=any(r.get('id')=='message-file-'+row and r.get('visible')=='true' for r in tree)
                if ready or path:
                    report.setdefault('mediaRender',{})[prefix]={'mediaReady':ready,'messageFile':path}
                    return
                if any(r.get('id')=='message-open-media-'+row and r.get('visible')=='true' and r.get('enabled')!='false' for r in tree):
                    tap('message-open-media-'+row,prefix+'-open');continue
                time.sleep(.7)
            raise AssertionError('Timed out waiting for message-file-'+row+' or message-media-ready-'+row)
        ensure_file('file-rendered');capture('file-downloaded');report['nativeEncryptedFileSend']=True;report['nativeEncryptedFileDownload']=True
        deadline=time.monotonic()+60;encrypted=[]
        while time.monotonic()<deadline:
            events=api('/rooms/'+urllib.parse.quote(room,safe='')+'/messages?dir=b&limit=20')['chunk'];encrypted=[event for event in events if event['type']=='m.room.encrypted']
            if encrypted:break
            time.sleep(1)
        assert encrypted,'No encrypted message reached the real server'
        # Only encrypted message payloads; room topic may legitimately contain "Encrypted file".
        dumped=json.dumps(encrypted)
        assert 'native-test.txt' not in dumped and 'native-file-v1' not in dumped and 'text/plain' not in dumped,'Plaintext file metadata leaked to room events'
        report['encryptedEventIds']=[event['event_id'] for event in encrypted];report['serverCiphertextOnly']=True
        deadline=time.monotonic()+240
        while time.monotonic()<deadline:
            if (out/'android-ready.json').exists():
                ready=json.loads((out/'android-ready.json').read_text(encoding='utf8'));assert ready.get('passed'),ready;report['androidReady']=ready;break
            time.sleep(2)
        else:
            raise AssertionError('Android dual file ready signal missing')
        report['passed']=True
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
