"""Native UI account integration against the real private MediaWiki service."""
import argparse,hashlib,json,pathlib,re,secrets,shlex,shutil,subprocess,sys,time
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--project',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');p.add_argument('--notifications',action='store_true');p.add_argument('--register',action='store_true');p.add_argument('--offline-notifications',action='store_true');p.add_argument('--notification-controls',action='store_true');p.add_argument('--watchlist',action='store_true');p.add_argument('--contributions',action='store_true');p.add_argument('--revision-fixture',type=pathlib.Path);p.add_argument('--revision-navigation',action='store_true');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();bundle='org.wikipedia.harmony.integration';binary=str(hdc_bin())
password=(ROOT/'_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip();redactions=[password]
report={'passed':False,'agentResult':False,'platform':'harmony','kind':'real-vendor-service-native-ui','steps':[]}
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
def wait(value,name,timeout=60):
    deadline=time.monotonic()+timeout;misses=0
    while time.monotonic()<deadline:
        tree=dump(name);found=[r for r in tree if (r.get('id')==value or r.get('text')==value) and r.get('visible')=='true']
        if found:return found
        target=next((r for r in tree if r.get('id')==value or r.get('text')==value),None);scroll=next((r for r in tree if r.get('type')=='Scroll' and r.get('visible')=='true'),None)
        if target and scroll:
            bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))));original=list(map(int,re.findall(r'-?\d+',target.get('origBounds',''))))
            if len(bounds)==4 and len(original)==4:
                x1,y1,x2,y2=bounds;up=original[1]>=y1;command('shell','uitest','uiInput','swipe',str(x1+12),str(y2-120 if up else y1+120),str(x1+12),str(y1+120 if up else y2-120),'600')
        elif scroll and not target and (value.startswith('activity-') or value.startswith('contribution-') or value=='contributions-load' or value=='0 changes' or value.startswith('diff-')):
            # ArkUI can omit off-screen children from dumpLayout entirely.
            bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))))
            if len(bounds)==4:
                x1,y1,x2,y2=bounds;top=value.startswith('contribution-') or (value.startswith('diff-') and misses%12>=6);misses+=1;command('shell','uitest','uiInput','swipe',str(x1+12),str(y1+120 if top else y2-120),str(x1+12),str(y2-120 if top else y1+120),'600')
        time.sleep(.7)
    raise AssertionError('Timed out: '+value)
def tap(value,name,text=None):
    found=wait(value,name+'-before');assert len(found)==1,(value,len(found));r=found[0];x1,y1,x2,y2=map(int,re.findall(r'-?\d+',r['bounds']));assert x2>x1 and y2>y1
    command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2))
    if text is not None:
        command('shell','uitest','uiInput','keyEvent','2072','2017');command('shell','uitest','uiInput','keyEvent','2055');command('shell','uitest','uiInput','text',text);time.sleep(.5)
        for item in dump(name+'-keyboard'):
            if item.get('type')=='Scroll':
                bounds=list(map(int,re.findall(r'-?\d+',item.get('bounds',''))));original=list(map(int,re.findall(r'-?\d+',item.get('origBounds',''))))
                if len(bounds)==4 and len(original)==4 and original[3]-bounds[3]>300:command('shell','uitest','uiInput','keyEvent','2');time.sleep(1.5);break
    report['steps'].append({'name':name,'id':value,'bounds':r['bounds'],'realUi':True,'input':text is not None});time.sleep(.5)
def capture(name):
    command('shell','uitest','screenCap','-p','/data/local/tmp/wiki-account.png');command('file','recv','/data/local/tmp/wiki-account.png',str(out/(name+'.png')))
def start():command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');wait('home-search','home')
def account():tap('nav-more','more');tap('account','account')
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes());shutil.copyfile(project/'integration-source-binding.json',out/'integration-source-binding.json')
with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock,LOCK_EX);shutil.copyfile(project/'entry/build/default/outputs/default/entry-default-unsigned.hap',out/'subject.hap');shutil.copyfile(project/'.benchmark-build-receipt.json',out/'build-receipt.json')
    digest=hashlib.sha256((out/'subject.hap').read_bytes()).hexdigest();assert any(x['sha256']==digest for x in json.loads((out/'build-receipt.json').read_text())['artifacts']);report['artifactSha256']=digest
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock,LOCK_EX)
    try:
        mappings=command('fport','ls')
        report['portMapping']=mappings if a.serial+'    tcp:18765 tcp:18765    [Reverse]' in mappings else command('rport','tcp:18765','tcp:18765')
        report['install']=command('install','-r',str(out/'subject.hap'));start();account()
        if any(r.get('text')=='Log out' for r in dump('initial-account')):tap('Log out','initial-logout')
        tap('login-username','username','MigrationAdmin');tap('login-password','wrong-password','wrong-private-password');tap('login-submit','reject-login');wait('error-message','rejected');capture('rejected')
        tap('login-password','password',password);tap('login-submit','submit');wait('Logged in as MigrationAdmin','authenticated');capture('authenticated')
        start();account();wait('Logged in as MigrationAdmin','restored');capture('restored');report['coldRestartSession']=True
        if a.revision_fixture:
            from private_revision_server import observe_revision
            fixture=json.loads(a.revision_fixture.read_text(encoding='utf8'));shutil.copyfile(a.revision_fixture,out/'revision-fixture.json')
            before=observe_revision(fixture['title'],fixture['author'],seed_discussion=a.revision_navigation)
            if not a.revision_navigation:assert before['revision']==fixture['revision'],'Use a fresh native revision fixture'
            tap('nav-more','revision-more');tap('contributions','revision-contributions');tap('contribution-user','revision-author',fixture['author']);tap('contribution-namespaces-all','revision-all');tap('contributions-load','revision-load');tap('activity-search','revision-search',fixture['title']);tap('activity-diff-'+str(fixture['revision']),'revision-open')
            if a.revision_navigation:
                wait('Changes in revision '+str(fixture['revision']),'revision-current')
                tap('diff-previous','previous');wait('Changes in revision '+str(fixture['parent']),'revision-parent');capture('previous-revision')
                tap('diff-next','next');wait('Changes in revision '+str(fixture['revision']),'revision-next');report['previousNextRevision']=True
                tap('diff-share','share');tree=dump('native-share');assert any(r.get('id')=='share_card' for r in tree),'Native share sheet missing';capture('native-share');command('shell','uitest','uiInput','keyEvent','2');report['nativeRevisionShare']=True
                tap('diff-copy','copy-link');assert wait('diff-action-notice','copied')[0]['text']=='Changes link copied';report['revisionLinkCopied']=True
                tap('diff-talk','author-discussion');assert wait('talk-title','author-talk')[0]['text']=='User talk:'+fixture['author'];wait('1 topics','author-talk-count');capture('author-talk');command('shell','uitest','uiInput','keyEvent','2');wait('Changes in revision '+str(fixture['revision']),'discussion-return');report['authorDiscussionReturn']=True
                tap('diff-contributor','author-contributions');assert wait('contribution-user','author-contributions-user')[0]['text']==fixture['author'];report['authorContributions']=True;account()
            else:
                wait('diff-page-title','revision-page');assert wait('diff-page-title','revision-title')[0]['text']==fixture['title'];wait('diff-thank','thank-available');wait('diff-undo','undo-available');wait('diff-rollback','rollback-available');capture('revision-actions')
                tap('diff-thank','thank');tap('Send thanks','confirm-thanks');wait('Thanks sent to '+fixture['author'],'thanks-result');after=observe_revision(fixture['title'],fixture['author']);assert after['thanksLogCount']==before['thanksLogCount']+1;report['revisionThanksServerConfirmed']=True;capture('thanks')
                tap('diff-undo-summary','undo-reason','Native undo regression');tap('diff-undo','undo');tap('Undo this edit','confirm-undo');wait('Edit undone','undo-result');after=observe_revision(fixture['title'],fixture['author']);assert after['text']==fixture['originalText'];assert 'Native undo regression' in after['summary'];report['revisionUndoServerConfirmed']=True;capture('undone')
                tap('diff-rollback','rollback');tap('Roll back edits','confirm-rollback');wait('Edits rolled back','rollback-result');after=observe_revision(fixture['title'],fixture['author']);assert after['text']==fixture['changedText'];report['revisionRollbackServerConfirmed']=True;capture('rolled-back')
                assert not any(r.get('id')=='diff-thank' for r in dump('own-revision-actions'))
                start();tap('nav-more','revision-cold-more');tap('contributions','revision-cold-contributions');tap('contribution-user','revision-cold-author',fixture['author']);tap('contributions-load','revision-cold-load');tap('activity-search','revision-cold-search',fixture['title']);tap('activity-diff-'+str(fixture['revision']),'revision-cold-open');wait('diff-page-title','revision-cold-page');assert not any(r.get('id')=='diff-rollback' for r in dump('old-revision-actions'));report['oldRevisionRollbackHidden']=True;capture('old-revision');account()
        if a.contributions:
            from contributor_snapshot import contributor_snapshot
            expected=contributor_snapshot();(out/'contributor-server.json').write_text(json.dumps(expected,indent=2),encoding='utf8')
            tap('nav-more','contributions-more');tap('contributions','contributions-open');tap('contribution-namespaces-all','contributions-all');tap('contributions-load','contributions-load')
            assert wait('contribution-edits','contribution-stats')[0]['text']==format(expected['edits'],',')+' edits'
            assert wait('contribution-project','contribution-project')[0]['text']==expected['project'];capture('contributions');report['contributionStatsServerConfirmed']=True
            for namespace in range(4):tap('contribution-namespace-'+str(namespace),'exclude-namespace-'+str(namespace))
            tap('contributions-load','contributions-none');wait('0 changes','contributions-empty');capture('contributions-empty')
            start();tap('nav-more','contributions-cold-more');tap('contributions','contributions-cold-open');assert wait('contribution-user','contributions-cold-user')[0]['text']=='MigrationAdmin';tap('contributions-load','contributions-cold-load');wait('0 changes','contributions-cold-empty');report['contributionFiltersColdRestart']=True
            tap('contribution-namespaces-all','contributions-restore-all');tap('contributions-load','contributions-restored');wait('contribution-edits','contributions-restored-stats');account()
        if a.watchlist:
            from private_watch_fixture import seed_watch_fixture
            fixture=seed_watch_fixture('Harmony');(out/'watchlist-fixture.json').write_text(json.dumps(fixture,indent=2),encoding='utf8')
            tap('nav-more','watch-more');tap('watchlist','watch-open');tap('activity-search','watch-search',fixture['title']);wait('Protected','watch-protection');capture('watchlist-protection')
            tree=dump('watchlist-log');assert not any(r.get('id','').startswith('activity-diff-') for r in tree);report['watchlistLogNoRevisionAction']=True
            start();tap('nav-more','watch-cold-more');tap('watchlist','watch-cold-open');tap('activity-search','watch-cold-search',fixture['title']);wait('Protected','watch-cold-protection');capture('watchlist-cold');report['watchlistColdRead']=True;account()
        if a.notifications:
            tap('nav-more','notification-more');tap('notifications','notification-open');deadline=time.monotonic()+60
            while time.monotonic()<deadline:
                tree=dump('notifications');items=[r for r in tree if r.get('id','').startswith('notification-title-')]
                if items:break
                time.sleep(1)
            assert items,'No real account notifications';identity=items[0]['id'].removeprefix('notification-title-');state='notification-state-'+identity
            before=wait(state,'notification-state')[0]['text'];tap('notification-mark-'+identity,'notification-toggle');time.sleep(2);after=wait(state,'notification-changed')[0]['text'];assert before!=after;capture('notifications')
            tap('notification-undo' if a.notification_controls else 'notification-mark-'+identity,'notification-restore');time.sleep(2);assert wait(state,'notification-restored')[0]['text']==before;report['notificationReadUnread']=True
            if a.notification_controls:
                report['notificationUndo']=True;tap('notification-filters','filters-open');tap('notification-wiki-en','exclude-en');tap('notification-filters','filters-close');wait('notification-empty','excluded');capture('excluded');start();tap('nav-more','filters-restart-more');tap('notifications','filters-restart-notifications');wait('notification-empty','filter-persisted');report['notificationFilterRestart']=True
                tap('notification-filters','restore-filters-open');tap('notification-wiki-en','include-en');tap('notification-filters','restore-filters-close');wait(state,'filter-restored');capture('filter-restored')
            if a.offline_notifications:
                command('fport','rm','tcp:18765','tcp:18765')
                try:
                    assert 'tcp:18765 tcp:18765' not in command('fport','ls');start();tap('nav-more','offline-more');tap('notifications','offline-notifications');wait('notification-cached','offline-cached',timeout=90);assert wait(state,'offline-state')[0]['text']==before;capture('offline-notifications');report['offlineNotifications']={'realPortDisconnected':True,'coldRestartCache':True,'readStatePreserved':True}
                finally:command('rport','tcp:18765','tcp:18765')
                tap('notification-refresh','online-refresh');time.sleep(2);assert not any(r.get('id')=='notification-cached' for r in dump('online-refreshed'));report['notificationReconnect']=True
            account()
        tap('Log out','logout');wait('login-submit','logged-out');start();account();wait('login-submit','logout-restart');report['logoutPersisted']=True
        tap('register-open','registration');tap('register-username','new-name','MigrationNativeValidation');tap('register-password','new-password','local validation secret');tap('register-repeat','mismatch','different');tap('register-submit','validate');wait('Passwords do not match','validation');capture('registration-validation');tap('register-cancel','cancel');wait('login-submit','returned')
        if a.register:
            newname='HarmonyNative'+str(int(time.time()));newpassword=secrets.token_hex(20);redactions.append(newpassword)
            tap('register-open','register-real');tap('register-username','register-name',newname);tap('register-password','register-secret',newpassword);tap('register-repeat','register-confirm',newpassword);tap('register-submit','register-request');wait('register-captcha','register-challenge');tree=dump('register-math')
            questions=[re.fullmatch(r'(\d+)\s*([+−-])\s*(\d+)\s*=',r.get('text','')) for r in tree];question=next(q for q in questions if q)
            answer=str(int(question[1])+(1 if question[2]=='+' else -1)*int(question[3]));tap('register-captcha','answer-local-challenge',answer);tap('register-submit','create-private-account');wait('Logged in as '+newname,'registered',timeout=90);capture('registered');report['nativeRegistration']={'username':newname,'realSimpleCaptcha':True};tap('Log out','new-account-logout')
        report['passed']=True
    except Exception as error:report['error']=safe(str(error));raise
    finally:
        command('shell','aa','force-stop',bundle);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
