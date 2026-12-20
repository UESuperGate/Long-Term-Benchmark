"""Native pinned Matrix SDK regression against real local Dendrite and sliding-sync."""
import argparse,hashlib,json,os,pathlib,re,secrets,shlex,shutil,subprocess,sys,time
from contextlib import ExitStack
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--project',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');p.add_argument('--timeline',action='store_true');p.add_argument('--keep-room',action='store_true');p.add_argument('--dual',action='store_true');p.add_argument('--actions',action='store_true');p.add_argument('--handoff-out',type=pathlib.Path);p.add_argument('--bundle');p.add_argument('--identity-reset-user');p.add_argument('--reaction',action='store_true');p.add_argument('--oidc-redirect-check',action='store_true')
p.add_argument('--pinned',action='store_true',help='Verify Element X v0.5.3 pinned messages against the real test room')
p.add_argument('--pinned-base',action='store_true',help='Confirm v0.5.1 keeps native pin entry points closed')
p.add_argument('--pinned-context',action='store_true',help='Verify navigation to a pin outside the latest SDK timeline page')
p.add_argument('--pinned-permissions',action='store_true',help='Verify live loss of pin permission while a pin remains visible')
p.add_argument('--pinned-actions',action='store_true',help='Verify forwarding, source and redaction from the native pinned collection')
p.add_argument('--deactivation-user',help='Run destructive account deactivation only on a dedicated ltbdeact test account')
p.add_argument('--deactivation-base',action='store_true',help='Confirm the native deactivation entry is absent in v0.6.1')
sync_probes=p.add_mutually_exclusive_group()
sync_probes.add_argument('--native-sync-missing',action='store_true',help='Verify default native discovery rejects the private legacy-only server')
sync_probes.add_argument('--native-sync-public',action='store_true',help='Verify public Matrix native discovery without authenticating')
p.add_argument('--toggle-sliding-sync',action='store_true',help='Switch a signed-in v0.6.1 proxy test session to native discovery')
p.add_argument('--read-status',action='store_true',help='Verify unread markers and Matrix read receipt privacy in an isolated room')
p.add_argument('--unread-filter',action='store_true',help='Also exercise the native Unreads filter and room indicator')
p.add_argument('--share-presence',action='store_true',help='Check actual room typing and displayed receipts with the native privacy control')
p.add_argument('--group-presence',action='store_true',help='Check receipt details and typing summaries for three real room members')
p.add_argument('--receipt-profile',action='store_true',help='Open a real receipt participant profile and verify its Matrix actions')
p.add_argument('--receipt-profile-only',action='store_true',help='Run the isolated group and profile fixture without repeating the settings cycle')
p.add_argument('--members-profile',action='store_true',help='Also verify the profile reached from the native room member list')
p.add_argument('--profile-avatar',action='store_true',help='Verify a synthetic Matrix room avatar in the native profile and preview')
p.add_argument('--profile-block-filter',action='store_true',help='Verify actual hidden and restored messages across native block and unblock')
a=p.parse_args()
if a.identity_reset_user and (not a.bundle or not re.fullmatch(r'ltbreset[a-f0-9]{8}',a.identity_reset_user)):
    p.error('--identity-reset-user requires an isolated bundle and a dedicated ltbreset test account')
if a.reaction and (not a.timeline or a.actions):p.error('--reaction requires --timeline and runs without --actions')
if a.oidc_redirect_check and not a.bundle:p.error('--oidc-redirect-check requires an isolated bundle')
if a.pinned and (not a.bundle or not a.timeline or a.dual or a.actions or a.keep_room):
    p.error('--pinned requires an isolated bundle and --timeline without --dual, --actions, or --keep-room')
if a.pinned_context and not a.pinned:p.error('--pinned-context requires --pinned')
if a.pinned_permissions and not a.pinned:p.error('--pinned-permissions requires --pinned')
if a.pinned_actions and (not a.pinned or a.pinned_permissions):p.error('--pinned-actions requires --pinned without changing the room role')
if a.pinned_base and (not a.bundle or a.pinned or a.timeline or a.actions or a.dual or a.keep_room or
                      a.identity_reset_user or a.deactivation_user or a.deactivation_base or a.oidc_redirect_check):
    p.error('--pinned-base requires a standalone isolated v0.5.1 package')
if a.deactivation_base and (not a.bundle or a.pinned or a.timeline or a.actions or a.dual or a.keep_room or
                            a.identity_reset_user or a.deactivation_user or a.oidc_redirect_check):
    p.error('--deactivation-base requires a standalone isolated v0.6.1 package')
if a.toggle_sliding_sync and not a.deactivation_base:
    p.error('--toggle-sliding-sync requires --deactivation-base and the isolated proxy package')
if a.read_status and (not a.bundle or a.timeline or a.actions or a.dual or a.keep_room or a.deactivation_base or
                      a.deactivation_user or a.pinned or a.pinned_base or a.identity_reset_user or a.native_sync_missing or
                      a.native_sync_public or a.oidc_redirect_check):
    p.error('--read-status requires a standalone isolated package')
if a.unread_filter and not a.read_status:p.error('--unread-filter requires the isolated read-status scenario')
if a.share_presence and not a.read_status:p.error('--share-presence requires the isolated read-status scenario')
if a.group_presence and not a.share_presence:p.error('--group-presence requires --share-presence')
if a.receipt_profile and not a.group_presence:p.error('--receipt-profile requires --group-presence')
if a.receipt_profile_only and (not a.receipt_profile or a.unread_filter):p.error('--receipt-profile-only requires --receipt-profile and omits --unread-filter')
if a.members_profile and not a.receipt_profile_only:p.error('--members-profile requires --receipt-profile-only')
if a.profile_avatar and not a.receipt_profile_only:p.error('--profile-avatar requires --receipt-profile-only')
if a.profile_block_filter and (not a.receipt_profile_only or a.members_profile or a.profile_avatar):
    p.error('--profile-block-filter requires --receipt-profile-only and runs separately from avatar and member-list comparisons')
if (a.native_sync_missing or a.native_sync_public) and (not a.bundle or a.deactivation_base or a.pinned or a.timeline or
    a.actions or a.dual or a.keep_room or a.identity_reset_user or a.deactivation_user or a.oidc_redirect_check or a.pinned_base):
    p.error('Native sync probes require a standalone isolated package')
if a.deactivation_user and (not a.bundle or not re.fullmatch(r'ltbdeact[a-f0-9]{8}',a.deactivation_user) or a.timeline or a.identity_reset_user or a.oidc_redirect_check):
    p.error('--deactivation-user requires an isolated bundle and a dedicated ltbdeact test account')
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();bundle=a.bundle or 'io.element.x.harmony.integration';binary=str(hdc_bin())
if a.bundle:
    assert re.fullmatch(r'io\.element\.x\.harmony\.integration\.[a-z][a-z0-9]*',bundle)
    assert json.loads((project/'AppScope/app.json5').read_text(encoding='utf8'))['app']['bundleName']==bundle
if a.deactivation_user:
    target=json.loads((project/'target-version.json').read_text(encoding='utf8'))
    assert target['androidCommit']=='cec945cd07c639f8bbae886d76817f750d414709' and target['sdkVersion']=='0.2.47', 'Use the isolated v0.6.3 candidate'
if a.deactivation_base:
    target=json.loads((project/'target-version.json').read_text(encoding='utf8'))
    assert target['androidCommit']=='da57b0416b2cac420116ca995fdb4b835d8e80f7' and target['sdkVersion']=='0.2.46', 'Use the isolated v0.6.1 candidate'
if a.native_sync_missing or a.native_sync_public:
    target=json.loads((project/'target-version.json').read_text(encoding='utf8'))
    assert target['sdkVersion'] in ('0.2.46','0.2.47'), 'This assertion requires the native-by-default SDKs'
    binding=json.loads((project/'integration-source-binding.json').read_text(encoding='utf8'))
    assert all('feature.simplifiedSlidingSync' not in change['new'] and 'if (!fs.accessSync(path))' not in change['new']
               for change in binding['changes']), 'Use the unmodified default discovery preference'
if a.pinned_base:
    target=json.loads((project/'target-version.json').read_text(encoding='utf8'))
    assert target['androidCommit']=='4ecc9f46b6627f89184d66b758094a7c4a24c258' and target['sdkVersion']=='0.2.40', 'Use the isolated v0.5.1 candidate'
account_name=a.identity_reset_user or a.deactivation_user or 'alice'
password=(ROOT/f'_sources/integration-services/private/matrix-{account_name}-password.txt').read_text().strip();redactions=[password]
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
def wait(value,name,timeout=150):
    top_controls={'new-room','room-conversation','room-pinned','room-members','verification-state','rooms-search','members-search'}
    deadline=time.monotonic()+timeout
    while time.monotonic()<deadline:
        tree=dump(name);found=[r for r in tree if (r.get('id')==value or r.get('text')==value) and r.get('visible')=='true' and r.get('enabled')!='false']
        if found:return found
        target=next((r for r in tree if r.get('id')==value or r.get('text')==value),None);scroll=next((r for r in tree if r.get('type')=='Scroll' and r.get('visible')=='true'),None)
        if target and scroll:
            bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))));original=list(map(int,re.findall(r'-?\d+',target.get('origBounds',''))))
            if len(bounds)==4 and len(original)==4:
                x1,y1,x2,y2=bounds;up=original[1]>=y1;command('shell','uitest','uiInput','swipe',str(x1+12),str(y2-120 if up else y1+120),str(x1+12),str(y1+120 if up else y2-120),'600')
        elif scroll and not target and (value in top_controls or value.startswith('pinned-forward-room-') or value in ['room-invite-user','room-invite-submit','room-details-back','room-leave','members-back','logout','identity-reset-open','identity-reset-password','identity-reset-finish','identity-reset-cancel','identity-reset-result','identity-reset-error','settings-pinned-events','settings-view-message-source','settings-back','settings-deactivate-account','settings-simplified-sliding-sync','settings-public-read-receipts','room-toggle-read']):
            # ArkUI omits controls beyond the viewport. Top-level room navigation sits above the room form.
            bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))))
            if len(bounds)==4:
                x1,y1,x2,y2=bounds
                start_y,end_y=(y1+120,y2-120) if value in top_controls else (y2-120,y1+120)
                command('shell','uitest','uiInput','swipe',str(x1+12),str(start_y),str(x1+12),str(end_y),'600')
        time.sleep(.7)
    raise AssertionError('Timed out: '+value)
def tap(value,name,text=None):
    found=wait(value,name+'-before')
    if len(found)>1:
        def dialogs(node):
            if node.get('attributes',{}).get('type')=='AlertDialog':yield node
            for child in node.get('children',[]):yield from dialogs(child)
        dialog=list(dialogs(json.loads((out/(name+'-before.json')).read_text(encoding='utf8'))))
        if len(dialog)==1:
            found=[r for r in rows(dialog[0]) if r.get('text')==value and r.get('visible')=='true' and r.get('enabled')!='false']
            def dialog_actions(node,button=None):
                attributes=node.get('attributes',{})
                if attributes.get('type')=='Button':button=attributes
                if button and attributes.get('text')==value and attributes.get('visible')=='true' and button.get('enabled')=='true':
                    yield button
                for child in node.get('children',[]):yield from dialog_actions(child,button)
            actions=list(dialog_actions(dialog[0]))
            if len(actions)==1:found=actions
    assert len(found)==1,(value,len(found));r=found[0];x1,y1,x2,y2=map(int,re.findall(r'-?\d+',r['bounds']));assert x2>x1 and y2>y1
    command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2))
    if text is not None:
        command('shell','uitest','uiInput','keyEvent','2072','2017');command('shell','uitest','uiInput','keyEvent','2055');command('shell','uitest','uiInput','text',text);time.sleep(.5)
        keyboard=dump(name+'-keyboard')
        if any(item.get('id')=='KeyboardCanvas' and item.get('visible')=='true' for item in keyboard):
            command('shell','uitest','uiInput','keyEvent','2');keyboard=[]
        for item in keyboard:
            if item.get('type')=='Scroll':
                bounds=list(map(int,re.findall(r'-?\d+',item.get('bounds',''))));original=list(map(int,re.findall(r'-?\d+',item.get('origBounds',''))))
                if len(bounds)==4 and len(original)==4 and original[3]-bounds[3]>300:command('shell','uitest','uiInput','keyEvent','2');break
    report['steps'].append({'name':name,'id':value,'bounds':r['bounds'],'realUi':True,'input':text is not None});time.sleep(.5)
def message_row(text,name,timeout=90):
    deadline=time.monotonic()+timeout
    while time.monotonic()<deadline:
        tree=dump(name);found=[r for r in tree if r.get('id','').startswith('message-body-') and r.get('text')==text]
        if found:return found[0]['id'].removeprefix('message-body-')
        time.sleep(1)
    raise AssertionError('SDK timeline message missing: '+text)

def capture(name):
    command('shell','uitest','screenCap','-p','/data/local/tmp/element-client.png');command('file','recv','/data/local/tmp/element-client.png',str(out/(name+'.png')))
def start():
    command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');deadline=time.monotonic()+90
    while time.monotonic()<deadline:
        time.sleep(1);tree=dump('startup-ready')
        if any(r.get('id') in ['homeserver-next','login-title','rooms-title','client-error'] for r in tree):return
    raise AssertionError('Client startup did not settle')
def open_unmatched_oidc_callback():
    launch=command('shell','aa','start','-A','ohos.want.action.viewData','-e','entity.system.browsable',
                   '-U','io.element.x.harmony://oidc/callback?code=unmatched-test-code&state=unmatched-test-state')
    assert 'success' in launch.lower(),launch
    return launch
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes());shutil.copyfile(project/'integration-source-binding.json',out/'integration-source-binding.json')
import urllib.request,urllib.parse
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));observer_token=''
if a.profile_avatar:
    from profile_avatar_fixture import SECOND_ROOM_AVATAR_COLORS, capture_room_avatar, publish_room_avatar
    shutil.copyfile(pathlib.Path(__file__).with_name('profile_avatar_fixture.py'),out/'profile_avatar_fixture.py')
if a.profile_block_filter:
    from profile_block_fixture import private_direct_invite, send_verified_message
    shutil.copyfile(pathlib.Path(__file__).with_name('profile_block_fixture.py'),out/'profile_block_fixture.py')
def api(path,body=None,method=None):
    headers={'Content-Type':'application/json'}
    if observer_token:headers['Authorization']='Bearer '+observer_token
    request=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,data=json.dumps(body).encode() if body is not None else None,headers=headers,method=method)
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

def verify_read_status(room,account,name):
    room_path='/rooms/'+urllib.parse.quote(room,safe='')
    marker_path='/user/'+urllib.parse.quote(account,safe='')+room_path+'/account_data/com.famedly.marked_unread'
    recipient='@bob:127.0.0.1:18769'
    def mark(expected):
        deadline=time.monotonic()+20
        while time.monotonic()<deadline:
            try:
                if api(marker_path).get('unread') is expected:return
            except urllib.error.HTTPError as error:
                if error.code!=404:raise
            time.sleep(1)
        raise AssertionError(f'Private homeserver did not return unread={expected}')

    def other(path,token='',body=None,method=None):
        headers={'Content-Type':'application/json'}
        if token:headers['Authorization']='Bearer '+token
        req=urllib.request.Request('http://127.0.0.1:18769/_matrix/client/v3'+path,
                                   data=None if body is None else json.dumps(body).encode(),headers=headers,method=method)
        with opener.open(req,timeout=12) as response:return json.load(response)

    def receipts(sync,event_id):
        events=sync.get('rooms',{}).get('join',{}).get(room,{}).get('ephemeral',{}).get('events',[])
        return {kind for row in events if row.get('type')=='m.receipt'
                for kind,users in row.get('content',{}).get(event_id,{}).items() if account in users}

    def await_receipt(sync,cursor,event_id,kind):
        deadline=time.monotonic()+35
        while time.monotonic()<deadline:
            response=sync('/sync?timeout=0&since='+urllib.parse.quote(cursor,safe=''))
            kinds=receipts(response,event_id)
            if kind in kinds:return kind
            if kind=='m.read.private' and 'm.read' in kinds:
                # Dendrite v0.15.2 serializes all own receipts under m.read in /sync.
                # The scoped storage query below must independently confirm the actual kind.
                return 'm.read'
            cursor=response['next_batch']
            time.sleep(1)
        raise AssertionError(f'{kind} was not received by the independent session')

    def stored_receipt_kind(event_id):
        psql=ROOT.parent/'.tools/postgresql-17.12-4/pgsql/bin/psql.exe'
        pg_password=(ROOT/'_sources/integration-services/private/matrix-postgres-password.txt').read_text().strip()
        env=dict(os.environ,PGPASSWORD=pg_password,PGHOST='127.0.0.1',PGPORT='18768',PGUSER='ltb_matrix')
        sql="SELECT receipt_type FROM syncapi_receipts WHERE room_id = :'room' AND user_id = :'actor' AND event_id = :'event';\n"
        result=subprocess.run([str(psql),'-X','-A','-t','-d','dendrite','-v','ON_ERROR_STOP=1',
             '-v','room='+room,'-v','actor='+account,'-v','event='+event_id],input=sql,capture_output=True,text=True,timeout=8,env=env)
        if result.returncode:raise AssertionError('Could not verify the stored private fixture receipt')
        return result.stdout.strip()

    if not a.receipt_profile_only:
        tap('room-toggle-read','mark-room-unread');mark(True)
        report['serverMarkedUnread']=True
        start();wait('rooms-title','unread-cold-chats')
        tap('rooms-search','find-unread-room',name)
        if a.unread_filter:
            tap('rooms-filter-unreads','filter-marked-unread-room')
            assert wait('room-unread-'+room,'marked-unread-badge')[0]['text']=='Unread'
            report['markedRoomAppearedUnderUnreads']=True
        row=wait('room-'+room,'unread-room-row')[0]
        x1,y1,x2,y2=map(int,re.findall(r'-?\d+',row['bounds']))
        command('shell','uitest','uiInput','longClick',str((x1+x2)//2),str((y1+y2)//2))
        wait('Mark as read','unread-room-context-menu')
        report['coldRoomContextMenuShowsMarkAsRead']=True
        command('shell','uitest','uiInput','keyEvent','2')
        tap('room-'+room,'unread-cold-room')
        assert wait('room-read-state','unread-cold-state')[0]['text']=='Unread'
        report['manualUnreadSurvivedRestart']=True

    assert api(room_path+'/invite',{'user_id':recipient})=={}
    bob_password=(ROOT/'_sources/integration-services/private/matrix-bob-password.txt').read_text().strip()
    redactions.append(bob_password)
    token=other('/login',body={'type':'m.login.password','identifier':{'type':'m.id.user','user':'bob'},'password':bob_password})['access_token']
    redactions.append(token)
    try:
        other(room_path+'/join',token,{})
        def peer_typing(enabled):
            other(room_path+'/typing/'+urllib.parse.quote(recipient,safe=''),token,{'typing':enabled,'timeout':20000},'PUT')

        def assert_draft_typing(enabled):
            tap('message-input','focus-draft-for-typing')
            cursor=other('/sync?timeout=0',token)['next_batch']
            command('shell','uitest','uiInput','text','PresenceFixture')
            deadline=time.monotonic()+(6 if enabled else 5)
            observed=False
            while time.monotonic()<deadline:
                response=other('/sync?timeout=0&since='+urllib.parse.quote(cursor,safe=''),token)
                events=response.get('rooms',{}).get('join',{}).get(room,{}).get('ephemeral',{}).get('events',[])
                if any(e.get('type')=='m.typing' and account in e['content'].get('user_ids',[]) for e in events):
                    observed=True
                    break
                cursor=response['next_batch'];time.sleep(.25)
            assert any(row.get('id')=='message-input' and row.get('text')=='PresenceFixture'
                       for row in dump('presence-draft-entered')), 'The composer did not contain the typed draft'
            assert observed is enabled,'Peer typing event did not match the privacy setting'
            command('shell','uitest','uiInput','keyEvent','2072','2017')
            command('shell','uitest','uiInput','keyEvent','2055')
            tree=dump('presence-draft-cleared')
            if any(row.get('id')=='KeyboardCanvas' and row.get('visible')=='true' for row in tree):
                command('shell','uitest','uiInput','keyEvent','2')
            assert wait('timeline-details','presence-draft-room-still-open',12)

        def post_public_receipt(event,observer):
            receipt_path=room_path+'/receipt/m.read/'+urllib.parse.quote(event,safe='')
            for attempt in range(3):
                try:
                    other(receipt_path,observer,{})
                    return
                except ConnectionResetError:
                    report['peerReceiptTransportRetries']=report.get('peerReceiptTransportRetries',0)+1
                    if attempt==2:raise
                    time.sleep(.5)

        def assert_incoming_presence(enabled):
            body='Presence readback '+secrets.token_hex(4)
            sent=api(room_path+'/send/m.room.message/'+secrets.token_hex(12),{'msgtype':'m.text','body':body},'PUT')['event_id']
            item=message_row(body,'presence-receipt-fixture')
            cursor=api('/sync?timeout=0')['next_batch'] if not enabled else ''
            post_public_receipt(sent,token)
            peer_typing(True)
            if enabled:
                member=api(room_path+'/state/m.room.member/'+urllib.parse.quote(recipient,safe=''))
                name=member.get('displayname')
                assert name and name!=recipient,'Fixture member did not have a distinct Matrix display name'
                expected={'room-typing':name+' is typing','message-receipts-'+item:'Read by '+name}
                deadline=time.monotonic()+18
                while time.monotonic()<deadline:
                    tree=dump('presence-display-name-labels')
                    visible={row.get('id'):row.get('text') for row in tree if row.get('visible')=='true'}
                    if all(visible.get(key)==value for key,value in expected.items()):break
                    time.sleep(.5)
                else:raise AssertionError('Typing and receipt labels did not use the room display name')
            else:
                incoming=set()
                deadline=time.monotonic()+8
                while len(incoming)<2 and time.monotonic()<deadline:
                    response=api('/sync?timeout=0&since='+urllib.parse.quote(cursor,safe=''))
                    cursor=response['next_batch']
                    ephemeral=response.get('rooms',{}).get('join',{}).get(room,{}).get('ephemeral',{}).get('events',[])
                    for event in ephemeral:
                        kind=event.get('type'); content=event.get('content',{})
                        if kind=='m.typing' and recipient in content.get('user_ids',[]):incoming.add(kind)
                        if kind=='m.receipt' and recipient in content.get(sent,{}).get('m.read',{}):incoming.add(kind)
                    if len(incoming)<2:time.sleep(.5)
                assert incoming=={'m.typing','m.receipt'}, 'The homeserver did not send both presence fixtures'
                time.sleep(3)
                tree=dump('presence-indicators-hidden')
                assert any(row.get('id')=='message-body-'+item and row.get('visible')=='true' for row in tree)
                assert not any(row.get('id') in ('room-typing','message-receipts-'+item) and row.get('visible')=='true' for row in tree)
            peer_typing(False)
            if enabled:
                deadline=time.monotonic()+12
                while time.monotonic()<deadline:
                    if not any(row.get('id')=='room-typing' and row.get('visible')=='true' for row in dump('peer-typing-cleared')):break
                    time.sleep(.5)
                else:raise AssertionError('Peer typing indicator did not clear after the server update')

        def verify_group_presence():
            names={recipient:api(room_path+'/state/m.room.member/'+urllib.parse.quote(recipient,safe=''))['displayname']}
            group_tokens={recipient:token}
            joined=[]
            try:
                for username,display in [('ltbpresenceaster','Aster Receipt Fixture'),('ltbpresencecedar','Cedar Receipt Fixture')]:
                    user='@'+username+':127.0.0.1:18769'
                    password=(ROOT/'_sources/integration-services/private'/f'matrix-{username}-password.txt').read_text().strip()
                    redactions.append(password)
                    observer=other('/login',body={'type':'m.login.password','identifier':{'type':'m.id.user','user':username},'password':password})['access_token']
                    redactions.append(observer)
                    group_tokens[user]=observer
                    api(room_path+'/invite',{'user_id':user})
                    other(room_path+'/join',observer,{})
                    joined.append(user)
                    member={'membership':'join','displayname':display}
                    if a.profile_avatar and username=='ltbpresencecedar':
                        report['roomAvatarFixture']=publish_room_avatar(opener,observer,out)
                        member['avatar_url']=report['roomAvatarFixture']['mxc']
                    if a.profile_avatar and a.members_profile and username=='ltbpresenceaster':
                        report['secondRoomAvatarFixture']=publish_room_avatar(
                            opener,observer,out,SECOND_ROOM_AVATAR_COLORS,'second-room-profile-fixture.png')
                        member['avatar_url']=report['secondRoomAvatarFixture']['mxc']
                    other(room_path+'/state/m.room.member/'+urllib.parse.quote(user,safe=''),observer,member,'PUT')
                    names[user]=display
                body='Group readback '+secrets.token_hex(4)
                sent=api(room_path+'/send/m.room.message/'+secrets.token_hex(12),{'msgtype':'m.text','body':body},'PUT')['event_id']
                item=message_row(body,'group-receipt-event')
                for user,observer in group_tokens.items():
                    post_public_receipt(sent,observer)
                    time.sleep(.2)
                    other(room_path+'/typing/'+urllib.parse.quote(user,safe=''),observer,{'typing':True,'timeout':25000},'PUT')
                newest=list(names)[-1]
                expected_receipt='Read by '+names[newest]+' and 2 others'
                deadline=time.monotonic()+20
                while time.monotonic()<deadline:
                    tree=dump('group-presence-aggregate')
                    visible={row.get('id'):row.get('text') for row in tree if row.get('visible')=='true'}
                    typing=visible.get('room-typing') or ''
                    if typing.endswith(' and 1 other are typing') and sum(name in typing for name in names.values())==2 and visible.get('message-receipts-'+item)==expected_receipt:break
                    time.sleep(.5)
                else:raise AssertionError('The group typing and receipt summaries did not match the real three-member fixture')
                report['groupTypingAndReceiptAggregate']=True
                tap('message-receipts-'+item,'open-group-receipt-details')
                wait('receipt-details-title','group-receipt-details-title',12)
                observed=[]
                for user in reversed(list(names)):
                    reader=wait('receipt-reader-'+user,'group-receipt-reader',10)[0]
                    assert reader['text']==names[user]
                    assert wait('receipt-time-'+user,'group-receipt-time',10)[0]['text']
                    observed.append(int(re.findall(r'\d+',reader['bounds'])[1]))
                assert observed==sorted(observed) and len(set(observed))==3,'Receipt details did not follow newest-first order'
                if a.receipt_profile:
                    verify_receipt_profile(newest,group_tokens[newest])
                else:
                    tap('receipt-details-back','close-group-receipt-details')
                wait('timeline-details','group-receipt-details-returned',12)
                report['groupReceiptDetailsMatchedNamesTimesAndOrder']=True
            finally:
                for user,observer in group_tokens.items():
                    try:
                        other(room_path+'/typing/'+urllib.parse.quote(user,safe=''),observer,{'typing':False},'PUT')
                    finally:
                        if user!=recipient:
                            try:
                                if user in joined:other(room_path+'/leave',observer,{})
                            finally:other('/logout',observer,{})

        def verify_receipt_profile(user,observer):
            user_path=urllib.parse.quote(user,safe='')
            profile=api(room_path+'/state/m.room.member/'+user_path)
            blocked_path='/user/'+urllib.parse.quote(account,safe='')+'/account_data/m.ignored_user_list'
            direct_path='/user/'+urllib.parse.quote(account,safe='')+'/account_data/m.direct'

            def account_data(path):
                try:return api(path)
                except urllib.error.HTTPError as error:
                    if error.code==404:return {}
                    raise

            def blocked_users():
                return account_data(blocked_path).get('ignored_users',{})

            tap('receipt-reader-'+user,'open-actual-receipt-participant')
            assert wait('member-profile-id','receipt-profile-id')[0]['text']==user
            expected_name=profile.get('displayname') or user
            deadline=time.monotonic()+15
            while time.monotonic()<deadline:
                if wait('member-profile-title','receipt-profile-name',5)[0]['text']==expected_name:break
                time.sleep(.5)
            else:raise AssertionError('The receipt profile did not match the actual Matrix user profile')
            report['receiptParticipantProfileMatchedServer']=True
            if a.profile_avatar:
                assert profile['avatar_url']==report['roomAvatarFixture']['mxc']
                assert api('/profile/'+user_path).get('avatar_url')!=profile['avatar_url']
                avatar_id='member-profile-avatar'
                avatar=wait(avatar_id,'room-avatar-native-layout',20)[0]
                bounds=list(map(int,re.findall(r'-?\d+',avatar['bounds'])))
                report['roomAvatarProfilePixels']=capture_room_avatar(out,capture,'room-avatar-native',bounds)
                tap(avatar_id,'open-room-avatar-preview')
                expanded=wait(avatar_id,'room-avatar-preview-layout',15)[0]
                preview=list(map(int,re.findall(r'-?\d+',expanded['bounds'])))
                assert preview[3]-preview[1]>bounds[3]-bounds[1]
                report['roomAvatarPreviewPixels']=capture_room_avatar(out,capture,'room-avatar-preview',preview)
                tap('member-profile-back','close-room-avatar-preview')
                assert wait('member-profile-id','room-avatar-return-to-profile')[0]['text']==user
            before=account_data(blocked_path)
            assert user not in before.get('ignored_users',{}),'The isolated target must start unblocked'
            try:
                tap('member-profile-block','request-receipt-profile-block')
                tap('Cancel','cancel-receipt-profile-block')
                assert user not in blocked_users()
                tap('member-profile-block','request-receipt-profile-block-again')
                tap('Block','confirm-receipt-profile-block')
                assert wait('Unblock user','blocked-member-profile-action',15)
                assert user in blocked_users()
                if a.profile_block_filter:
                    tap('member-profile-back','leave-blocked-profile-for-native-chat')
                    wait('timeline-details','blocked-group-chat')
                    def sender_request(path,body=None,method=None):return other(path,observer,body,method)
                    blocked=send_verified_message(sender_request,room_path,'Blocked peer',user)
                    control=send_verified_message(api,room_path,'Visible control',account)
                    message_row(control['body'],'visible-unblocked-control')
                    for sample in range(3):
                        frame=dump('blocked-message-visibility-'+str(sample))
                        assert all(row.get('text')!=blocked['body'] for row in frame),'A blocked member message appeared'
                        time.sleep(.5)
                    report['blockedGroupMessage']={'hidden':True,'peer':blocked,'control':control}
                    def control_request(path,body=None,method=None):return other(path,token,body,method)
                    with private_direct_invite(sender_request,account,'Blocked DM',api) as hidden_invite, \
                         private_direct_invite(control_request,account,'Visible DM',api) as control_invite:
                        tap('timeline-details','leave-timeline-for-direct-invites')
                        tap('room-details-back','open-chats-for-direct-invites')
                        tap('rooms-search','search-for-control-invite',control_invite['name'])
                        wait('room-'+control_invite['roomId'],'unblocked-direct-invite-visible',30)
                        tap('rooms-search','search-for-hidden-invite',hidden_invite['name'])
                        wait('rooms-empty','blocked-direct-invite-not-listed',20)
                        report['blockedDirectInvite']={'hidden':True,'peer':hidden_invite,'control':control_invite}
                        tap('rooms-search','find-group-after-direct-invites',name)
                        tap('room-'+room,'open-group-after-direct-invites')
                    tap('room-members','open-members-to-unblock-member')
                    tap('members-search','find-blocked-profile',expected_name)
                    tap('member-view-profile-'+user,'reopen-blocked-member-profile')
                tap('member-profile-block','request-receipt-profile-unblock')
                tap('Unblock','confirm-receipt-profile-unblock')
                assert wait('Block user','unblocked-member-profile-action',15)
                assert user not in blocked_users()
                report['receiptProfileBlockCancelAndServerRoundtrip']=True
            finally:
                if user in blocked_users():api(blocked_path,before,'PUT')

            if a.profile_block_filter:
                tap('member-profile-back','leave-unblocked-profile')
                tap('members-back','leave-members-after-unblock')
                tap('room-conversation','open-timeline-after-unblock')
                restored=send_verified_message(sender_request,room_path,'Restored peer',user)
                message_row(restored['body'],'unblocked-peer-message-visible')
                report['restoredGroupMessage']={'visible':True,**restored}
                return

            def return_from_direct_room():
                tap('timeline-details','close-receipt-direct-conversation')
                tap('room-details-back','return-to-chats-from-receipt-direct')
                tap('rooms-search','find-original-receipt-profile-room',name)
                tap('room-'+room,'original-receipt-profile-room')
                tap('room-conversation','restore-original-receipt-profile-conversation')

            existing=set(account_data(direct_path).get(user,[]))
            dm=''
            try:
                tap('member-profile-message','start-direct-room-from-receipt-profile')
                wait('timeline-details','receipt-profile-direct-timeline',45)
                direct=account_data(direct_path).get(user,[])
                candidates=[room_id for room_id in direct if room_id not in existing]
                assert len(candidates)==1,'Expected a new direct room for the dedicated participant'
                dm=candidates[0]
                assert room_state(dm,'m.room.encryption')['algorithm']=='m.megolm.v1.aes-sha2'
                member=api('/rooms/'+urllib.parse.quote(dm,safe='')+'/state/m.room.member/'+user_path)
                assert member['membership']=='invite' and member.get('is_direct') is True
                report['receiptProfileCreatedEncryptedDirectInvite']=True
                return_from_direct_room()
                if a.receipt_profile_only:
                    body='Profile sender '+secrets.token_hex(4)
                    other(room_path+'/send/m.room.message/'+secrets.token_hex(12),observer,{'msgtype':'m.text','body':body},'PUT')
                    item=message_row(body,'profile-sender-event')
                    tap('message-sender-'+item,'open-profile-from-actual-message-sender')
                    assert wait('member-profile-id','message-sender-real-user')[0]['text']==user
                    assert wait('member-profile-title','message-sender-room-name')[0]['text']==expected_name
                    report['messageSenderProfileMatchedReceiptParticipant']=True
                    tap('member-profile-message','reopen-direct-room-from-message-sender')
                    wait('timeline-details','reused-receipt-profile-direct-timeline',45)
                    assert set(account_data(direct_path).get(user,[]))==existing|{dm},'Opening the existing direct room created a duplicate'
                    report['receiptProfileReusedExistingEncryptedDirectRoom']=True
                    return_from_direct_room()
                if a.members_profile:
                    tap('timeline-details','open-details-for-profile-member-list')
                    tap('room-members','open-profile-member-list')
                    if a.profile_avatar:
                        second='@ltbpresenceaster:127.0.0.1:18769'
                        second_member=api(room_path+'/state/m.room.member/'+urllib.parse.quote(second,safe=''))
                        assert second_member['avatar_url']==report['secondRoomAvatarFixture']['mxc']
                        tap('members-search','find-second-profile-avatar',second_member['displayname'])
                        tap('member-view-profile-'+second,'open-second-profile-avatar')
                        assert wait('member-profile-id','second-profile-avatar-id')[0]['text']==second
                        second_photo=wait('member-profile-avatar','second-profile-avatar-layout',20)[0]
                        second_bounds=list(map(int,re.findall(r'-?\d+',second_photo['bounds'])))
                        report['secondRoomAvatarProfilePixels']=capture_room_avatar(
                            out,capture,'second-room-avatar',second_bounds,SECOND_ROOM_AVATAR_COLORS)
                        tap('member-profile-back','back-from-second-profile-avatar')
                    tap('members-search','find-profile-member',expected_name)
                    tap('member-view-profile-'+user,'open-profile-from-member-list')
                    assert wait('member-profile-id','member-list-profile-id')[0]['text']==user
                    assert wait('member-profile-title','member-list-profile-name')[0]['text']==expected_name
                    if a.profile_avatar:
                        photo=wait('member-profile-avatar','restored-profile-avatar-layout',20)[0]
                        avatar_bounds=list(map(int,re.findall(r'-?\d+',photo['bounds'])))
                        report['restoredRoomAvatarProfilePixels']=capture_room_avatar(out,capture,'restored-room-avatar',avatar_bounds)
                    tap('member-profile-back','return-to-member-list-from-profile')
                    assert wait('members-search','restored-member-list-query')[0]['text']==expected_name
                    assert wait('member-view-profile-'+user,'restored-member-list-filter')
                    report['memberListProfileAndBackPreservedSearch']=True
                    tap('members-back','close-tested-member-list')
                    tap('room-conversation','return-to-tested-group-chat')
            finally:
                if not dm:
                    created=[room_id for room_id in account_data(direct_path).get(user,[]) if room_id not in existing]
                    if len(created)==1:dm=created[0]
                if dm:
                    dm_path='/rooms/'+urllib.parse.quote(dm,safe='')
                    try:other(dm_path+'/leave',observer,{})
                    finally:api(dm_path+'/leave',{})

        def peer_event(label):
            # A peer's room-scoped profile update is a genuine timeline event and has no implicit reader receipt.
            display=label+' '+secrets.token_hex(4)
            path=room_path+'/state/m.room.member/'+urllib.parse.quote(recipient,safe='')
            value=other(path,token,{'membership':'join','displayname':display},'PUT')
            return value['event_id'],'Changed display name to '+display

        if a.receipt_profile_only:
            tap('room-conversation','open-group-profile-conversation')
            _,label=peer_event('Profile fixture')
            message_row(label,'group-profile-room-member-synced')
            verify_group_presence()
            tap('timeline-details','leave-profile-tested-conversation')
            tap('room-details-back','leave-profile-tested-room-details')
            tap('logout','profile-scenario-logout')
            wait('homeserver-next','profile-scenario-logged-out')
            return

        tap('room-conversation','open-manually-unread');mark(False)
        report['openingClearedManualUnread']=True
        peer_cursor=other('/sync?timeout=0',token)['next_batch']
        command('shell','uitest','uiInput','keyEvent','1')
        tree=dump('read-receipt-background')
        assert not any(row.get('id')=='timeline-list' and row.get('visible')=='true' for row in tree)
        event_id,label=peer_event('Public receipt')
        time.sleep(6)
        response=other('/sync?timeout=0&since='+urllib.parse.quote(peer_cursor,safe=''),token)
        assert not receipts(response,event_id),'The background reader sent a receipt for a new event'
        report['newBackgroundEventWasNotMarkedRead']=True
        command('shell','aa','start','-b',bundle,'-a','EntryAbility')
        message_row(label,'render-public-receipt-event')
        await_receipt(lambda path:other(path,token),peer_cursor,event_id,'m.read')
        report['publicReceiptReachedOtherMember']=True
        if a.share_presence:
            assert_incoming_presence(True)
            report['peerTypingAndReceiptShown']=True
            assert_draft_typing(True)
            report['draftTypingReachedOtherMember']=True

        tap('timeline-details','return-to-room-details')
        tap('room-toggle-read','mark-unread-from-details');mark(True)
        tap('room-toggle-read','mark-read-from-details');mark(False)
        report['manualMarkReadClearedServerFlag']=True
        tap('room-details-back','return-to-chat-list')
        if a.unread_filter:
            assert wait('rooms-empty','read-room-removed-from-filter')[0]['text']=='No matching unread chats.'
            tap('rooms-filter-all','clear-unreads-filter')
            wait('room-'+room,'room-restored-after-clearing-filter')
            report['readRoomRemovedFromUnreadsAndRestoredInAllChats']=True
        tap('settings-open','read-receipt-settings');tap('settings-public-read-receipts','disable-public-read-receipts')
        tap('settings-back','return-from-read-receipt-settings')
        start();wait('rooms-title','private-receipt-cold-chats')
        tap('rooms-search','find-private-receipt-room',name)
        tap('room-'+room,'private-receipt-room')
        tap('room-conversation','private-receipt-conversation')
        self_cursor=api('/sync?timeout=0')['next_batch']
        peer_cursor=other('/sync?timeout=0',token)['next_batch']
        event_id,label=peer_event('Private receipt')
        message_row(label,'render-private-receipt-event')
        own_kind=await_receipt(api,self_cursor,event_id,'m.read.private')
        report['sameAccountPrivateReceiptSyncType']=own_kind
        if own_kind!='m.read.private':
            assert stored_receipt_kind(event_id)=='m.read.private','An aliased sync receipt was not stored as private'
            report['privateReceiptTypeConfirmedInDendriteStore']=True
        assert not receipts(other('/sync?timeout=0&since='+urllib.parse.quote(peer_cursor,safe=''),token),event_id)
        report['privateReceiptVisibleOnlyToAccount']=True
        report['receiptPrivacySurvivedRestart']=True
        if a.share_presence:
            assert_incoming_presence(False)
            assert_draft_typing(False)
            report['incomingPresenceHiddenAndDraftTypingSuppressed']=True
            tap('timeline-details','privacy-return-to-details')
            tap('room-details-back','privacy-return-to-chats')
            tap('settings-open','reenable-share-presence-settings')
            tap('settings-public-read-receipts','reenable-share-presence')
            tap('settings-back','leave-reenabled-share-presence-settings')
            tap('rooms-search','find-reenabled-presence-room',name)
            tap('room-'+room,'reenabled-presence-room')
            tap('room-conversation','reenabled-presence-conversation')
            assert_incoming_presence(True)
            assert_draft_typing(True)
            report['reenablingPresenceRestoredIndicatorsAndTyping']=True
            if a.group_presence:verify_group_presence()
        tap('timeline-details','leave-tested-conversation')
        tap('room-details-back','leave-tested-room-details')
        tap('logout','read-status-logout');wait('homeserver-next','read-status-logged-out')
    finally:
        try:other(room_path+'/leave',token,{})
        finally:other('/logout',token,{})
def verify_pinned_base():
    stamp=str(time.time_ns())
    name='Pinned baseline '+stamp
    message='Pinned fixture '+stamp
    room=api('/createRoom',{'name':name,'preset':'private_chat','visibility':'private'})['room_id']
    report['roomId']=room
    room_path='/rooms/'+urllib.parse.quote(room,safe='')
    event=api(room_path+'/send/m.room.message/'+stamp,{'msgtype':'m.text','body':message},'PUT')['event_id']
    api(room_path+'/state/m.room.pinned_events/',{'pinned':[event]},'PUT')
    assert room_state(room,'m.room.pinned_events')['pinned']==[event]

    tap('rooms-search','base-find-pinned-room',name)
    tap('room-'+room,'base-open-pinned-room')
    assert wait('room-details-id','base-room-details')[0]['text']==room
    assert not any(row.get('id')=='room-pinned' for row in dump('base-room-entry-points'))
    tap('room-conversation','base-open-conversation')
    message_row(message,'base-message-visible')
    tree=dump('base-timeline-entry-points')
    assert not any(row.get('id') in ('pinned-banner','pinned-banner-preview') for row in tree)
    assert room_state(room,'m.room.pinned_events')['pinned']==[event]
    capture('base-conversation')
    report['fixtureMessageVisible']=True
    report['nativePinnedControlsAbsent']=True

    tap('timeline-details','base-back-to-room-details')
    tap('room-leave','base-leave-room');tap('Leave','base-confirm-leave')
    wait('rooms-title','base-left-room')
    assert room not in api('/joined_rooms')['joined_rooms']
    report['nativeLeave']=True
    tap('logout','base-logout');wait('homeserver-next','base-logged-out')

def verify_pinned_message(room,room_name,message,event_id):
    def await_pins(expected):
        deadline=time.monotonic()+45
        while time.monotonic()<deadline:
            try:
                if room_state(room,'m.room.pinned_events')['pinned']==expected:return
            except urllib.error.HTTPError as error:
                if error.code!=404:raise
            time.sleep(.7)
        raise AssertionError('The real homeserver did not publish the expected pins')

    row=message_row(message,'pin-target')
    tap('message-actions-'+row,'pin-menu');tap('Pin','pin-event');await_pins([event_id])
    report['nativePinReadFromHomeserver']=True
    if a.pinned_context:
        room_path='/rooms/'+urllib.parse.quote(room,safe='')
        for index in range(24):
            api(room_path+'/state/m.room.topic/',{'topic':f'Pinned context fixture {index+1}'},'PUT')
        latest=api(room_path+'/messages?dir=b&limit=20')['chunk']
        assert len(latest)==20 and not any(event['event_id']==event_id for event in latest)
        report['pinnedEventOutsideLatestServerPage']=True
    start();wait('rooms-title','pinned-cold-chats')
    tap('rooms-search','pinned-cold-find-room',room_name);tap('room-'+room,'pinned-cold-open-room')
    tap('room-conversation','pinned-cold-open-timeline');wait('pinned-banner','pinned-cold-banner')
    report['pinnedColdRestore']=True
    tap('pinned-banner','pinned-banner');pinned=wait(message,'pinned-item')[0]
    pinned_id=pinned['id'].removeprefix('pinned-body-')
    assert pinned['id'].startswith('pinned-body-') and pinned_id
    tap('pinned-jump-'+pinned_id,'pinned-jump');wait('timeline-title','pinned-returned')
    target=message_row(message,'pinned-focused-message')
    wait('focused-event-'+target,'pinned-focused')
    report['nativePinnedJump']=True
    if a.pinned_context:
        wait('timeline-live','pinned-native-focused-timeline')
        report['sdkFocusedTimelineVisible']=True
    tap('pinned-banner','pinned-banner-reopen');pinned=wait(message,'pinned-item-reopened')[0]
    tap('pinned-unpin-'+pinned['id'].removeprefix('pinned-body-'),'pinned-unpin');await_pins([])
    wait('pinned-empty','pinned-empty-after-unpin');report['nativeUnpinReadFromHomeserver']=True
    tap('pinned-back','pinned-back');tree=dump('pinned-banner-removed')
    assert not any(row.get('id')=='pinned-banner' for row in tree)
    report['pinnedBannerRemoved']=True
def open_empty_pinned(room_name):
    wait(room_name,'pinned-room-name-synced')
    for attempt in range(1,4):
        tap('room-pinned',f'open-empty-pinned-{attempt}')
        try:
            wait('pinned-title','pinned-list-open',timeout=15)
            break
        except AssertionError:
            tree=dump(f'pinned-navigation-{attempt}')
            still_in_details=any(r.get('id')=='room-pinned' and r.get('visible')=='true' for r in tree)
            error=next((r.get('text') for r in tree if r.get('id') in ('client-error','conversation-error') and r.get('visible')=='true'),None)
            if error:raise AssertionError(error)
            if not still_in_details or attempt==3:raise
    wait('pinned-empty','empty-pinned')
    report['nativePinnedEmpty']=True
def verify_read_only_pins(room,account,message,event_id):
    room_path='/rooms/'+urllib.parse.quote(room,safe='')
    pins=room_path+'/state/m.room.pinned_events/'
    api(pins,{'pinned':[event_id]},'PUT')
    tap('pinned-banner','pinned-permissions-open')
    pinned=wait(message,'pinned-permissions-message')[0]
    assert pinned['id'].startswith('pinned-body-')
    unpin='pinned-unpin-'+pinned['id'].removeprefix('pinned-body-')
    wait(unpin,'pinned-permissions-owner-control')

    levels=room_state(room,'m.room.power_levels')
    levels.setdefault('events',{})['m.room.pinned_events']=100
    levels.setdefault('users',{})[account]=0
    api(room_path+'/state/m.room.power_levels/',levels,'PUT')
    saved=room_state(room,'m.room.power_levels')
    assert saved['users'][account]==0 and saved['events']['m.room.pinned_events']==100
    try:api(pins,{'pinned':[]},'PUT')
    except urllib.error.HTTPError as error:
        if error.code!=403:raise
    else:raise AssertionError('The private homeserver accepted unpin after permission was removed')

    deadline=time.monotonic()+40
    while time.monotonic()<deadline:
        tree=dump('pinned-read-only-list')
        message_visible=any(row.get('text')==message and row.get('visible')=='true' for row in tree)
        if message_visible and not any(row.get('id')==unpin and row.get('visible')=='true' for row in tree):break
        time.sleep(.7)
    else:raise AssertionError('Pinned message or its native controls did not reflect the new room permission')
    assert api(pins)['pinned']==[event_id]
    report['readOnlyPinStillVisible']=True;report['unpinDeniedAfterLivePermissionLoss']=True
    tap('pinned-back','pinned-permissions-back')
def verify_pinned_actions(room,room_name,message,event_id):
    source='/rooms/'+urllib.parse.quote(room,safe='')
    api(source+'/state/m.room.pinned_events/',{'pinned':[event_id]},'PUT')
    tap('pinned-banner','pinned-actions-open')
    pinned=wait(message,'pinned-actions-message')[0]
    assert pinned['id'].startswith('pinned-body-')
    menu='pinned-actions-'+pinned['id'].removeprefix('pinned-body-')
    tap(menu,'pinned-actions-source-menu');tap('View source','pinned-actions-source')
    assert wait('pinned-source-title','pinned-source-visible')[0]['text']=='Debug event info'
    wait('pinned-source-model','pinned-source-model-visible')
    report['nativePinnedEventSource']=True
    tap('pinned-source-back','pinned-source-close')

    destination_name='Pinned forward '+str(time.time_ns())
    encryption={'type':'m.room.encryption','state_key':'','content':{'algorithm':'m.megolm.v1.aes-sha2'}}
    destination=api('/createRoom',{'name':destination_name,'preset':'private_chat','visibility':'private','initial_state':[encryption]})['room_id']
    destination_path='/rooms/'+urllib.parse.quote(destination,safe='')
    report['forwardDestinationRoom']=destination
    try:
        # Reopen after synchronization so the new destination is included in the picker.
        tap('pinned-back','pinned-actions-refresh-start');tap('timeline-details','pinned-actions-refresh-details')
        tap('room-conversation','pinned-actions-refresh-conversation');tap('pinned-banner','pinned-actions-refresh-list')
        pinned=wait(message,'pinned-actions-after-refresh')[0]
        menu='pinned-actions-'+pinned['id'].removeprefix('pinned-body-')
        tap(menu,'pinned-forward-menu');tap('Forward','pinned-forward-action')
        tap('pinned-forward-room-'+destination,'pinned-forward-target');tap('pinned-forward-send','pinned-forward-send')
        wait('pinned-title','pinned-forward-returned')
        deadline=time.monotonic()+45
        while time.monotonic()<deadline:
            events=api(destination_path+'/messages?dir=b&limit=12')['chunk']
            encrypted=[event for event in events if event['type']=='m.room.encrypted']
            if encrypted:break
            time.sleep(.7)
        else:raise AssertionError('The destination did not receive the encrypted forward')
        assert len(encrypted)==1 and all(message not in json.dumps(event) for event in events)
        report['forwardCiphertextReadFromHomeserver']=True

        tap(menu,'pinned-redact-menu');tap('Remove message','pinned-redact-action');tap('Remove','pinned-redact-confirm')
        deadline=time.monotonic()+45
        while time.monotonic()<deadline:
            event=api(source+'/event/'+urllib.parse.quote(event_id,safe=''))
            if event.get('unsigned',{}).get('redacted_because'):break
            time.sleep(.7)
        else:raise AssertionError('The homeserver did not redact the pinned source event')
        report['redactedPinnedEventReadFromHomeserver']=True
        tap('pinned-back','pinned-actions-back');tap('timeline-details','pinned-actions-details');tap('room-details-back','pinned-actions-chats')
        tap('rooms-search','pinned-forward-find-destination',destination_name);tap('room-'+destination,'pinned-forward-open-destination')
        tap('room-conversation','pinned-forward-destination-timeline');wait(message,'pinned-forward-native-readback')
        report['forwardedMessageDecryptedInDestination']=True
        tap('timeline-details','pinned-forward-destination-details');tap('room-details-back','pinned-forward-back-to-chats')
        tap('rooms-search','pinned-forward-find-source',room_name);tap('room-'+room,'pinned-forward-open-source')
        tap('room-conversation','pinned-forward-source-timeline')
    finally:
        api(destination_path+'/leave',{})
        report['forwardDestinationLeft']=destination not in api('/joined_rooms')['joined_rooms']
def verify_native_sync_unavailable():
    with opener.open('http://127.0.0.1:18769/_matrix/client/versions',timeout=10) as response:
        advertised=json.load(response).get('unstable_features',{})
    assert advertised.get('org.matrix.simplified_msc3575') is not True
    tap('homeserver-next','connect-with-native-sync')
    error=wait('client-error','native-sync-missing-error',timeout=40)[0]['text']
    assert 'org.matrix.simplified_msc3575' in error, error
    tree=dump('native-sync-missing-welcome')
    assert not any(row.get('id') in ('login-title','rooms-title','signed-in-account') for row in tree)
    report['nativeSlidingSyncMissingRejected']=True
    report['nativeSlidingSyncError']=error

def verify_public_native_sync_discovery():
    homeserver='https://matrix.org'
    tap('homeserver-address','enter-public-native-homeserver',homeserver)
    assert wait('homeserver-address','public-native-homeserver-value')[0]['text']==homeserver
    tap('homeserver-next','connect-to-public-native-homeserver')
    deadline=time.monotonic()+50
    while time.monotonic()<deadline:
        tree=dump('public-native-login-discovery')
        error=next((row.get('text') for row in tree if row.get('id')=='client-error' and row.get('visible')=='true'),None)
        if error:raise AssertionError(error)
        if any(row.get('id')=='login-title' and row.get('visible')=='true' for row in tree):
            assert any(row.get('id')=='login-server' and row.get('text')==homeserver for row in tree)
            assert not any(row.get('id')=='signed-in-account' for row in tree)
            report['publicNativeSlidingSyncDiscovered']=True
            report['credentialsSubmitted']=False
            return
        time.sleep(1)
    raise AssertionError('Public native sliding sync discovery did not reach the login screen')

def verify_deactivation_base():
    tap('settings-open','base-deactivation-settings')
    wait('settings-back','base-deactivation-settings-end')
    tree=dump('base-account-settings')
    assert not any(row.get('id')=='settings-deactivate-account' or row.get('text')=='Deactivate account' for row in tree)
    report['nativeDeactivationEntryAbsent']=True
    capture('base-account-settings')
    if a.toggle_sliding_sync:
        wait('settings-simplified-sliding-sync','proxy-settings')
        tap('settings-simplified-sliding-sync','choose-native-sync')
        wait('homeserver-next','sync-setting-signed-out')
        start()
        verify_native_sync_unavailable()
        report['nativeSlidingSyncPreferenceSurvivedRestart']=True
        return
    tap('settings-back','base-account-settings-close')
    tap('logout','base-account-logout');wait('homeserver-next','base-account-logged-out')
    report['nativeSignOutAvailable']=True

def verify_account_deactivation(account):
    tap('settings-open','deactivation-settings')
    tap('settings-deactivate-account','deactivation-open')
    tree=dump('deactivation-empty-form')
    assert any(row.get('id')=='deactivation-start' and row.get('enabled')=='false' for row in tree)
    assert any(row.get('id')=='deactivation-erase' and row.get('checked')=='false' for row in tree)
    tap('deactivation-password','deactivation-wrong-password','wrong-disposable-password')
    tap('deactivation-erase','deactivation-erase-on')
    tap('deactivation-start','deactivation-start-confirmation')
    wait('deactivation-confirmation','deactivation-confirmation-visible')
    tap('deactivation-cancel-confirmation','deactivation-cancel')
    wait('deactivation-start','deactivation-form-retained')
    assert api('/account/whoami')['user_id']==account
    assert any(row.get('id')=='deactivation-erase' and row.get('checked')=='true' for row in dump('deactivation-erase-retained'))
    report['accountActiveAfterConfirmationCancel']=True

    tap('deactivation-start','deactivation-reopen-confirmation')
    tap('deactivation-confirm','deactivation-confirm-wrong-password')
    wait('deactivation-error','deactivation-wrong-password-rejected')
    wait('deactivation-retry','deactivation-direct-retry')
    assert api('/account/whoami')['user_id']==account
    assert any(row.get('id')=='deactivation-erase' and row.get('checked')=='true' for row in dump('deactivation-choice-retained-on-error'))
    report['wrongPasswordKeptSessionAndForm']=True

    tap('deactivation-password','deactivation-correct-password',password)
    tap('deactivation-retry','deactivation-submit-direct-retry')
    wait('Account deactivated','deactivation-success')
    wait('homeserver-next','deactivation-session-exited')
    assert not any(row.get('id')=='deactivation-retry' for row in dump('deactivation-no-retry-after-success'))
    global observer_token
    observer_token=''
    try:
        api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':account_name},'password':password})
    except urllib.error.HTTPError as error:
        if error.code not in (401,403) or json.load(error).get('errcode') not in ('M_USER_DEACTIVATED','M_FORBIDDEN'):raise
    else:raise AssertionError('The private homeserver accepted fresh login after deactivation')
    report['serverDeniedFreshLoginAfterDeactivation']=True
    start();wait('login-title','deactivation-cold-signed-out')
    assert not any(row.get('id')=='signed-in-account' for row in dump('deactivation-cold-no-session'))
    report['accountStayedSignedOutAfterRestart']=True
def verify_identity_reset(account):
    def master_key():
        keys=api('/keys/query',{'device_keys':{account:[]}}).get('master_keys',{}).get(account,{}).get('keys',{})
        return next(iter(keys.values()),'')

    before='';deadline=time.monotonic()+45
    while not before and time.monotonic()<deadline:
        before=master_key()
        if not before:time.sleep(.5)
    assert before,'The dedicated account did not upload its initial cross-signing identity'
    tap('security-open','reset-security');tap('identity-reset-open','reset-warning')
    tap('Cancel','cancel-reset-warning');assert master_key()==before
    report['cancelledBeforeMutation']=True
    tap('identity-reset-open','confirm-reset-warning');tap('Continue','confirm-identity-reset')
    deadline=time.monotonic()+70;auth_mode=''
    while time.monotonic()<deadline:
        tree=dump('reset-authentication')
        if any(row.get('id')=='identity-reset-password' for row in tree):auth_mode='password';break
        if any(row.get('id')=='identity-reset-result' for row in tree):auth_mode='none';break
        failure=next((row.get('text') for row in tree if row.get('id')=='client-error'),None)
        if failure:raise AssertionError(failure)
        time.sleep(.5)
    assert auth_mode,'Identity reset did not expose password authentication or a completed state'
    report['identityResetAuthentication']=auth_mode
    if auth_mode=='password':
        tap('identity-reset-cancel','cancel-at-reset-password')
        assert wait('identity-reset-result','reset-cancelled')[0]['text']=='Identity reset cancelled'
        assert master_key()==before
        report['cancelledDuringAuthentication']=True
        tap('identity-reset-open','restart-reset-after-cancel');tap('Continue','reconfirm-identity-reset')
        tap('identity-reset-password','incorrect-reset-password','incorrect-private-password')
        tap('identity-reset-finish','submit-incorrect-reset-password')
        wait('identity-reset-error','reset-password-rejected');assert master_key()==before
        report['incorrectPasswordPreservedIdentity']=True
        tap('identity-reset-password','reset-password',password);tap('identity-reset-finish','reset-finish')
    assert wait('identity-reset-result','identity-reset-complete')[0]['text']=='Encryption identity reset'
    capture('identity-reset-complete')
    assert wait('verification-state','identity-reset-verified')[0]['text']=='Verification: VERIFIED'
    report['deviceVerifiedAtCompletion']=True
    after=master_key();assert after and after!=before,'The real homeserver must publish a new master key'
    report['serverMasterKeyChanged']=True
    start();wait('rooms-title','identity-reset-cold-start')
    assert wait('signed-in-account','identity-reset-cold-account')[0]['text']==account
    assert master_key()==after;report['identityRetainedAfterRestart']=True
    tap('logout','identity-reset-logout');wait('homeserver-next','identity-reset-logged-out')
with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock,LOCK_EX);shutil.copyfile(project/'entry/build/default/outputs/default/entry-default-unsigned.hap',out/'subject.hap');shutil.copyfile(project/'.benchmark-build-receipt.json',out/'build-receipt.json')
    receipt=json.loads((out/'build-receipt.json').read_text());digest=hashlib.sha256((out/'subject.hap').read_bytes()).hexdigest()
    assert any(x['sha256']==digest for x in receipt['artifacts']);report['artifactSha256']=digest
    if a.bundle:
        for source in receipt['sources']:
            assert hashlib.sha256((project/source['path']).read_bytes()).hexdigest()==source['sha256'],source['path']
        for name in ('target-version.json','integration-source-binding.json'):
            if (project/name).is_file():shutil.copyfile(project/name,out/name)
with ExitStack() as locks:
    if a.identity_reset_user or a.pinned or a.pinned_base or a.deactivation_user or a.deactivation_base or a.read_status:
        account_lock=locks.enter_context(lock_path('ltb-matrix-test-account-'+account_name).open('a+'))
        flock(account_lock,LOCK_EX)
    if a.read_status:
        peer_lock=locks.enter_context(lock_path('ltb-matrix-test-account-bob').open('a+'))
        flock(peer_lock,LOCK_EX)
    device_lock=locks.enter_context(lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+'))
    flock(device_lock,LOCK_EX)
    installed=False
    added_ports=[]
    try:
        for port in ['18769','18770']:
            if a.serial+'    tcp:'+port+' tcp:'+port+'    [Reverse]' not in command('fport','ls'):
                command('rport','tcp:'+port,'tcp:'+port);added_ports.append(port)
        if a.bundle:
            assert bundle not in command('shell','bm','dump','-a'),'Use an unused integration package'
        else:
            report['reset']=command('uninstall',bundle)
        report['install']=command('install','-r',str(out/'subject.hap'));installed=True
        if a.oidc_redirect_check:
            command('shell','uitest','uiInput','keyEvent','2')
            report['oidcColdRoute']=open_unmatched_oidc_callback()
            wait('homeserver-next','oidc-cold-welcome',timeout=30)
            assert not any(row.get('id')=='signed-in-account' for row in dump('oidc-cold-session-check'))
            report['unmatchedOidcCannotCreateSession']=True
        else:start()
        tree=dump('initial')
        if any(r.get('id')=='logout' for r in tree):tap('logout','initial-logout')
        if a.native_sync_missing:
            verify_native_sync_unavailable();report['passed']=True;raise SystemExit(0)
        if a.native_sync_public:
            verify_public_native_sync_discovery();report['passed']=True;raise SystemExit(0)
        tap('homeserver-next','connect');wait('login-title','login-discovery');capture('discovery');tap('login-username','username',account_name)
        if not (a.pinned or a.pinned_base or a.deactivation_base or a.read_status):
            tap('login-password','wrong-password','incorrect-private-password');tap('login-submit','reject');wait('client-error','rejected');capture('rejected')
        account='@'+account_name+':127.0.0.1:18769'
        tap('login-password','password',password);tap('login-submit','sign-in');wait('rooms-title','authenticated');assert wait('signed-in-account','identity')[0]['text']==account;capture('authenticated')
        if a.oidc_redirect_check:
            report['oidcWarmRoute']=open_unmatched_oidc_callback()
            assert wait('signed-in-account','oidc-warm-session-check',timeout=30)[0]['text']==account
            report['unmatchedOidcCannotReplaceSession']=True
        start();wait('rooms-title','cold-restored');assert wait('signed-in-account','restored-identity')[0]['text']==account;report['coldRestartEncryptedSession']=True
        observer_token=api('/login',{'type':'m.login.password','identifier':{'type':'m.id.user','user':account_name},'password':password,'initial_device_display_name':'Private regression observer'})['access_token'];redactions.append(observer_token)
        if a.identity_reset_user:
            verify_identity_reset(account);report['passed']=True;raise SystemExit(0)
        if a.deactivation_user:
            verify_account_deactivation(account);report['passed']=True;raise SystemExit(0)
        if a.deactivation_base:
            verify_deactivation_base();report['passed']=True;raise SystemExit(0)
        if a.pinned_base:
            verify_pinned_base();report['passed']=True;raise SystemExit(0)
        if a.pinned:
            tap('settings-open','pinned-settings');tap('settings-pinned-events','enable-pinned-events')
            if a.pinned_actions:tap('settings-view-message-source','enable-pinned-view-source')
            start();wait('rooms-title','pinned-labs-cold-restart')
        tap('new-room','new-room');name='Native encrypted '+str(int(time.time()));topic='Private SDK room regression';tap('new-room-name','room-name',name);tap('new-room-topic','room-topic',topic);tap('create-room-submit','create-room');room=observe_room(name);report['roomId']=room
        deadline=time.monotonic()+120
        while time.monotonic()<deadline:
            tree=dump('created-room')
            if any(r.get('id')=='room-details-id' for r in tree):break
            if any(r.get('id')=='room-'+room for r in tree):tap('room-'+room,'open-created-room');break
            error=next((r.get('text') for r in tree if r.get('id')=='client-error'),None)
            if error:raise AssertionError(error)
            time.sleep(1)
        assert wait('room-details-id','created-id')[0]['text']==room;assert room_state(room,'m.room.encryption')['algorithm']=='m.megolm.v1.aes-sha2';assert room_state(room,'m.room.join_rules')['join_rule']=='invite';report['nativeEncryptedPrivateRoom']=True;capture('room-created')
        if a.read_status:
            verify_read_status(room,account,name);report['passed']=True;raise SystemExit(0)
        if not a.pinned:
            tap('room-name','rename',name+' renamed');tap('room-name-save','rename-save');wait('Room name updated','renamed');assert room_state(room,'m.room.name')['name']==name+' renamed'
            tap('room-topic','topic-edit','Updated native topic');tap('room-topic-save','topic-save');wait('Topic updated','topic-updated');assert room_state(room,'m.room.topic')['topic']=='Updated native topic';report['nativeRoomMetadata']=True
            tap('room-invite-user','invite-user','@bob:127.0.0.1:18769');tap('room-invite-submit','invite-submit');wait('Invitation sent','invited');assert room_state(room,'m.room.member','@bob:127.0.0.1:18769')['membership']=='invite';report['nativeInvitation']=True
        if a.timeline:
            message='Native encrypted message '+str(int(time.time()));reply='Android encrypted reply '+str(int(time.time()))
            if a.dual:
                (out/'handoff.json').write_text(json.dumps({'roomId':room,'roomName':name+' renamed','harmonyMessage':message,'androidMessage':reply}),encoding='utf8');deadline=time.monotonic()+180
                if a.handoff_out:
                    assert not a.handoff_out.exists();shutil.copyfile(out/'handoff.json',a.handoff_out)
                while time.monotonic()<deadline:
                    if room_state(room,'m.room.member','@bob:127.0.0.1:18769')['membership']=='join':break
                    time.sleep(2)
                assert room_state(room,'m.room.member','@bob:127.0.0.1:18769')['membership']=='join','Android did not accept invitation';report['androidJoined']=True
            if a.pinned:
                open_empty_pinned(name)
                tap('pinned-back','return-from-empty-pinned')
                wait('room-details-title','pinned-back-to-room-details')
                tap('room-conversation','open-conversation-after-pinned-back')
            else:tap('room-conversation','open-conversation')
            wait('timeline-title','timeline-open');tap('message-input','compose-message',message);tap('message-send','send-message');wait(message,'sent-message');capture('timeline-sent')
            deadline=time.monotonic()+60;encrypted=[]
            while time.monotonic()<deadline:
                events=api('/rooms/'+urllib.parse.quote(room,safe='')+'/messages?dir=b&limit=20')['chunk'];encrypted=[event for event in events if event['type']=='m.room.encrypted']
                if encrypted:break
                time.sleep(1)
            assert encrypted,'No encrypted message reached the real server';assert all(message not in json.dumps(event) for event in events),'Plaintext leaked to room events';report['nativeEncryptedSend']=True;report['encryptedEventIds']=[event['event_id'] for event in encrypted]
            if a.pinned:
                assert len(encrypted)==1,'A clean pinned regression room must contain exactly one encrypted message'
                verify_pinned_message(room,name,message,encrypted[0]['event_id'])
                if a.pinned_permissions:verify_read_only_pins(room,account,message,encrypted[0]['event_id'])
                if a.pinned_actions:verify_pinned_actions(room,name,message,encrypted[0]['event_id'])
                tap('timeline-details','pinned-close-conversation')
                tap('room-leave','pinned-leave-room');tap('Leave','pinned-confirm-leave')
                wait('rooms-title','pinned-left-room');assert room not in api('/joined_rooms')['joined_rooms']
                tap('logout','pinned-logout');wait('homeserver-next','pinned-logged-out')
                report['nativeLeave']=True;report['passed']=True;raise SystemExit(0)
            if a.dual:
                wait(reply,'decrypted-android-reply',240);capture('received-android-reply');report['harmonyDecryptedAndroidReply']=True
            if a.reaction:
                row=message_row(message,'reaction-target');tap('message-actions-'+row,'reaction-menu');tap('React 👍','react');wait('👍 1','reaction-visible');report['nativeReaction']=True
            if a.actions:
                if a.dual:
                    deadline=time.monotonic()+180
                    while not (out/'android-ready.json').exists():
                        assert time.monotonic()<deadline,'Android cold-decryption check did not complete';time.sleep(1)
                row=message_row(message,'edit-target');tap('message-actions-'+row,'message-menu');tap('Edit','edit-menu');message+=' edited';tap('message-input','edit-message',message);tap('message-send','save-edit');row=message_row(message,'edited-message');wait('message-edited-'+row,'edited-label');report['nativeMessageEdit']=True
                tap('message-actions-'+row,'reaction-menu');tap('React 👍','react');wait('👍 1','reaction-visible');report['nativeReaction']=True
                tap('message-actions-'+row,'reply-menu');tap('Reply','reply-action');thread_reply='Native contextual reply '+str(int(time.time()));tap('message-input','reply-compose',thread_reply);tap('message-send','reply-send');reply_row=message_row(thread_reply,'reply-rendered');report['nativeContextualReply']=True;capture('message-actions')
                tap('message-actions-'+reply_row,'remove-menu');tap('Remove message','remove-action');tap('Remove','confirm-remove');deadline=time.monotonic()+60
                while time.monotonic()<deadline:
                    if not any(r.get('id','').startswith('message-body-') and r.get('text')==thread_reply for r in dump('removed-message')):break
                    time.sleep(1)
                assert not any(r.get('id','').startswith('message-body-') and r.get('text')==thread_reply for r in dump('redacted-final'))
                events=api('/rooms/'+urllib.parse.quote(room,safe='')+'/messages?dir=b&limit=40')['chunk'];assert any(e['type']=='m.reaction' and e.get('content',{}).get('m.relates_to',{}).get('key')=='👍' for e in events);assert any(e['type']=='m.room.redaction' for e in events);report['nativeRedactionAndServerEvents']=True
            tap('timeline-details','close-conversation');tap('room-conversation','reopen-conversation');wait(message,'timeline-reopened');tap('timeline-older','paginate');wait(message,'after-pagination');report['nativeTimelineReopen']=True
            start();wait('rooms-title','timeline-cold-start');tap('rooms-search','find-cold-room',name);tap('room-'+room,'cold-open-room');tap('room-conversation','cold-open-conversation');wait(message,'cold-decrypted-message');capture('timeline-cold');report['coldRestartDecryption']=True
            if a.reaction:
                wait('👍 1','cold-reaction');report['coldRestartReactionCount']=True
            tap('timeline-details','back-to-details')
        if a.actions:
            bob='@bob:127.0.0.1:18769';tap('room-members','members-open');wait('members-title','members-loaded');assert wait('member-state-'+bob,'member-joined')[0]['text']=='Joined';capture('members')
            tap('member-kick-'+bob,'kick-bob');tap('Remove','confirm-kick');wait('Remove completed','kicked');assert room_state(room,'m.room.member',bob)['membership']=='leave';report['nativeMemberKick']=True
            tap('member-ban-'+bob,'ban-bob');tap('Ban','confirm-ban');wait('Ban completed','banned');assert room_state(room,'m.room.member',bob)['membership']=='ban';wait('Banned','member-ban-synchronized');assert wait('member-state-'+bob,'member-banned')[0]['text']=='Banned';report['nativeMemberBan']=True
            tap('member-unban-'+bob,'unban-bob');tap('Unban','confirm-unban');wait('Unban completed','unbanned');assert room_state(room,'m.room.member',bob)['membership']=='leave';report['nativeMemberUnban']=True
            tap('members-back','members-close');tap('room-invite-user','reinvite-bob',bob);tap('room-invite-submit','reinvite-submit');wait('Invitation sent','reinvited');assert room_state(room,'m.room.member',bob)['membership']=='invite'
        if not a.keep_room:
            tap('room-leave','leave-room');tap('Leave','confirm-leave');wait('rooms-title','left');assert room not in api('/joined_rooms')['joined_rooms'];report['nativeLeave']=True
        else:
            report['retainedPrivateRoomForDualRegression']=room;tap('room-details-back','back-to-chats')
        tap('logout','logout');wait('homeserver-next','logged-out');start();wait('login-title','logout-restart');assert not any(r.get('id')=='signed-in-account' for r in dump('anonymous-restart'));report['logoutPersisted']=True
        bob_password=(ROOT/'_sources/integration-services/private/matrix-bob-password.txt').read_text().strip();redactions.append(bob_password)
        tap('login-username','switch-username','bob');tap('login-password','switch-password',bob_password);tap('login-submit','switch-sign-in');wait('rooms-title','switch-authenticated');assert wait('signed-in-account','switch-identity')[0]['text']=='@bob:127.0.0.1:18769'
        start();wait('rooms-title','switch-cold-restored');assert wait('signed-in-account','switch-restored-identity')[0]['text']=='@bob:127.0.0.1:18769';report['crossAccountColdSession']=True;capture('switched-account')
        if a.actions and a.keep_room:
            tap('rooms-search','switch-find-room',name);tap('room-'+room,'switch-open-invitation');tap('room-accept','switch-accept');wait('rooms-title','switch-joined');assert room_state(room,'m.room.member','@bob:127.0.0.1:18769')['membership']=='join';report['nativeInvitationAccept']=True
            tap('room-'+room,'switch-open-joined');tap('room-members','switch-members');wait('members-title','switch-members-loaded');tree=dump('member-permissions');assert not any(r.get('id','').startswith(('member-kick-','member-ban-','member-unban-')) for r in tree);report['memberPermissionControls']=True;capture('member-permissions');tap('members-back','switch-members-close');tap('room-details-back','switch-back-to-chats')
        tap('logout','switch-logout');wait('homeserver-next','switch-logged-out');start();wait('login-title','switch-logout-restart');assert not any(r.get('id')=='signed-in-account' for r in dump('switch-anonymous-restart'));report['secondAccountLogoutPersisted']=True;report['passed']=True
    except Exception as error:
        report['error']=safe(str(error))
        try:dump('failure');capture('failure')
        except Exception:pass
        raise
    finally:
        if observer_token:
            if (a.pinned or a.pinned_base or a.read_status) and report.get('roomId') and not report.get('nativeLeave'):
                try:
                    room_path=urllib.parse.quote(report['roomId'],safe='')
                    api('/rooms/'+room_path+'/leave',{})
                    report['fixtureRoomLeftInCleanup']=report['roomId'] not in api('/joined_rooms')['joined_rooms']
                except Exception as error:report['fixtureRoomCleanupError']=safe(str(error))
            try:api('/logout',{})
            except Exception:pass
        try:
            if installed:
                command('shell','aa','force-stop',bundle)
                if a.bundle:
                    report['uninstall']=command('uninstall',bundle)
            if a.bundle:
                for port in added_ports:command('fport','rm','tcp:'+port,'tcp:'+port)
        except Exception as error:
            report['passed']=False;report['cleanupError']=safe(str(error));raise
        finally:(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
