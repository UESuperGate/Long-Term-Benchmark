"""Native settings: notification rules + active session device evidence on real Dendrite."""
import argparse,hashlib,json,pathlib,re,shlex,shutil,subprocess,sys,time,urllib.parse,urllib.request
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--project',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();bundle='io.element.x.harmony.integration';binary=str(hdc_bin())
password=(ROOT/'_sources/integration-services/private/matrix-alice-password.txt').read_text().strip();redactions=[password]
report={'passed':False,'agentResult':False,'platform':'harmony','kind':'real-vendor-service-native-ui','feature':'settings-notification-rules-session','fullSettings':False}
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
        elif scroll and value.startswith('settings-'):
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
            on_app=any(item.get('id') in ['login-title','rooms-title','settings-title','homeserver-next',value] for item in keyboard)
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
    for rival in ['org.wikipedia.harmony.baseline','org.wikipedia.harmony.integration','org.wordpress.harmony.baseline','org.wordpress.harmony.integration']:
        try:command('shell','aa','force-stop',rival)
        except Exception:pass
    command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');deadline=time.monotonic()+90
    while time.monotonic()<deadline:
        time.sleep(1);tree=dump('startup-ready')
        if any(r.get('id') in ['homeserver-next','login-title','rooms-title','client-error','settings-title'] for r in tree):return
        if any(r.get('id','').startswith('SCBDesktop') or r.get('id','').startswith('SwiperPage_Grid') for r in tree):
            command('shell','aa','start','-b',bundle,'-a','EntryAbility')
    raise AssertionError('Client startup did not settle')
def text_of(tree,value):
    row=next((r for r in tree if r.get('id')==value and r.get('visible')=='true'),None)
    assert row,value;return row.get('text') or ''
def room_mention_enabled(rules):
    overrides=(rules.get('global') or {}).get('override') or []
    for rule in overrides:
        if rule.get('rule_id') in ['.m.rule.room_mention','m.rule.room_mention','.m.rule.roommention']:
            return bool(rule.get('enabled',True))
    # Fallback: some servers omit the rule when default-enabled.
    return True
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes());shutil.copyfile(project/'integration-source-binding.json',out/'integration-source-binding.json')
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));observer_token=''
def api(path,body=None,method=None):
    headers={'Content-Type':'application/json'}
    if observer_token:headers['Authorization']='Bearer '+observer_token
    data=None if body is None else json.dumps(body).encode()
    request=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,data=data,headers=headers,method=method)
    with opener.open(request,timeout=40) as response:
        raw=response.read()
        return json.loads(raw.decode('utf8')) if raw else {}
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
        observer_token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':'alice'},'password':password,'initial_device_display_name':'Private settings-rules observer'})['access_token'];redactions.append(observer_token)
        whoami=api('/account/whoami');report['whoami']=whoami
        tap('settings-open','open-settings');wait('settings-title','settings-screen')
        deadline=time.monotonic()+90
        while time.monotonic()<deadline:
            tree=dump('settings-identity')
            err=next((r.get('text','') for r in tree if r.get('id')=='client-error' and r.get('visible')=='true'),None)
            if err:raise AssertionError(err)
            user=text_of(tree,'settings-user-id');device=text_of(tree,'settings-device-id');session=text_of(tree,'settings-session-device')
            mention=text_of(tree,'settings-notif-room-mention');default=text_of(tree,'settings-notif-default')
            if user.startswith('@') and device and device!='Device id unavailable' and session==device and 'Room mentions:' in mention and 'Encrypted default:' in default and '…' not in default:
                report['settingsUserId']=user;report['settingsDeviceId']=device;report['settingsSessionDevice']=session
                report['uiRoomMention']=mention;report['uiDefaultEncryptedMode']=default;break
            tap('settings-refresh','refresh-settings');time.sleep(1)
        else:
            raise AssertionError('Settings identity/rules did not settle')
        assert report['settingsUserId']==whoami.get('user_id'),(report['settingsUserId'],whoami)
        devices=api('/devices').get('devices') or []
        assert any(d.get('device_id')==report['settingsDeviceId'] for d in devices),(report['settingsDeviceId'],[d.get('device_id') for d in devices])
        report['nativeSessionDeviceEvidence']=True;report['serverDeviceIds']=[d.get('device_id') for d in devices];report['serverDeviceCount']=len(devices)
        before_rules=api('/pushrules/');report['pushRulesBefore']=before_rules
        invite_before=next((rule for rule in ((before_rules.get('global') or {}).get('override') or []) if rule.get('rule_id')=='.m.rule.invite_for_me'),None)
        assert invite_before is not None,'Dendrite missing .m.rule.invite_for_me'
        report['serverInviteBefore']=invite_before
        initial_ui=text_of(dump('invite-ui-before'),'settings-notif-invite')
        report['inviteUiBefore']=initial_ui
        tap('settings-notif-toggle-invite','toggle-invite')
        expected='Invites for me: off' if initial_ui.endswith('on') else 'Invites for me: on'
        deadline=time.monotonic()+60
        while time.monotonic()<deadline:
            tree=dump('invite-toggled')
            err=next((r.get('text','') for r in tree if r.get('id')=='client-error' and r.get('visible')=='true'),None)
            if err:raise AssertionError('Toggle invites failed: '+err)
            notice=next((r.get('text','') for r in tree if r.get('id')=='client-notice' and r.get('visible')=='true'),'')
            if notice=='Invite rule update failed':raise AssertionError(notice)
            if text_of(tree,'settings-notif-invite')==expected:break
            time.sleep(.7)
        else:
            raise AssertionError('UI invite rule toggle did not update')
        report['inviteUiAfter']=expected;report['nativeInviteRuleToggle']=True;capture('settings-invite-toggled')
        deadline=time.monotonic()+45;invite_after=None
        while time.monotonic()<deadline:
            after_rules=api('/pushrules/');report['pushRulesAfter']=after_rules
            invite_after=next((rule for rule in ((after_rules.get('global') or {}).get('override') or []) if rule.get('rule_id')=='.m.rule.invite_for_me'),None)
            if invite_after is not None and bool(invite_after.get('enabled'))==(expected.endswith('on')):break
            time.sleep(1)
        report['serverInviteAfter']=invite_after
        assert invite_after is not None and bool(invite_after.get('enabled'))==(expected.endswith('on')),invite_after
        report['serverInviteRuleMatch']=True
        # PASS: active session device evidence + invite notification rule mutation verified on server.
        assert report.get('nativeSessionDeviceEvidence') and report.get('nativeInviteRuleToggle') and report.get('serverInviteRuleMatch')
        report['passed']=True
        tap('settings-back','back-rooms');wait('rooms-title','rooms-after-settings')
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
