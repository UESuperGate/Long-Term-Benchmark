"""Native private-service regression using the complete pinned Android client."""
import argparse,hashlib,http.cookiejar,json,os,pathlib,re,shlex,subprocess,sys,time,urllib.parse,urllib.request,xml.etree.ElementTree as ET
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import android_sdk
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--build-report',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--probe',action='store_true');p.add_argument('--valid-only',action='store_true');p.add_argument('--notifications',action='store_true');p.add_argument('--watchlist',action='store_true');p.add_argument('--contributions',action='store_true');p.add_argument('--revision-fixture',type=pathlib.Path);p.add_argument('--revision-navigation',action='store_true');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);package='org.wikipedia.integration';adb=str(android_sdk()/'platform-tools/adb.exe');password=(ROOT/'_sources/integration-services/private/mediawiki-admin-password.txt').read_text().strip()
report={'passed':False,'agentResult':False,'platform':'android','kind':'real-vendor-service-native-ui','steps':[],'probeOnly':a.probe}
observer=None
def server_notifications():
    global observer
    def api(parameters,post=False):
        query=urllib.parse.urlencode({'format':'json','formatversion':'2',**parameters});url='http://127.0.0.1:18765/w/api.php'
        request=urllib.request.Request(url if post else url+'?'+query,data=query.encode() if post else None)
        with observer.open(request,timeout=30) as response:return json.load(response)
    if observer is None:
        observer=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
        token=api({'action':'query','meta':'tokens','type':'login'})['query']['tokens']['logintoken']
        result=api({'action':'clientlogin','username':'MigrationAdmin','password':password,'logintoken':token,'loginreturnurl':'http://127.0.0.1:18765/w/'},True);assert result['clientlogin']['status']=='PASS','Private observer could not authenticate'
    return {str(row['id']):bool(row.get('read')) for row in api({'action':'query','meta':'notifications','notformat':'model','notfilter':'read|!read','notwikis':'*','notlimit':'max'})['query']['notifications']['list']}

def wait_server_notification(identity,read):
    deadline=time.monotonic()+25
    while time.monotonic()<deadline:
        if server_notifications().get(identity)==read:return
        time.sleep(1)
    raise AssertionError('Native notification change was not persisted by the real server')
def safe(text):return text.replace(password,'[redacted]')
def command(*values,timeout=60):
    args=[adb,'-s',a.serial,*values] if values[0]!='shell' else [adb,'-s',a.serial,'shell',shlex.join(values[1:])]
    r=subprocess.run(args,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
    if r.returncode:raise RuntimeError(safe(r.stdout+r.stderr))
    return r.stdout
def dump(name):
    remote='/data/local/tmp/wiki-account-'+str(os.getpid())+'.xml'
    for attempt in range(3):
        try:
            command('shell','rm','-f',remote);command('shell','uiautomator','dump',remote);raw=command('shell','cat',remote);tree=ET.fromstring(raw);(out/(name+'.xml')).write_text(safe(raw),encoding='utf8');return tree
        except Exception:
            if attempt==2:raise
            time.sleep(1)
def found(tree,value):return [n for n in tree.iter('node') if value in [n.get('resource-id'),n.get('text'),n.get('content-desc')] and n.get('enabled')=='true']
def wait(value,name,timeout=60):
    deadline=time.monotonic()+timeout
    while time.monotonic()<deadline:
        tree=dump(name);items=found(tree,value)
        if items:return items
        time.sleep(1)
    raise AssertionError('Timed out: '+value)
def tap(value,name,text=None):
    nodes=wait(value,name+'-before');assert len(nodes)==1,(value,len(nodes));node=nodes[0]
    if text is not None:
        inputs=[n for n in node.iter('node') if n.get('class')=='android.widget.EditText'];assert len(inputs)==1,(value,len(inputs));node=inputs[0]
    x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds')));assert x2>x1 and y2>y1;command('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2));time.sleep(.4)
    if text is not None:
        command('shell','input','keycombination','113','29');command('shell','input','keyevent','67');command('shell','input','text',text.replace(' ','%s'))
        ime=command('shell','dumpsys','input_method')
        if 'mInputShown=true' in ime or 'mIsInputViewShown=true' in ime:command('shell','input','keyevent','4')
    report['steps'].append({'name':name,'selector':value,'bounds':node.get('bounds'),'realUi':True,'input':text is not None});time.sleep(.7)
def capture(name):command('shell','screencap','-p','/sdcard/wiki-account.png');command('pull','/sdcard/wiki-account.png',str(out/(name+'.png')))
def start():
    command('shell','am','force-stop',package);result=command('shell','am','start','-W','-n',package+'/org.wikipedia.main.MainActivity');assert 'Error:' not in result;time.sleep(3)
    tree=dump('startup-permissions')
    if found(tree,'com.android.permissioncontroller:id/permission_allow_button'):
        tap('com.android.permissioncontroller:id/permission_allow_button','allow-notifications')
        command('shell','am','start','-W','-n',package+'/org.wikipedia.main.MainActivity');time.sleep(2)

def logout():
    tap('Settings','settings')
    for attempt in range(18):
        tree=dump('settings-scroll-'+str(attempt))
        if found(tree,package+':id/logoutButton'):break
        scroll=next((n for n in tree.iter('node') if n.get('scrollable')=='true'),None);assert scroll is not None,'Settings cannot scroll to logout'
        x1,y1,x2,y2=map(int,re.findall(r'\d+',scroll.get('bounds')));command('shell','input','swipe',str((x1+x2)//2),str(y2-100),str((x1+x2)//2),str(y1+100),'400');time.sleep(.5)
    tap(package+':id/logoutButton','logout');tap('android:id/button1','confirm-logout');wait(package+':id/nav_tab_more','logout-home');time.sleep(4)
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes());receipt=json.loads(a.build_report.read_text());assert receipt['passed'];apk=pathlib.Path(receipt['artifact']['path']);assert hashlib.sha256(apk.read_bytes()).hexdigest()==receipt['artifact']['sha256'];report['artifact']=receipt['artifact'];(out/'build-receipt.json').write_text(json.dumps(receipt,indent=2))
with lock_path('ltb-android-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock,LOCK_EX)
    try:
        command('reverse','tcp:'+str(receipt.get('reversePort',18765)),'tcp:18765');report['install']=command('install','-r',str(apk),timeout=180);assert 'Success' in report['install'];start();tree=dump('launch')
        if found(tree,package+':id/fragment_onboarding_skip_button'):tap(package+':id/fragment_onboarding_skip_button','skip');time.sleep(2);tree=dump('home')
        if found(tree,package+':id/closeButton'):tap(package+':id/closeButton','close-introduction');tree=dump('home-ready')
        capture('home')
        if a.probe:report['observedControls']=[{k:n.get(k) for k in ['resource-id','text','content-desc']} for n in tree.iter('node') if n.get('text') or n.get('content-desc')]
        else:
            tap(package+':id/nav_tab_more','more');tree=dump('more');capture('more')
            if not found(tree,'Log in / join Wikipedia'):
                logout();start();tap(package+':id/nav_tab_more','anonymous-more')
            tap('Log in / join Wikipedia','login-entry');time.sleep(1);entry=dump('account-entry')
            if found(entry,package+':id/create_account_login_button'):tap(package+':id/create_account_login_button','existing-account')
            wait(package+':id/login_username_text','login')
            tap(package+':id/login_username_text','username','MigrationAdmin')
            if not a.valid_only:
                tap(package+':id/login_password_input','wrong-password','wrong-private-password');tap(package+':id/login_button','reject');wait(package+':id/login_button','rejected-ready',timeout=90);capture('rejected');dump('rejected')
            tap(package+':id/login_password_input','password',password);tap(package+':id/login_button','login-submit')
            deadline=time.monotonic()+90
            while time.monotonic()<deadline:
                tree=dump('authenticated')
                if found(tree,'com.android.permissioncontroller:id/permission_allow_button'):
                    tap('com.android.permissioncontroller:id/permission_allow_button','allow-notifications');continue
                if found(tree,package+':id/nav_tab_more'):break
                errors=found(tree,package+':id/view_wiki_error_text')
                if errors:capture('authenticated-error');raise AssertionError(errors[0].get('text')+'; '+str([n.get('text') for n in tree.iter('node') if n.get('resource-id')==package+':id/view_wiki_error_footer_text']))
                time.sleep(1)
            assert found(tree,package+':id/nav_tab_more'),'Login did not return to main screen';capture('authenticated');tap(package+':id/nav_tab_more','authenticated-more');dump('authenticated-account');capture('authenticated-account')
            assert found(dump('authenticated-identity'),'MigrationAdmin'),'Authenticated account name missing'
            start();tap(package+':id/nav_tab_more','restart-more');assert found(dump('restored-identity'),'MigrationAdmin');capture('restored');report['coldRestartSession']=True
            if a.revision_fixture:
                from private_revision_server import observe_revision
                fixture=json.loads(a.revision_fixture.read_text(encoding='utf8'));(out/'revision-fixture.json').write_text(json.dumps(fixture,indent=2),encoding='utf8')
                before=observe_revision(fixture['title'],fixture['author'],seed_discussion=a.revision_navigation)
                if not a.revision_navigation:assert before['revision']==fixture['revision'],'Use a fresh native revision fixture'
                tap('Watchlist','revision-watchlist');tap(fixture['title'],'revision-open');wait(package+':id/olderIdButton','revision-actions',timeout=90);capture('revision-actions')
                if a.revision_navigation:
                    latest=wait(package+':id/revisionToEditComment','latest-comment')[0].get('text')
                    tap(package+':id/olderIdButton','previous');previous=wait(package+':id/revisionToEditComment','previous-comment')[0].get('text');assert previous!=latest
                    tap(package+':id/newerIdButton','next');assert wait(package+':id/revisionToEditComment','next-comment')[0].get('text')==latest;report['previousNextRevision']=True
                    tap(package+':id/more_options','share-menu');tap('Share edit','share');tree=dump('native-share');assert any(n.get('package')=='android' and 'Chooser' in n.get('class','') for n in tree.iter('node')) or any(n.get('resource-id')=='android:id/content_preview_text' for n in tree.iter('node'));capture('native-share');command('shell','input','keyevent','4');report['nativeRevisionShare']=True
                    tap(package+':id/more_options','copy-menu');tap('Copy link to clipboard','copy-link');report['revisionLinkCopyAction']=True
                    for index in range(4):
                        user=wait(package+':id/usernameToButton','revision-author-'+str(index))[0].get('text')
                        if user==fixture['author']:break
                        tap(package+':id/olderIdButton','author-previous-'+str(index))
                    assert user==fixture['author']
                    tap(package+':id/usernameToButton','author-menu');tap('View talk page','author-talk');wait('Native navigation regression','talk-topic',timeout=90);capture('author-talk');command('shell','input','keyevent','4');wait(package+':id/olderIdButton','discussion-return');report['authorDiscussionReturn']=True
                    tap(package+':id/usernameToButton','contributor-menu');tap('View user contributions','author-contributions');wait(package+':id/editCountsView','author-contribution-stats',timeout=90);capture('author-contributions');command('shell','input','keyevent','4');report['authorContributions']=True
                else:
                    tap(package+':id/thankButton','thank');tap('Send thanks','confirm-thanks')
                    deadline=time.monotonic()+60
                    while time.monotonic()<deadline:
                        after=observe_revision(fixture['title'],fixture['author'])
                        if after['thanksLogCount']==before['thanksLogCount']+1:break
                        time.sleep(2)
                    assert after['thanksLogCount']==before['thanksLogCount']+1;report['revisionThanksServerConfirmed']=True;capture('thanked')
                    tap(package+':id/undoButton','undo-menu');tap('Undo','undo-action');tap(package+':id/text_input_container','undo-summary','Native Android undo regression');tap('android:id/button1','undo-confirm')
                    deadline=time.monotonic()+60
                    while time.monotonic()<deadline:
                        after=observe_revision(fixture['title'],fixture['author'])
                        if after['text']==fixture['originalText']:break
                        time.sleep(2)
                    assert after['text']==fixture['originalText'];assert 'Native Android undo regression' in after['summary'];report['revisionUndoServerConfirmed']=True;capture('undone')
                    tap(package+':id/undoButton','rollback-menu');tap('Rollback','rollback-action');tap('android:id/button1','rollback-confirm')
                    deadline=time.monotonic()+60
                    while time.monotonic()<deadline:
                        after=observe_revision(fixture['title'],fixture['author'])
                        if after['text']==fixture['changedText']:break
                        time.sleep(2)
                    assert after['text']==fixture['changedText'];report['revisionRollbackServerConfirmed']=True;capture('rolled-back')
                command('shell','input','keyevent','4');command('shell','input','keyevent','4');tap(package+':id/nav_tab_more','revision-return')
            if a.contributions:
                from contributor_snapshot import contributor_snapshot
                expected=contributor_snapshot();(out/'contributor-server.json').write_text(json.dumps(expected,indent=2),encoding='utf8')
                tap('Contributions','contributions-open');label=wait(package+':id/editCountsView','contributions-stats',timeout=90)[0].get('text')
                assert format(expected['edits'],',') in label and expected['project'] in label,label
                report['contributionStatsServerConfirmed']=True;report['contributionStatsLabel']=label;capture('contributions')
                command('shell','input','keyevent','4');tap(package+':id/nav_tab_more','contributions-return')
            if a.watchlist:
                from private_watch_fixture import seed_watch_fixture
                fixture=seed_watch_fixture('Android');(out/'watchlist-fixture.json').write_text(json.dumps(fixture,indent=2),encoding='utf8')
                tap('Watchlist','watchlist-open');wait(fixture['title'],'watchlist-title',timeout=90);tree=dump('watchlist-protection');capture('watchlist-protection')
                parents={child:parent for parent in tree.iter() for child in parent};node=found(tree,fixture['title'])[0]
                while node.get('resource-id')!=package+':id/containerView':node=parents[node]
                assert node.get('clickable')=='false';assert any(n.get('text')=='Protected' for n in node.iter('node'));report['watchlistLogNoRevisionAction']=True
                command('shell','input','keyevent','4');tap(package+':id/nav_tab_more','watchlist-return')
            if a.notifications:
                before_server=server_notifications();assert len(before_server)==1,'Select the exact native notification for multi-item fixtures';notification_id=next(iter(before_server))
                command('shell','input','keyevent','4');tap(package+':id/menu_notifications','open-notifications');wait(package+':id/notificationTitle','notifications',timeout=90);capture('notifications')
                tap(package+':id/notificationOverflowMenu','notification-menu');tree=dump('notification-actions');capture('notification-actions');report['notificationActions']=[n.get('text') for n in tree.iter('node') if n.get('text')]
                toggle='Mark as unread' if found(tree,'Mark as unread') else 'Mark as read';opposite='Mark as read' if toggle=='Mark as unread' else 'Mark as unread'
                tap(toggle,'notification-toggle');time.sleep(2);tap(package+':id/notificationOverflowMenu','notification-changed-menu');wait(opposite,'notification-changed');capture('notification-changed');wait_server_notification(notification_id,toggle=='Mark as read');tap(opposite,'notification-restore');time.sleep(2);tap(package+':id/notificationOverflowMenu','notification-restored-menu');wait(toggle,'notification-restored');wait_server_notification(notification_id,before_server[notification_id]);report['notificationReadUnread']=True;report['notificationServerConfirmed']=True
                command('shell','input','keyevent','4');command('shell','input','keyevent','4');tap(package+':id/nav_tab_more','notification-return')
            logout();start();tap(package+':id/nav_tab_more','logout-restart-more');assert found(dump('anonymous-restored'),'Log in / join Wikipedia');capture('logged-out');report['logoutPersisted']=True
            report['passed']=True
    except Exception as error:report['error']=safe(str(error));raise
    finally:command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
