"""Harmony enableRecovery handoff for Android same-account restore dual."""
import argparse,hashlib,json,pathlib,re,shlex,shutil,subprocess,sys,time
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--project',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='127.0.0.1:15555');p.add_argument('--handoff-out',type=pathlib.Path);p.add_argument('--ready-timeout',type=int,default=600);p.add_argument('--subject-hap',type=pathlib.Path);p.add_argument('--build-receipt',type=pathlib.Path);a=p.parse_args()
out=a.evidence.resolve()
if out.exists():
    if any(out.iterdir()) and not (out/'test-source.py').exists():
        raise SystemExit('Evidence directory already has content: '+str(out))
else:
    out.mkdir(parents=True)
project=a.project.resolve();bundle='io.element.x.harmony.integration';binary=str(hdc_bin())
password=(ROOT/'_sources/integration-services/private/matrix-alice-password.txt').read_text().strip();redactions=[password]
report={'passed':False,'agentResult':False,'platform':'harmony','kind':'real-vendor-service-native-ui-dual','feature':'verification-recovery-android-dual'}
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
        elif scroll and not target and value in ['logout','security-open','security-enable-recovery','security-recover','security-back']:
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
            on_app=any(item.get('id') in ['login-title','rooms-title','security-title','homeserver-next',value,'recovery-input'] for item in keyboard)
            if not on_app:
                start();wait(value,f'{name}-refocus-{attempt}');command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));continue
            if value=='login-password' and any(item.get('id')=='login-submit' and item.get('enabled')!='false' for item in keyboard):
                if any(item.get('id')=='KeyboardCanvas' and item.get('visible')=='true' for item in keyboard):command('shell','uitest','uiInput','keyEvent','2')
                break
            if any(item.get('id')==value and (item.get('text')==text or value=='recovery-input') for item in keyboard):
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
        if any(r.get('id') in ['homeserver-next','login-title','rooms-title','client-error','security-title'] for r in tree):return
        if any(r.get('id','').startswith('SCBDesktop') or r.get('id','').startswith('SwiperPage_Grid') for r in tree):
            command('shell','aa','start','-b',bundle,'-a','EntryAbility')
    raise AssertionError('Client startup did not settle')
def text_of(tree,value):
    row=next((r for r in tree if r.get('id')==value and r.get('visible')=='true'),None)
    assert row,value;return row.get('text') or ''
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
binding=project/'integration-source-binding.json'
if binding.exists():shutil.copyfile(binding,out/'integration-source-binding.json')
import urllib.request,urllib.error,urllib.parse
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));observer_token=''
def api(path,body=None,method=None):
    headers={'Content-Type':'application/json'}
    if observer_token:headers['Authorization']='Bearer '+observer_token
    data=None if body is None else json.dumps(body).encode()
    request=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,data=data,headers=headers,method=method)
    with opener.open(request,timeout=40) as response:
        raw=response.read();return json.loads(raw) if raw else {}
def wipe_orphan_key_backup():
    try:version=api('/room_keys/version')['version']
    except urllib.error.HTTPError as error:
        if error.code==404:return False
        raise
    try:api('/room_keys/version/'+urllib.parse.quote(str(version),safe=''),method='DELETE')
    except urllib.error.HTTPError as error:
        if error.code not in (404,403):raise
        return False
    return True
with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock,LOCK_EX)
    hap_src=(a.subject_hap.resolve() if a.subject_hap else project/'entry/build/default/outputs/default/entry-default-unsigned.hap')
    receipt_src=(a.build_receipt.resolve() if a.build_receipt else project/'.benchmark-build-receipt.json')
    if not a.subject_hap:
        known=ROOT/'audits/native_dependency_migration_20261210/elementx-recovery-native-v2/subject.hap'
        known_receipt=ROOT/'audits/native_dependency_migration_20261210/elementx-recovery-native-v2/build-receipt.json'
        if known.exists():
            hap_src,receipt_src=known,known_receipt;report['subjectHapSource']='elementx-recovery-native-v2'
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
        observer_token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':'alice'},'password':password,'initial_device_display_name':'Private recovery dual observer'})['access_token'];redactions.append(observer_token)
        report['wipedOrphanKeyBackup']=wipe_orphan_key_backup()
        tap('security-open','open-security');wait('security-title','security-screen')
        deadline=time.monotonic()+180
        while time.monotonic()<deadline:
            tree=dump('security-status');err=next((r.get('text','') for r in tree if r.get('id')=='client-error' and r.get('visible')=='true'),None)
            # Transient homeserver timeouts after crypto reset are retryable.
            if err and 'timed out' not in err.lower() and 'timeout' not in err.lower():
                raise AssertionError(err)
            recovery=text_of(tree,'recovery-state');verification=text_of(tree,'verification-state')
            fingerprint=text_of(tree,'device-fingerprint')
            if recovery.startswith('Recovery: ') and verification.startswith('Verification: ') and '…' not in recovery+verification and fingerprint and fingerprint!='Device fingerprint unavailable':
                report['recoveryState']=recovery.split(': ',1)[1];report['verificationState']=verification.split(': ',1)[1]
                report['backupState']=text_of(tree,'backup-state').split(': ',1)[-1]
                report['deviceFingerprint']=fingerprint;break
            if any(r.get('id')=='security-refresh' and r.get('enabled')!='false' for r in tree):
                tap('security-refresh','refresh-security')
            time.sleep(1)
        else:
            raise AssertionError('Encryption status did not settle')
        assert report['deviceFingerprint'] and report['deviceFingerprint']!='Device fingerprint unavailable','Missing device fingerprint'
        report['nativeEncryptionStatus']=True;capture('security-status')
        recovery_key=''
        if report['recoveryState']!='ENABLED':
            tap('security-enable-recovery','enable-recovery')
            deadline=time.monotonic()+180;key_row=None
            while time.monotonic()<deadline:
                tree=dump('recovery-key')
                err=next((r.get('text','') for r in tree if r.get('id')=='client-error' and r.get('visible')=='true'),None)
                if err:raise AssertionError('Enable recovery failed: '+err)
                key_row=next((r for r in tree if r.get('id')=='recovery-key' and r.get('visible')=='true'),None)
                if key_row:break
                time.sleep(.7)
            assert key_row,'Timed out: recovery-key'
            recovery_key=key_row.get('text') or ''
            assert recovery_key and len(recovery_key.replace(' ',''))>=20,'Recovery key missing'
            redactions.append(recovery_key);report['recoveryKeyPresent']=True
            deadline=time.monotonic()+90
            while time.monotonic()<deadline:
                tree=dump('recovery-enabled');state=text_of(tree,'recovery-state').split(': ',1)[-1]
                if state in ['ENABLED','INCOMPLETE']:
                    report['recoveryState']=state;break
                tap('security-refresh','refresh-after-enable');time.sleep(1)
            else:
                raise AssertionError('Recovery state did not become ENABLED/INCOMPLETE')
            report['nativeEnableRecovery']=True;capture('recovery-enabled')
        else:
            raise AssertionError('Recovery already ENABLED without a handoff key; refuse thin dual')
        # Prove the freshly minted key recovers on Harmony before Android dual consume.
        tap('security-back','back-after-enable');wait('rooms-title','rooms-after-enable')
        tap('logout','logout-before-verify');wait('homeserver-next','logged-out-before-verify');report['nativeLogout']=True
        tap('homeserver-next','reconnect');wait('login-title','relogin-discovery');tap('login-username','relogin-username','alice');tap('login-password','relogin-password',password);tap('login-submit','relogin-submit');wait('rooms-title','reauthenticated')
        tap('security-open','reopen-security');wait('security-title','security-before-verify')
        tree=dump('security-before-verify');report['recoveryStateBeforeVerify']=text_of(tree,'recovery-state').split(': ',1)[-1]
        tap('recovery-input','recovery-input-verify',recovery_key);tap('security-recover','recover-verify')
        deadline=time.monotonic()+120
        while time.monotonic()<deadline:
            tree=dump('recovered-verify')
            err=next((r.get('text','') for r in tree if r.get('id')=='client-error' and r.get('visible')=='true'),None)
            if err:raise AssertionError('Harmony recover-before-handoff failed: '+err)
            state=text_of(tree,'recovery-state').split(': ',1)[-1]
            if state in ['ENABLED','INCOMPLETE']:
                report['recoveryStateAfterVerify']=state;break
            tap('security-refresh','refresh-after-verify');time.sleep(1)
        else:
            raise AssertionError('Harmony recover-before-handoff did not settle')
        report['nativeRecoverBeforeHandoff']=True;capture('recovered-verify')
        handoff={'feature':'recovery-cross-signing','userId':'@alice:127.0.0.1:18769','recoveryKey':recovery_key,'recoveryState':report.get('recoveryStateAfterVerify',report['recoveryState']),'agentResult':False}
        (out/'handoff.json').write_text(json.dumps(handoff),encoding='utf8')
        if a.handoff_out:
            assert a.handoff_out.resolve()!= (out/'handoff.json').resolve(),'--handoff-out must differ from evidence handoff.json'
            assert not a.handoff_out.exists();shutil.copyfile(out/'handoff.json',a.handoff_out)
        (out/'handoff.meta.json').write_text(json.dumps({'feature':handoff['feature'],'userId':handoff['userId'],'recoveryKeyPresent':True,'recoveryState':report['recoveryState'],'agentResult':False}),encoding='utf8')
        deadline=time.monotonic()+a.ready_timeout
        while time.monotonic()<deadline:
            if (out/'android-ready.json').exists():
                ready=json.loads((out/'android-ready.json').read_text(encoding='utf8'));assert ready.get('passed'),ready;report['androidReady']=ready;break
            time.sleep(2)
        else:
            raise AssertionError('Android dual recovery ready signal missing')
        # Keep key out of durable evidence handoff once Android has consumed it.
        (out/'handoff.json').write_text(json.dumps({'feature':handoff['feature'],'userId':handoff['userId'],'recoveryKey':'[redacted]','recoveryState':report['recoveryState'],'agentResult':False}),encoding='utf8')
        report['passed']=True
        tap('security-back','back-rooms');wait('rooms-title','rooms-final')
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
