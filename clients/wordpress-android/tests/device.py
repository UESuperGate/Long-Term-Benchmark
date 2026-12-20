"""Native WordPress UI regression against a real private WordPress site."""
import argparse,hashlib,json,pathlib,re,secrets,shlex,shutil,struct,subprocess,sys,time,zlib
from contextlib import nullcontext
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
def png_rgba(width,height):
    raw=bytearray((width*4+1)*height)
    for y in range(height):
        raw[y*(width*4+1)]=0
        for x in range(width):
            i=y*(width*4+1)+1+x*4;raw[i]=x%256;raw[i+1]=y%256;raw[i+2]=128;raw[i+3]=255
    def chunk(tag,data):
        return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data)&0xffffffff)
    ihdr=struct.pack('>IIBBBBB',width,height,8,6,0,0,0)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',ihdr)+chunk(b'IDAT',zlib.compress(bytes(raw),9))+chunk(b'IEND',b'')

from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX,flock,lock_path
from media_fixtures import image_block_fixture, upload_pdf, verified_image_block
from password_staging import HostPasswordStage, DevicePasswordStage
p=argparse.ArgumentParser();p.add_argument('--project',type=pathlib.Path,required=True);p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');p.add_argument('--local-draft',action='store_true');p.add_argument('--conflict',action='store_true');p.add_argument('--comments',action='store_true');p.add_argument('--blocks',action='store_true');p.add_argument('--editor-only',action='store_true');p.add_argument('--media',action='store_true');p.add_argument('--classic',action='store_true');p.add_argument('--classic-background',action='store_true');p.add_argument('--auth-rest',action='store_true');p.add_argument('--background-upload',action='store_true');p.add_argument('--media-variants',action='store_true');p.add_argument('--jetpack-status', action='store_true');p.add_argument('--jetpack-connected', action='store_true');p.add_argument('--jetpack-baseline', action='store_true');p.add_argument('--bundle',default='org.wordpress.harmony.baseline')
p.add_argument('--retry-discovery-500', action='store_true', help='Establish canonical-domain login setup with at most two real UI retries after discovery HTTP 500; preserve diagnostics')
p.add_argument('--server-diagnostics', action='store_true', help='Temporarily observe only server fatal-response status/file/line, without request bodies or headers')
p.add_argument('--freeze-only', action='store_true', help='Validate and copy a frozen package without acquiring or operating a device')
p.add_argument('--frozen-package', action='store_true', help='Read-only freeze of an immutable completed candidate after full before/after source and package verification; never builds')
p.add_argument('--account-domain-directory', action='store_true', help='Verify the native domain list through the controlled account service')
p.add_argument('--domain-contract-directory', action='store_true', help='Execute exact directory contract inputs for cases 001/002/003/004/011')
p.add_argument('--domain-suggestions', action='store_true', help='Also verify the original domain suggestion and catalog request shapes')
p.add_argument('--domain-contract-details', action='store_true', help='Run canonical external-origin and other-domain details inputs')
p.add_argument('--domain-details', action='store_true', help='Verify same-domain WebView navigation and rejection of unsafe links')
p.add_argument('--domain-contract-purchase', action='store_true', help='Use canonical product 42, domain names and cart retry inputs')
p.add_argument('--domain-purchase', action='store_true', help='Verify controlled shopping cart retry and checkout cancel and completion')
p.add_argument('--explicit-domain-cancel', action='store_true', help='Verify a posted checkout cancellation returns directly to the directory')
p.add_argument('--legacy-domain-directory', action='store_true', help='Check the 23.6 directory and its inactive purchase entry')
p.add_argument('--media-metadata-only', action='store_true', help='Edit all image metadata and permanently delete the fixture')
p.add_argument('--image-block-only', action='store_true', help='Insert a library image into a draft using the visual editor')
p.add_argument('--draft-conflict-only', action='store_true', help='Exercise local draft recovery and concurrent edits on the private site')
p.add_argument('--missing-session-key', action='store_true', help='Verify fresh login and cold restore with an orphaned encrypted session')
p.add_argument('--image-block-alt', action='store_true', help='Verify that a saved image alternative text follows it into the block')
p.add_argument('--domain-refresh-gesture', action='store_true', help='Recover a domain-directory error with the native pull gesture')
restart=p.add_mutually_exclusive_group()
restart.add_argument('--restart-pending-uploads', action='store_true', help='Force-stop with a file still queued, then verify cold-start recovery')
restart.add_argument('--interrupt-active-upload', action='store_true', help='Force-stop during an upload held by the private site, then retry explicitly')
restart.add_argument('--foreground-file-upload', action='store_true', help='Upload picked documents without leaving the foreground')
p.add_argument('--pdf-upload-fixture', action='store_true', help='Pair the PNG with a PDF supported by both native file pickers')
selection=p.add_mutually_exclusive_group()
selection.add_argument('--native-multi-select', action='store_true', help='Require one system picker confirmation for multiple foreground files')
selection.add_argument('--staged-file-batch', action='store_true', help='Stage two system-picked documents before one app batch submission')
a=p.parse_args()
if a.freeze_only and not a.frozen_package:p.error('--freeze-only requires --frozen-package')
if a.retry_discovery_500 and not (a.server_diagnostics and (a.domain_contract_directory or a.domain_contract_details or a.domain_contract_purchase)):
    p.error('--retry-discovery-500 requires server diagnostics and one canonical domain group')
if a.image_block_alt and not a.image_block_only:
    p.error('--image-block-alt requires --image-block-only')
private_password_only = a.media_metadata_only or a.image_block_alt or a.explicit_domain_cancel
if (a.domain_contract_directory or a.domain_contract_details or a.domain_contract_purchase) and not a.account_domain_directory:
    p.error('Canonical domain checks require --account-domain-directory')
if sum([a.domain_contract_directory,a.domain_contract_details,a.domain_contract_purchase]) > 1:
    p.error('Run one isolated canonical domain group at a time')
if a.legacy_domain_directory and (a.domain_details or a.domain_contract_purchase):
    p.error('Legacy details use --domain-contract-details; purchase requires the 23.7 profile')
if a.domain_suggestions and not a.account_domain_directory:p.error('--domain-suggestions requires --account-domain-directory')
if a.domain_details and not a.account_domain_directory:p.error('--domain-details requires --account-domain-directory')
if a.domain_purchase and not a.account_domain_directory:p.error('--domain-purchase requires --account-domain-directory')
if a.explicit_domain_cancel and not a.domain_purchase:p.error('--explicit-domain-cancel requires --domain-purchase')
if a.legacy_domain_directory and (not a.account_domain_directory or a.domain_suggestions or a.domain_purchase):
    p.error('--legacy-domain-directory requires the separate 23.6 account directory profile')
if a.domain_refresh_gesture and (not a.account_domain_directory or a.legacy_domain_directory):
    p.error('--domain-refresh-gesture requires the 23.7 account directory profile')
if a.restart_pending_uploads and not a.background_upload:p.error('--restart-pending-uploads requires --background-upload')
if a.interrupt_active_upload and not a.background_upload:p.error('--interrupt-active-upload requires --background-upload')
if a.pdf_upload_fixture and not a.background_upload:p.error('--pdf-upload-fixture requires --background-upload')
if a.foreground_file_upload and not a.background_upload:p.error('--foreground-file-upload requires --background-upload for the shared media fixture')
if a.native_multi_select and not a.foreground_file_upload:p.error('--native-multi-select requires --foreground-file-upload')
if a.staged_file_batch and not a.foreground_file_upload:p.error('--staged-file-batch requires --foreground-file-upload')
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=a.project.resolve();bundle=a.bundle;binary=str(hdc_bin())
configured_bundle=re.search(r'"bundleName"\s*:\s*"([^"]+)"',(project/'AppScope/app.json5').read_text(encoding='utf8'))
if not configured_bundle or configured_bundle[1]!=bundle:p.error('--bundle must match the project package name')
if a.missing_session_key:
    entry=project/'entry/src/main/ets/entryability/EntryAbility.ets'
    fixture=pathlib.Path(__file__).with_name('fixtures')/'MissingSessionKeyEntryAbility.ets'
    if entry.read_bytes()!=fixture.read_bytes():p.error('--missing-session-key requires the isolated orphan-session EntryAbility')
password=(ROOT/'_sources/integration-services/private/wordpress-admin-password.txt').read_text().strip();redactions=[password]
report={'passed':False,'agentResult':False,'platform':'harmony','kind':'real-vendor-service-native-ui','steps':[],'uninstalled':False,'absenceVerified':False}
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
    deadline=time.monotonic()+timeout
    while time.monotonic()<deadline:
        tree=dump(name);found=[r for r in tree if (r.get('id')==value or r.get('text')==value) and r.get('visible')=='true' and r.get('enabled')!='false']
        if found:return found
        target=next((r for r in tree if r.get('id')==value or r.get('text')==value),None);scroll=next((r for r in tree if r.get('type')=='Scroll' and r.get('visible')=='true'),None)
        if target and scroll:
            bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))));original=list(map(int,re.findall(r'-?\d+',target.get('origBounds',''))))
            if len(bounds)==4 and len(original)==4:
                x1,y1,x2,y2=bounds;up=original[1]>=y1;command('shell','uitest','uiInput','swipe',str(x1+12),str(y2-120 if up else y1+120),str(x1+12),str(y1+120 if up else y2-120),'600')
        elif scroll and not target and (value.startswith(('comment-','media-')) or value in ['save-draft','publish-post','insert-media','logout']):
            bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))))
            if len(bounds)==4:
                x1,y1,x2,y2=bounds;command('shell','uitest','uiInput','swipe',str(x1+12),str(y2-120),str(x1+12),str(y1+120),'600')
        time.sleep(.7)
    raise AssertionError('Timed out: '+value)
def wait_login_outcome(name,timeout=90):
    deadline=time.monotonic()+timeout
    last_error=''
    stable_errors=0
    while time.monotonic()<deadline:
        tree=dump(name)
        if any(n.get('id')=='posts' and n.get('visible')=='true' and n.get('enabled')!='false' for n in tree):
            return ''
        error=next((n.get('text','') for n in tree if n.get('id')=='error' and n.get('visible')=='true'), '')
        ready=any(n.get('id')=='login' and n.get('visible')=='true' and n.get('enabled')!='false' for n in tree)
        if error and ready:
            stable_errors=stable_errors+1 if error==last_error else 1
            last_error=error
            if stable_errors>=2:return error
        else:
            stable_errors=0
        time.sleep(.5)
    raise AssertionError('Timed out waiting for native login outcome')

def tap(value,name,text=None, *, web_link=False):
    found=wait(value,name+'-before')
    if web_link:
        found=[row for row in found if row.get('type')=='link' and row.get('clickable')=='true']
    if len(found)>1:
        def dialogs(node):
            if node.get('attributes',{}).get('type')=='AlertDialog':yield node
            for child in node.get('children',[]):yield from dialogs(child)
        dialog=list(dialogs(json.loads((out/(name+'-before.json')).read_text(encoding='utf8'))))
        if len(dialog)==1:found=[r for r in rows(dialog[0]) if r.get('text')==value and r.get('visible')=='true']
    assert len(found)==1,(value,len(found));r=found[0];x1,y1,x2,y2=map(int,re.findall(r'-?\d+',r['bounds']));assert x2>x1 and y2>y1
    command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2))
    if text is not None:
        command('shell','uitest','uiInput','keyEvent','2072','2017');command('shell','uitest','uiInput','keyEvent','2055')
        # Deliver punctuation in ordered native input events; bulk uiInput text can reorder angle brackets.
        for chunk in (re.split(r'([<>])',text) if '<' in text or '>' in text else [text]):
            if chunk in ['<','>']:command('shell','uitest','uiInput','keyEvent','2047','2043' if chunk=='<' else '2044')
            elif chunk:command('shell','uitest','uiInput','text',chunk)
            time.sleep(.12)
        time.sleep(.5)
        keyboard=dump(name+'-keyboard')
        if any(item.get('id')=='KeyboardCanvas' and item.get('visible')=='true' for item in keyboard):
            command('shell','uitest','uiInput','keyEvent','2');time.sleep(.5);keyboard=[]
        for item in keyboard:
            if item.get('type')=='Scroll':
                bounds=list(map(int,re.findall(r'-?\d+',item.get('bounds',''))));original=list(map(int,re.findall(r'-?\d+',item.get('origBounds',''))))
                if len(bounds)==4 and len(original)==4 and original[3]-bounds[3]>300:command('shell','uitest','uiInput','keyEvent','2');break
    report['steps'].append({'name':name,'id':value,'bounds':r['bounds'],'realUi':True,'input':text is not None});time.sleep(.5)
def capture(name):
    command('shell','uitest','screenCap','-p','/data/local/tmp/wordpress-client.png');command('file','recv','/data/local/tmp/wordpress-client.png',str(out/(name+'.png')))
def start():
    command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');deadline=time.monotonic()+90
    while time.monotonic()<deadline:
        time.sleep(1);tree=dump('startup-ready')
        if not any(r.get('type') in ['Progress','LoadingProgress'] and r.get('visible')=='true' for r in tree) and any(r.get('id') in ['posts','login'] and r.get('enabled')!='false' for r in tree):return
    raise AssertionError('Client startup did not settle')

def choose_document_rows(names, entry_id='queue-media-upload', require_single_picker=False):
    names=list(names)
    def choose(labels,name):
        deadline=time.monotonic()+30
        while time.monotonic()<deadline:
            match=next((row for row in dump(name) if row.get('text') in labels and row.get('visible')=='true'
                        and row.get('enabled')!='false'),None)
            if match:
                tap(match['text'],name+'-tap')
                return match['text']
            time.sleep(.6)
        raise AssertionError('Could not find picker control: '+str(labels))
    def open_downloads(suffix):
        internal=('我的手机','My phone','Internal storage')
        downloads=('下载','Download','Downloads')
        choose(('浏览','Browse'),'picker-browse-'+suffix)
        if choose((*internal,*downloads),'picker-storage-'+suffix) in internal:
            choose(downloads,'picker-downloads-'+suffix)
    def back_in_client(tag):
        return any(row.get('id')==entry_id and row.get('enabled')=='true' and row.get('visible')=='true'
                   for row in dump(tag))
    open_downloads('0')
    if require_single_picker:
        first=names.pop(0)
        row=wait(first,'picker-first-file-long-press')[0]
        x1,y1,x2,y2=map(int,re.findall(r'-?\d+',row['bounds']))
        assert x2>x1 and y2>y1
        command('shell','uitest','uiInput','longClick',str((x1+x2)//2),str((y1+y2)//2))
        report['steps'].append({'name':'picker-enter-multi-select','bounds':row['bounds'],'realUi':True})
        assert not back_in_client('picker-multi-select-opened'), 'The picker returned after the first file'
    for index,name in enumerate(names):
        choose((name,),f'picker-selected-{index}')
        if index+1<len(names) and back_in_client(f'picker-after-select-{index}'):
            assert not require_single_picker, 'The picker returned before the full selection'
            tap(entry_id,f'picker-add-another-{index}')
            open_downloads(str(index+1))
    deadline=time.monotonic()+45
    while time.monotonic()<deadline:
        tree=dump('after-last-document')
        if any(row.get('id')==entry_id and row.get('enabled')=='true' and row.get('visible')=='true' for row in tree):
            assert not require_single_picker, 'The picker returned without confirming a multi-file selection'
            return
        done=next((row.get('text') for row in tree if row.get('text') in ('完成','Done')
                   and row.get('visible')=='true' and row.get('enabled')!='false'),None)
        if done:
            tap(done,'picker-confirm')
            return
        time.sleep(.5)
    raise AssertionError('The document picker did not return to the media browser')

def verify_interrupted_upload(files_dir, name, payload, rpc, site, cleanup_ids):
    from base64 import b64decode
    from pathlib import PurePosixPath
    from urllib.parse import unquote, urlsplit
    from upload_interruption_fixture import hold_first_upload, wait_for_upload_request

    def read_row():
        state=json.loads(command('shell','cat',files_dir+'/upload-queue.json'))
        rows=[row for row in state['uploads'] if row['name']==name]
        assert len(rows)==1
        return rows[0]

    def matching_media():
        items=rpc.wp.getMediaLibrary(site,'MigrationAdmin',password,{'number':100})
        return [str(item['attachment_id']) for item in items
                if PurePosixPath(unquote(urlsplit(item['link']).path)).name==name]

    result=report['activeUploadInterruption']={}
    assert not matching_media()
    site_root=ROOT/'_sources/integration-services/wordpress-7.2'
    with hold_first_upload(site_root,out,name,payload) as marker:
        tap('queue-media-upload','background-upload-queue');choose_document_rows([name])
        wait('Upload queued','interrupted-upload-queued')
        command('shell','uitest','uiInput','keyEvent','1')
        result['backgroundedBeforeForceStop']=True
        wait_for_upload_request(marker)
        row=read_row()
        assert row['status']=='uploading' and b64decode(row['base64'],validate=True)==payload
        result['beforeForceStop']={'status':row['status'],'serverReachedBeforeCommit':True,'filename':name}
        stopped=command('shell','aa','force-stop',bundle)
        assert 'success' in stopped.lower(), stopped
        result['forceStopSucceeded']=True
    result['fixturePluginRemoved']=True
    start();tap('media','interrupted-upload-media')
    failed=read_row()
    assert failed['id']==row['id'] and failed['status']=='failed' and not failed['mediaId']
    assert 'Upload stopped before confirmation' in failed['error']
    assert b64decode(failed['base64'],validate=True)==payload
    cleanup_ids.extend(matching_media())
    assert not cleanup_ids, 'Interrupted upload unexpectedly committed before retry'
    result['afterRestart']={'status':failed['status'],'payloadPreserved':True,'serverMediaCount':0}
    tap('retry-media-uploads','retry-interrupted-upload');tap('Retry uploads','confirm-interrupted-upload-retry')
    result['explicitRetryConfirmed']=True
    return matching_media
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
shutil.copyfile(pathlib.Path(__file__).with_name('password_staging.py'),out/'password_staging.py')
try:
    freeze_context=nullcontext(None) if a.frozen_package else lock_path('long-term-benchmark-full-build.lock').open('a+')
    with freeze_context as lock:
        if lock is not None:flock(lock,LOCK_EX)
        receipt_before=(project/'.benchmark-build-receipt.json').read_bytes()
        expected_receipt=json.loads(receipt_before)
        assert expected_receipt['passed']
        package_before=hashlib.sha256((project/'entry/build/default/outputs/default/entry-default-unsigned.hap').read_bytes()).hexdigest()
        if a.frozen_package:
            from build_runtime_arkts import source_manifest
            source_before=source_manifest(project)
            assert source_before==expected_receipt['sources'], 'Immutable candidate input manifest differs from completed build'
        shutil.copyfile(project/'entry/build/default/outputs/default/entry-default-unsigned.hap',out/'subject.hap');(out/'build-receipt.json').write_bytes(receipt_before)
        digest=hashlib.sha256((out/'subject.hap').read_bytes()).hexdigest();assert any(x['sha256']==digest for x in json.loads((out/'build-receipt.json').read_text())['artifacts']);report['artifactSha256']=digest
        receipt = json.loads((out/'build-receipt.json').read_bytes())
        for source in receipt['sources']:
            assert hashlib.sha256((project/source['path']).read_bytes()).hexdigest() == source['sha256'], source['path']
        if a.account_domain_directory:
            binding=project/'account-domains-profile-binding.json'
            profile=json.loads(binding.read_bytes())
            assert hashlib.sha256((project/profile['changedFile']).read_bytes()).hexdigest()==profile['integrationSha256']
            profile_source=(project/profile['changedFile']).read_text(encoding='utf8')
            legacy_profile=re.search(r'LEGACY_ACCOUNT_DOMAIN_DIRECTORY:\s*boolean\s*=\s*(true|false)',profile_source)
            assert legacy_profile and (legacy_profile[1]=='true')==a.legacy_domain_directory, 'Requested role differs from the frozen domain behavior profile'
            report['domainBehaviorProfile']='23.6-base' if a.legacy_domain_directory else '23.7-final'
            shutil.copyfile(binding,out/binding.name)
            for name in ('domain_directory_fixture.py','domain_directory_fixture.php'):
                shutil.copyfile(pathlib.Path(__file__).with_name(name),out/name)
        if a.jetpack_connected:
            binding = project/'jetpack-profile-binding.json'
            profile = json.loads(binding.read_bytes())
            assert hashlib.sha256((project/profile['changedFile']).read_bytes()).hexdigest() == profile['integrationSha256']
            shutil.copyfile(binding,out/'jetpack-profile-binding.json')
        assert hashlib.sha256((project/'entry/build/default/outputs/default/entry-default-unsigned.hap').read_bytes()).hexdigest()==package_before==digest, 'Candidate package changed during freeze'
        assert (project/'.benchmark-build-receipt.json').read_bytes()==receipt_before, 'Candidate receipt changed during freeze'
        if a.frozen_package:
            assert source_manifest(project)==source_before, 'Candidate input manifest changed during freeze'
            report['frozenPackage']={'readOnly':True,'buildBypass':False,'immutableCandidate':str(project),'sourceCount':len(source_before),'manifestSha256':hashlib.sha256(json.dumps(source_before,sort_keys=True).encode()).hexdigest(),'beforeAfterVerified':True}
        report['packageFrozenBeforeDeviceLease']=True
except BaseException as error:
    report['preflightError']=str(error)
    report['deviceOperationsStarted']=False
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    raise
if a.freeze_only:
    report.update(passed=True,kind='immutable-package-freeze-only',deviceOperationsStarted=False,platform='host',targetPlatform='harmony',nativeClientRegression=False)
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    raise SystemExit(0)
report['deviceOperationsStarted']=False
report['phase']='waiting-for-device-lease'
(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
device_lock=None
try:
    device_lock=lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+')
    flock(device_lock,LOCK_EX)
except BaseException as error:
    if device_lock is not None:device_lock.close()
    report['preflightError']='Device lease: '+str(error)
    report['phase']='device-lease-failed'
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    raise
with device_lock as lock:
    report['phase']='device-regression'
    report['deviceOperationsStarted']=True
    (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    installed=False
    isolated_run=(a.background_upload or a.account_domain_directory or a.media_metadata_only
                  or a.image_block_only or a.draft_conflict_only or a.missing_session_key)
    server_observer=None
    picked_device_files=[]
    upload_fixture_payloads={}
    uploaded_media_ids=[]
    upload_server=None
    conflict_fixture=None
    device_password_stage=None
    host_password_stage=None
    private_password_stage=None
    try:
        mappings=command('fport','ls');report['portMapping']=mappings if a.serial+'    tcp:18767 tcp:18767    [Reverse]' in mappings else command('rport','tcp:18767','tcp:18767')
        if isolated_run and bundle in command('shell','bm','dump','-a'):
            raise RuntimeError('The regression requires an unused WordPress test package name')
        if a.server_diagnostics:
            from wordpress_error_observer import WordPressErrorObserver
            server_observer=WordPressErrorObserver(ROOT/'_sources/integration-services/wordpress-7.2',out)
            report['serverDiagnosticObserver']={'scope':'Status, method, path and fatal file/line only; no bodies/headers/credentials',
                'sourceSha256':server_observer.digest,'behaviorModified':False}
        report['install']=command('install','-r',str(out/'subject.hap'))
        assert 'install bundle successfully' in report['install'], 'Native package installation failed; see install output'
        installed=True
        app_password=ROOT/'_sources/integration-services/private/wordpress-app-password.txt'
        xmlrpc_only=a.image_block_only or a.draft_conflict_only or a.missing_session_key
        if app_password.is_file() and not private_password_only and not xmlrpc_only:
            # Shell cannot write the app sandbox; stage tmp plus a host uploads file the app can HTTP-fetch.
            device_password_stage=DevicePasswordStage(command,app_password)
            device_password_stage.stage();report['applicationPasswordProvisioned']=True
            uploads=ROOT/'_sources/integration-services/wordpress-7.2/wp-content/uploads'
            uploads.mkdir(parents=True,exist_ok=True)
            host_password_stage=HostPasswordStage(app_password,uploads/'ltb-application-password.txt')
            host_password_stage.stage();report['applicationPasswordHostStaged']=True
        start()
        if a.missing_session_key:
            pid=command('shell','pidof',bundle).split()[0]
            logs=command('shell','hilog','-x')
            assert any(re.search(r'\s'+re.escape(pid)+r'\s',line) and 'LTBWordPressKey' in line and 'Orphan session fixture staged' in line
                       for line in logs.splitlines()), 'The isolated app did not seed the orphan session file'
            wait('login','missing-key-login')
            assert not any(row.get('id')=='error' for row in dump('missing-key-ready')), 'Orphan session raised a startup error'
            report['missingSessionKeyReturnedToLogin']=True
        if private_password_only:
            assert app_password.is_file(), 'This isolated REST regression requires an application password'
            files_dir='/data/app/el2/100/base/'+bundle+'/haps/entry/files'
            temporary='/data/local/tmp/ltb-wp-media-'+secrets.token_hex(6)
            private_password_stage=DevicePasswordStage(command,app_password,temporary)
            try:
                private_password_stage.stage()
                # Only this run's newly created temporary input may change permissions.
                if private_password_stage.created:command('shell','chmod','600',temporary)
                destination=files_dir+'/wordpress-application-password.txt'
                command('shell','cp',temporary,destination)
                command('shell','chmod','644',destination)
                assert command('shell','sha256sum',destination).split()[0]==private_password_stage.digest, 'Application private credential input did not verify'
            finally:
                report['privateApplicationPasswordStaging']=private_password_stage.close()
            report['applicationPasswordInFilesDir']=True
        elif app_password.is_file() and not xmlrpc_only:
            files_dir='/data/app/el2/100/base/'+bundle+'/haps/entry/files'
            try:
                destination=files_dir+'/wordpress-application-password.txt'
                command('shell','cp','/data/local/tmp/wordpress-application-password.txt',destination)
                command('shell','chmod','644',destination)
                assert command('shell','sha256sum',destination).split()[0]==device_password_stage.digest, 'Application private credential input did not verify'
                report['applicationPasswordInFilesDir']=True
            except Exception as error:
                report['applicationPasswordInFilesDir']=False;report['applicationPasswordFilesDirError']=safe(str(error))[:240]
        tree=dump('launch')
        if a.editor_only and any(r.get('id')=='posts' for r in tree):report['reusedPrivateTestSession']=True
        else:
            if any(r.get('id')=='logout' for r in tree):tap('logout','initial-logout')
            tap('site-address','site-address','http://127.0.0.1:18767/blog');tap('username','username','MigrationAdmin')
            if not (a.domain_contract_directory or a.domain_contract_details or a.domain_contract_purchase):
                tap('password','wrong-password','wrong-private-password');tap('login','reject');wait('error','rejected');capture('rejected')
            else:
                report['loginSetup']='Valid private credentials through native UI; redundant invalid-password preflight belongs to separate authentication regression'
            tap('password','password',password);tap('login','login-submit')
            if a.domain_contract_directory or a.domain_contract_details or a.domain_contract_purchase:
                for attempt in range(3 if a.retry_discovery_500 else 1):
                    login_error=wait_login_outcome('native-login-outcome-'+str(attempt+1))
                    if not login_error:break
                    if a.retry_discovery_500 and 'Site discovery failed: HTTP 500' in login_error and attempt<2:
                        capture('setup-discovery-http500-'+str(attempt+1))
                        report.setdefault('setupLoginRecoveries',[]).append({'attempt':attempt+1,'errorCategory':'discovery-http-500',
                            'action':'Retry the existing native login button; no state or credentials are injected'})
                        tap('login','retry-native-login-setup-'+str(attempt+1))
                    else:raise AssertionError('Native login setup failed: '+safe(login_error))
            else:
                wait('posts','dashboard',timeout=90)
            capture('dashboard')
        start();wait('posts','restored',timeout=90);report['coldRestartSession']=True
        if a.missing_session_key:
            report['replacementSessionRestored']=True
            tap('logout','missing-key-logout');wait('login','missing-key-logged-out')
            start();wait('login','missing-key-anonymous-restart')
            report['logoutPersisted']=True
            report['passed']=True
            raise SystemExit(0)
        if a.draft_conflict_only:
            import xmlrpc.client
            rpc=xmlrpc.client.ServerProxy('http://127.0.0.1:18767/blog/xmlrpc.php')
            user='MigrationAdmin'
            site=rpc.wp.getUsersBlogs(user,password)[0]['blogid']
            title='Draft conflict fixture '+secrets.token_hex(5)
            post_id=str(rpc.wp.newPost(site,user,password,{'post_type':'post','post_status':'draft','post_title':title,'post_content':'Initial text'}))
            conflict_fixture=(rpc,site,user,post_id)
            open_id='edit-post-'+post_id
            local='Local draft restored after process restart.'
            tap('posts','open-posts');tap(open_id,'edit-fixture');tap('post-content','edit-local',local)
            tap('page-back','leave-editor');tap('Save and leave','flush-draft')
            start();wait('posts','cold-restart');tap('posts','reopen-posts');tap(open_id,'reopen-fixture');tap('Restore draft','restore-draft')
            assert wait('post-content','restored-content')[0]['text']==local
            assert rpc.wp.getPost(site,user,password,post_id)['post_content']=='Initial text'
            report['localDraftColdRestart']=True
            assert rpc.wp.editPost(site,user,password,post_id,{'post_content':'First site revision'})
            tap('save-draft','submit-first');wait('post-conflict','first-conflict')
            assert wait('conflict-site-content','first-site-version')[0]['text']=='First site revision'
            assert wait('conflict-local-content','first-local-version')[0]['text']==local
            report['conflictPreventedOverwrite']=True
            tap('conflict-keep-local','choose-local')
            assert rpc.wp.editPost(site,user,password,post_id,{'post_content':'Second site revision'})
            tap('Replace site version','confirm-stale-local-choice')
            wait('Second site revision','second-conflict')
            assert rpc.wp.getPost(site,user,password,post_id)['post_content']=='Second site revision'
            report['interveningSiteEditPreserved']=True
            tap('conflict-keep-local','choose-local-again');tap('Replace site version','confirm-current-local-choice');wait(title,'verify-post-saved')
            assert rpc.wp.getPost(site,user,password,post_id)['post_content']==local
            report['conflictExplicitLocalResolution']=True
            tap(open_id,'edit-again');tap('post-content','edit-to-discard','Discard this local edit')
            assert rpc.wp.editPost(site,user,password,post_id,{'post_content':'Site text shown in prompt'})
            tap('save-draft','submit-second');wait('post-conflict','review-site-conflict');tap('conflict-use-site','choose-site')
            latest='Latest site text after confirmation opened'
            assert rpc.wp.editPost(site,user,password,post_id,{'post_content':latest})
            tap('Use site version','confirm-site-choice')
            assert wait('post-content','latest-site-content')[0]['text']==latest
            assert rpc.wp.getPost(site,user,password,post_id)['post_content']==latest
            report['conflictSiteResolution']=True
            report['passed']=True
            raise SystemExit(0)
        if a.domain_contract_directory:
            assert a.account_domain_directory
            from domain_directory_fixture import domain_directory_fixture
            contract=json.loads((ROOT/'benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json').read_text())
            report['kind']='controlled-service-native-contract-subset'
            report['formalFourWayPassed']=False
            report['contractSha256']=hashlib.sha256((ROOT/'benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json').read_bytes()).hexdigest()
            report['contractCases']=[]
            result=report['domainDirectoryFixture']={}
            with domain_directory_fixture(ROOT/'_sources/integration-services/wordpress-7.2',result) as fixture:
                def domain_rows(values):
                    return [{'domain':v['domain'],'site_slug':v['siteSlug'],'blog_name':v['blogName'],
                             'domain_status':{'status':v.get('status','')}} for v in values]
                def check(case, extra=None):
                    report['contractCases'].append({'caseId':case['caseId'],'passed':True,'platform':'harmony',
                        'role':'23.7-final','formalFourWayPassed':False,**(extra or {})})
                if a.legacy_domain_directory:
                    def base_gap(c, observed):
                        report['contractCases'].append({'caseId':c['caseId'],'expectedPolarity':'semantic_fail',
                            'observedPolarity':'semantic_fail','semanticGapObserved':True,'observation':observed,
                            'platform':'harmony','role':'23.6-base','formalFourWayPassed':False})
                    fixture.update(status=503,domains=[])
                    tap('account-domains','base-contract-003-error-open');wait('domain-directory-error','base-contract-003-error')
                    assert not any(n.get('id')=='domain-directory-retry' for n in dump('base-contract-003-no-retry-action'))
                    before=len(fixture['queries'])
                    fixture.update(status=200,domains=domain_rows(contract['cases'][2]['given']['accountDomainResponses'][1]['domains']))
                    wait('domain-directory-error','base-contract-003-cannot-dispatch-retry')
                    assert len(fixture['queries'])==before
                    base_gap(contract['cases'][2],'No production Retry action exists in 23.6; recovery cannot be dispatched despite the configured recovered.example response')
                    tap('page-back','base-contract-003-close')
                    fixture.update(status=503,domains=[])
                    tap('account-domains','base-contract-011-error-open');wait('domain-directory-error','base-contract-011-error')
                    assert not any(n.get('id')=='domain-directory-retry' for n in dump('base-contract-011-retry-absent'))
                    assert not fixture['suggestionQueries'] and not fixture['cartRequests']
                    base_gap(contract['cases'][10],'Error is rendered but the expected retry action is absent in 23.6')
                    tap('page-back','base-contract-011-close')
                    c=contract['cases'][0];fixture.update(status=200,domains=domain_rows(c['given']['accountDomainsResponse']['domains']))
                    tap('account-domains','base-contract-001-open');wait('domain-entry-alpha.example','base-contract-001-loaded')
                    tap('domain-directory-add','base-contract-001-add');wait('domain-entry-alpha.example','base-contract-001-inactive-add')
                    assert not fixture['suggestionQueries'] and not fixture['cartRequests']
                    base_gap(c,'Loaded Add retains directory instead of entering new domain search');tap('page-back','base-contract-001-close')
                    c=contract['cases'][3];fixture['domains']=domain_rows(c['given']['loadedDomains'])
                    tap('account-domains','base-contract-004-open');wait('domain-entry-beta.example','base-contract-004-loaded')
                    tap('domain-directory-filter','base-contract-004-STUDIO','STUDIO');wait('domain-directory-no-match','base-contract-004-blog-name-unmatched')
                    base_gap(c,'STUDIO does not match blogName Studio North in 23.6');tap('page-back','base-contract-004-close')
                    c=contract['cases'][1];fixture['domains']=[]
                    tap('account-domains','base-contract-002-open');wait('domain-directory-empty','base-contract-002-empty')
                    tap('domain-directory-add','base-contract-002-find');wait('domain-directory-empty','base-contract-002-inactive-find')
                    assert not fixture['suggestionQueries'] and not fixture['cartRequests']
                    base_gap(c,'Empty Find retains directory instead of entering new domain search');tap('page-back','base-contract-002-close')
                else:
                    # Error add is absent/disabled, so no synthetic click is injected.
                    c=contract['cases'][10]
                    tap('account-domains','contract-011-open-error')
                    wait('domain-directory-retry','contract-011-error')
                    assert not any(n.get('id')=='domain-directory-add' and n.get('enabled')=='true' for n in dump('contract-011-add-blocked'))
                    assert len(fixture['queries'])==1 and not fixture['suggestionQueries'] and not fixture['cartRequests']
                    check(c)
                    tap('page-back','contract-011-close')
                    c=contract['cases'][2]
                    tap('account-domains','contract-003-open-error');wait('domain-directory-retry','contract-003-error')
                    fixture.update(status=200,domains=domain_rows(c['given']['accountDomainResponses'][1]['domains']))
                    tap('domain-directory-retry','contract-003-retry');wait('domain-entry-recovered.example','contract-003-recovered')
                    assert not any(n.get('id')=='domain-directory-retry' for n in dump('contract-003-error-cleared'))
                    check(c,{'fetchCount':2})
                    tap('page-back','contract-003-close')
                    c=contract['cases'][0];fixture.update(status=200,domains=domain_rows(c['given']['accountDomainsResponse']['domains']))
                    before=len(fixture['queries']);tap('account-domains','contract-001-open')
                    wait('domain-entry-alpha.example','contract-001-alpha');wait('domain-entry-beta.example','contract-001-beta')
                    tap('domain-directory-add','contract-001-add');wait('domain-suggestion-query','contract-001-search')
                    assert len(fixture['queries'])==before+1 and not fixture['cartRequests']
                    check(c);tap('page-back','contract-001-return');tap('page-back','contract-001-close')
                    c=contract['cases'][3];fixture['domains']=domain_rows(c['given']['loadedDomains'])
                    tap('account-domains','contract-004-open');wait('domain-entry-beta.example','contract-004-loaded')
                    before=len(fixture['queries']);tap('domain-directory-filter','contract-004-STUDIO','STUDIO')
                    wait('domain-entry-alpha.example','contract-004-alpha')
                    assert not any(n.get('id')=='domain-entry-beta.example' for n in dump('contract-004-beta-hidden'))
                    tap('domain-directory-clear','contract-004-clear');wait('domain-entry-beta.example','contract-004-beta-restored')
                    assert len(fixture['queries'])==before
                    check(c);tap('page-back','contract-004-close')
                    c=contract['cases'][1];fixture['domains']=[]
                    tap('account-domains','contract-002-open');wait('domain-directory-empty','contract-002-empty')
                    tap('domain-directory-add','contract-002-find');wait('domain-suggestion-query','contract-002-search')
                    assert not fixture['cartRequests']
                    check(c);tap('page-back','contract-002-return');tap('page-back','contract-002-close')
            tap('logout','contract-directory-logout');wait('login','contract-directory-logged-out')
            report['passed']=True
            raise SystemExit(0)
        if a.account_domain_directory and not a.domain_contract_directory:
            from domain_directory_fixture import domain_directory_fixture
            from urllib.error import HTTPError
            from urllib.request import urlopen
            report['kind']='controlled-service-native-ui'
            result=report['domainDirectoryFixture']={}
            with domain_directory_fixture(ROOT/'_sources/integration-services/wordpress-7.2',result) as fixture:
                endpoint='http://127.0.0.1:18767/blog/index.php?rest_route=%2Fltb-wpcom%2Fv1%2Fall-domains&no_wpcom=true&resolve_status=true'
                try:
                    with urlopen(endpoint,timeout=10):raise AssertionError('Anonymous account domain request succeeded')
                except HTTPError as error:assert error.code in (401,403),error.code
                assert not fixture['queries']
                result['anonymousDeniedBeforeService']=True
                tap('account-domains','open-account-domain-directory')
                wait('domain-directory-error' if a.legacy_domain_directory else 'domain-directory-retry','domain-directory-service-error')
                assert len(fixture['queries'])==1
                fixture.update(status=200,domains=[
                    {'domain':'alpha.example','blog_name':'Alpha Studio','site_slug':'alpha-site','domain_status':{'status':'Expiring'}},
                    {'domain':'beta.example','blog_name':'Beta Journal','site_slug':'beta-site','domain_status':{'status':'Active'}},
                ])
                if a.legacy_domain_directory:
                    tap('page-back','leave-legacy-error-screen')
                    tap('account-domains','reopen-legacy-directory')
                elif a.domain_refresh_gesture:
                    gesture=wait('domain-directory-gesture','native-domain-refresh-before')[0]
                    x1,y1,x2,y2=map(int,re.findall(r'\d+',gesture['bounds']))
                    assert x2>x1 and y2-y1>240
                    x=x1+(x2-x1)//4
                    command('shell','uitest','uiInput','swipe',str(x),str(y1+(y2-y1)//4),str(x),
                            str(y1+3*(y2-y1)//4),'600')
                    report['steps'].append({'name':'pull-to-retry-account-domain-directory','bounds':gesture['bounds'],
                                            'realUi':True,'input':False})
                else:
                    tap('domain-directory-retry','retry-account-domain-directory')
                wait('domain-entry-alpha.example','native-domain-alpha')
                wait('domain-entry-beta.example','native-domain-beta')
                if a.domain_refresh_gesture:
                    report['nativeDomainRefreshGesture']=True
                if a.legacy_domain_directory:
                    tap('domain-directory-filter','ignore-status-in-legacy-search','eXpIrInG')
                    wait('domain-directory-no-match','legacy-status-is-not-a-search-field')
                    tap('domain-directory-filter','filter-legacy-domain-by-site','aLpHa-SiTe')
                else:
                    tap('domain-directory-filter','filter-domain-by-status','eXpIrInG')
                wait('domain-entry-alpha.example','filtered-domain-alpha')
                assert not any(row.get('id')=='domain-entry-beta.example' for row in dump('filtered-domain-beta-hidden'))
                tap('domain-directory-clear','clear-domain-query')
                wait('domain-entry-beta.example','unfiltered-domain-beta')
                assert len(fixture['queries'])==2,'Local search must use the existing response'
                if a.legacy_domain_directory:
                    tap('domain-directory-add','tap-legacy-add-domain')
                    wait('domain-entry-alpha.example','legacy-add-keeps-directory')
                    assert not fixture['suggestionQueries'] and not fixture['cartRequests']
                    report['nativeLegacyDirectoryAndInactivePurchase']=True
                if a.domain_contract_details:
                    report['contractSha256']=hashlib.sha256((ROOT/'benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json').read_bytes()).hexdigest()
                    fixture['detailDomain']='some.domain'
                    fixture['domains']=[{'domain':'some.domain','blog_name':'Managed domain','site_slug':'alpha-site'}]
                    if a.legacy_domain_directory:
                        tap('page-back','contract-details-leave-legacy-directory');tap('account-domains','contract-details-reopen-legacy-directory')
                    else:
                        tap('domain-directory-refresh','contract-details-refresh')
                    wait('domain-details-open-some.domain','contract-details-loaded')
                    tap('domain-details-open-some.domain','contract-details-open');wait('Alpha domain details','contract-details-document')
                    tap('Open contact details','contract-details-contact',web_link=True);wait('Alpha contact details','contract-details-contact-document')
                    report['contractCases']=[]
                    for case_id,label in [('dm_state_010_details_url_allowlist_rejection','Open external origin'),
                                          ('dm_state_014_details_other_domain_rejected','Open other domain')]:
                        before=list(fixture['detailRequests'])
                        tap(label,case_id+'-request',web_link=True)
                        if a.legacy_domain_directory and case_id=='dm_state_014_details_other_domain_rejected':
                            wait('Other domain contact details',case_id+'-legacy-contained-other-domain')
                            assert fixture['detailRequests']==before+['https://wordpress.com/domains/manage/all/other.domain/edit/contact']
                            observed='semantic_fail'
                            behavior='Same-host other-domain URL loaded in contained WebView'
                        else:
                            assert not any(n.get('id')=='domain-details-web' and n.get('visible')=='true' for n in dump(case_id+'-external-foreground'))
                            command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                            wait('Alpha contact details',case_id+'-retained-contact')
                            assert fixture['detailRequests']==before,'Rejected navigation must not load in contained WebView'
                            observed='positive'
                            behavior='External handler foregrounded; retained contact document after return'
                        contract=json.loads((ROOT/'benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json').read_text())
                        expected=next(c for c in contract['cases'] if c['caseId']==case_id)['polarity']['base' if a.legacy_domain_directory else 'final']
                        matched=observed==expected
                        report['contractCases'].append({'caseId':case_id,'passed':matched,'platform':'harmony',
                            'role':'23.6-base' if a.legacy_domain_directory else '23.7-final','expectedPolarity':expected,
                            'observedPolarity':observed,'sourceBehavior':behavior,'formalFourWayPassed':False})
                        if not matched:
                            report.setdefault('contractPolarityConflicts',[]).append({'caseId':case_id,'expected':expected,'observed':observed})
                    report['formalFourWayPassed']=False
                    tap('page-back','contract-details-return-to-directory')
                if a.domain_details:
                    tap('domain-details-open-alpha.example','open-domain-details')
                    wait('Alpha domain details','read-domain-details')
                    tap('Open contact details','navigate-same-domain-contact',web_link=True)
                    wait('Alpha contact details','read-same-domain-contact')
                    tap('Open insecure link','reject-insecure-domain-navigation',web_link=True)
                    wait('Alpha contact details','keep-last-contained-document')
                    assert fixture['detailRequests']==[
                        'https://wordpress.com/domains/manage/all/alpha.example/edit/alpha-site',
                        'https://wordpress.com/domains/manage/all/alpha.example/edit/contact',
                    ]
                    tap('page-back','return-from-domain-details')
                    wait('domain-entry-alpha.example','preserve-domain-directory')
                    report['nativeContainedDomainDetails']=True
                fixture['domains']=[]
                if a.legacy_domain_directory:
                    tap('page-back','leave-populated-legacy-directory')
                    tap('account-domains','reopen-empty-legacy-directory')
                else:
                    tap('domain-directory-refresh','refresh-empty-domain-directory')
                wait('domain-directory-empty','native-empty-domain-directory')
                assert len(fixture['queries'])==3+int(a.domain_contract_details)
                capture('domain-directory-empty')
                if a.legacy_domain_directory:
                    tap('domain-directory-add','tap-legacy-find-domain')
                    wait('domain-directory-empty','legacy-find-keeps-empty-directory')
                    assert not fixture['suggestionQueries'] and not fixture['cartRequests']
                if a.domain_suggestions:
                    tap('domain-directory-add','find-domain-from-empty-directory')
                    tap('domain-suggestion-query','request-domain-suggestions','custom')
                    wait('domain-suggestion-custom.example','show-paid-domain')
                    wait('$5.00','show-catalog-sale-price')
                    assert not any(row.get('id')=='domain-suggestion-custom.free.example' for row in dump('exclude-free-result'))
                    tap('domain-suggestion-query','empty-domain-search','empty')
                    wait('domain-suggestion-empty','show-no-suggestions')
                    tap('domain-suggestion-query','fail-domain-search','error')
                    wait('domain-suggestion-retry','show-search-retry')
                    tap('domain-suggestion-retry','retry-failed-domain-search')
                    wait('domain-suggestion-error','retry-rendered-service-error')
                    assert fixture['suggestionQueries']==['custom','empty','error','error']
                    assert fixture['catalogReads']==1
                    tap('page-back','return-to-domain-directory')
                    wait('domain-directory-empty','preserve-empty-directory')
                    report['nativeDomainSuggestions']=True
                if a.domain_contract_purchase:
                    report['contractSha256']=hashlib.sha256((ROOT/'benchmark_projects/wordpress-android/migrations/05_domain_management/canonical/transitions.json').read_bytes()).hexdigest()
                    fixture.update(productId=42,proposalCost='$12',salePrice='')
                    report['contractCases']=[]
                    def proposal(query, name):
                        tap('domain-directory-add',name+'-search')
                        tap('domain-suggestion-query',name+'-query',query)
                        tap('domain-suggestion-'+query+'.example',name+'-select')
                        wait('domain-purchase-title',name+'-purchase')
                    def record(case_id):
                        report['contractCases'].append({'caseId':case_id,'passed':True,'platform':'harmony',
                            'role':'23.7-final','formalFourWayPassed':False,'inputAdapter':'Real WebView return URI and verified cart outcome; canonical email parser field is not exercised'})
                    proposal('chosen','contract-006')
                    wait('domain-cart-new','contract-006-domain-only');wait('domain-cart-existing','contract-006-existing-site')
                    assert not fixture['cartRequests']
                    record('dm_state_006_purchase_mode_entry')
                    tap('page-back','contract-006-back-search');tap('page-back','contract-006-back-directory')
                    proposal('retry','contract-007');fixture['failNextCart']=True
                    tap('domain-cart-new','contract-007-first-cart');wait('domain-cart-error-dismiss','contract-007-error')
                    assert len(fixture['cartRequests'])==1 and not fixture['checkoutReads']
                    tap('domain-cart-error-dismiss','contract-007-acknowledge');tap('domain-cart-new','contract-007-retry')
                    wait('Domain test checkout','contract-007-checkout')
                    assert len(fixture['cartRequests'])==2 and fixture['cartRequests'][0]==fixture['cartRequests'][1]
                    assert fixture['cartRequests'][0]['body']['products']==[{'product_id':42,'meta':'retry.example','extra':{'privacy':True}}]
                    record('dm_state_007_cart_failure_retry')
                    tap('Cancel test checkout','contract-007-clean-return',web_link=True);wait('domain-directory-empty','contract-007-directory')
                    for query,outcome,case_id in [('cancel','canceled','dm_state_008_checkout_cancel'),
                                                  ('registered','completed','dm_state_009_checkout_success')]:
                        proposal(query,case_id);tap('domain-cart-new',case_id+'-cart')
                        wait('Domain test checkout',case_id+'-checkout')
                        tap('Cancel test checkout' if outcome=='canceled' else 'Finish test checkout',case_id+'-return',web_link=True)
                        wait('domain-directory-empty',case_id+'-directory')
                        cart=next(c for c in fixture['carts'].values() if c['domain']==query+'.example')
                        assert cart['outcome']==outcome and cart['returnedOutcome']
                        assert not any(n.get('id')=='domain-cart-error-dismiss' for n in dump(case_id+'-no-error'))
                        record(case_id)
                    report['formalFourWayPassed']=False
                if a.domain_purchase:
                    fixture['failNextCart']=True
                    tap('domain-directory-add','find-domain-to-cancel')
                    tap('domain-suggestion-query','search-domain-to-cancel','cancel')
                    tap('domain-suggestion-cancel.example','select-domain-to-cancel')
                    wait('domain-purchase-title','choose-domain-purchase-mode')
                    assert not fixture['cartRequests']
                    tap('domain-cart-new','submit-first-domain-cart')
                    wait('domain-cart-error-dismiss','first-cart-rejected')
                    assert len(fixture['cartRequests'])==1 and not fixture['checkoutReads']
                    tap('domain-cart-error-dismiss','acknowledge-domain-cart-error')
                    tap('domain-cart-new','retry-domain-only-cart')
                    wait('Domain test checkout','domain-only-checkout-open')
                    tap('page-back','cancel-domain-checkout')
                    wait('domain-cart-error-dismiss','show-purchase-error-after-checkout-cancel')
                    tap('domain-cart-error-dismiss','acknowledge-checkout-cancel')
                    wait('domain-cart-new','purchase-options-restored-after-cancel')
                    tap('page-back','return-to-search-after-valid-cancel')
                    wait('domain-suggestion-query','search-restored-after-valid-cancel')
                    tap('page-back','return-to-directory-after-valid-cancel')
                    tap('domain-directory-add','find-domain-to-complete')
                    tap('domain-suggestion-query','search-domain-to-complete','complete')
                    tap('domain-suggestion-complete.example','select-domain-to-complete')
                    tap('domain-cart-existing','choose-existing-site-mode')
                    wait('domain-cart-site-title','domain-cart-site-picker')
                    choices=[node['id'] for node in dump('domain-cart-available-sites') if node.get('id','').startswith('domain-cart-site-') and node['id']!='domain-cart-site-title' and node.get('visible')=='true']
                    assert sorted(choices)==['domain-cart-site-701','domain-cart-site-702','domain-cart-site-703'],choices
                    tap('domain-cart-site-703','select-read-only-site')
                    wait('domain-cart-error-dismiss','read-only-site-cart-denied')
                    assert fixture['deniedCartSites']==[703] and len(fixture['checkoutReads'])==1
                    tap('domain-cart-error-dismiss','acknowledge-read-only-site-denial')
                    tap('domain-cart-existing','reopen-site-picker-after-denial')
                    tap('domain-cart-site-701','add-domain-to-paid-site')
                    wait('Domain test checkout','existing-site-checkout-open')
                    tap('Finish test checkout','complete-controlled-checkout',web_link=True)
                    wait('Domain registration completed.','return-after-verified-checkout')
                    tap('domain-directory-add','find-domain-to-package-with-a-plan')
                    tap('domain-suggestion-query','search-domain-to-package-with-a-plan','package')
                    tap('domain-suggestion-package.example','select-domain-to-package-with-a-plan')
                    tap('domain-cart-existing','open-account-sites-for-plan')
                    tap('domain-cart-site-702','add-domain-to-free-site')
                    wait('Domain test plans','free-site-plan-selection-open')
                    tap('Finish test checkout','complete-domain-and-plan-package',web_link=True)
                    wait('Domain registration completed.','return-after-verified-plan-checkout')
                    assert len(fixture['cartRequests'])==4 and len(fixture['checkoutReads'])==3
                    assert fixture['cartRequests'][0]==fixture['cartRequests'][1]
                    assert [cart['site'] for cart in fixture['cartRequests']]==[0,0,701,702]
                    assert fixture['purchaseSitesReads']==3
                    assert [c['outcome'] for c in fixture['carts'].values()]==['canceled','completed','completed']
                    report['nativeDomainCartAndControlledCheckout']=True
                    if a.explicit_domain_cancel:
                        tap('domain-directory-add','find-domain-for-explicit-cancel')
                        tap('domain-suggestion-query','search-explicit-cancel-domain','withdraw')
                        tap('domain-suggestion-withdraw.example','select-explicit-cancel-domain')
                        tap('domain-cart-new','submit-cart-for-explicit-cancel')
                        wait('Domain test checkout','explicit-cancel-checkout-open')
                        tap('Cancel test checkout','tap-explicit-checkout-cancel',web_link=True)
                        wait('domain-directory-empty','explicit-checkout-cancel-returns-to-directory')
                        assert not any(node.get('id')=='domain-cart-error-dismiss' or node.get('id')=='notice'
                                       for node in dump('explicit-checkout-cancel-no-error'))
                        cart=next(c for c in fixture['carts'].values() if c['domain']=='withdraw.example')
                        assert cart['outcome']=='canceled' and cart['returnedOutcome']
                        report['nativeExplicitDomainCheckoutCancellation']=True
            tap('page-back','close-domain-directory')
            tap('logout','logout-after-domain-directory');wait('login','domain-directory-logged-out')
            report['nativeDomainDirectoryAndLegacySearch' if a.legacy_domain_directory else
                   'nativeDomainDirectoryAndStatusSearch']=True
            report['passed']=not bool(report.get('contractPolarityConflicts'))
            if report.get('contractPolarityConflicts'):report['error']='Frozen contract polarity differs from observed version-specific source behavior'
            raise SystemExit(0 if report['passed'] else 1)
        if a.jetpack_baseline:
            assert not any(row.get('id') == 'jetpack-connection' and row.get('visible') == 'true'
                           for row in dump('baseline-no-jetpack-rest-entry'))
            report['nativeBaselineJetpackRestEntryHidden'] = True
        if a.jetpack_status:
            tap('jetpack-connection','open-jetpack-status')
            expected='Jetpack is unavailable on this site'
            assert wait('jetpack-status','jetpack-no-plugin')[0]['text']==expected
            tap('jetpack-refresh','refresh-jetpack-status')
            assert wait('jetpack-status','jetpack-no-plugin-refreshed')[0]['text']==expected
            report['nativeJetpackNoPlugin']=True
            tap('page-back','jetpack-return-dashboard')
        if a.jetpack_connected:
            from urllib.error import HTTPError
            from urllib.request import urlopen
            from jetpack_site_fixture import controlled_connection
            fixture_report = report['jetpackFixture'] = {}
            site_root = ROOT/'_sources/integration-services/wordpress-7.2'
            with controlled_connection(site_root, fixture_report) as (fixture, account):
                endpoint = 'http://127.0.0.1:18767/blog/index.php?rest_route=%2Fjetpack%2Fv4%2Fconnection%2Fdata'
                try:
                    with urlopen(endpoint, timeout=10):
                        raise AssertionError('WordPress returned connection data to an anonymous request')
                except HTTPError as error:
                    assert error.code in (401, 403), error.code
                assert fixture.reads == 0, 'Anonymous request reached the fixture'
                fixture_report['anonymousDenied'] = True
                tap('jetpack-connection','open-connected-jetpack')
                wait('Connected to WordPress.com','jetpack-connected')
                assert wait('jetpack-account','jetpack-connected-account')[0]['text'] == account
                wait('jetpack-owner','jetpack-connected-owner')
                assert fixture.reads >= 1
                before_refresh = fixture.reads
                assert fixture.disconnect({'isActive': False})[0] == 200
                tap('jetpack-refresh','refresh-after-disconnect')
                wait('Not connected to WordPress.com','jetpack-disconnected')
                assert fixture.reads > before_refresh
                assert not any(row.get('id') in ('jetpack-account','jetpack-owner') and row.get('visible') == 'true'
                               for row in dump('jetpack-disconnected-details'))
                report['nativeJetpackConnectedAndRefreshed'] = True
                tap('page-back','jetpack-connected-return-dashboard')
        if a.background_upload:
            import xmlrpc.client
            from urllib.parse import urlsplit
            from urllib.request import urlopen
            files_dir='/data/app/el2/100/base/'+bundle+'/haps/entry/files'
            prefix='ltb-wp-upload-'+secrets.token_hex(5)
            if a.interrupt_active_upload and a.pdf_upload_fixture:
                expected={prefix+'.pdf':upload_pdf()}
            else:
                expected={prefix+'.png':png_rgba(3,2)}
            if a.native_multi_select or a.staged_file_batch:
                expected[prefix+'.pdf']=upload_pdf()
            if not a.interrupt_active_upload and not a.foreground_file_upload:
                if a.pdf_upload_fixture:expected[prefix+'.pdf']=upload_pdf()
                else:expected[prefix+'.txt']=b'Native selected WordPress upload fixture.\n'
            upload_fixture_payloads=expected
            for name,payload in expected.items():
                source=out/name;source.write_bytes(payload)
                target='/storage/media/100/local/files/Docs/Download/'+name
                assert 'No such file' in command('shell','ls','-l',target), 'A selected-file fixture already exists'
                picked_device_files.append(target)
                command('file','send',str(source),target)
                assert command('shell','sha256sum',target).split()[0]==hashlib.sha256(payload).hexdigest()
            rpc=xmlrpc.client.ServerProxy('http://127.0.0.1:18767/blog/xmlrpc.php');blogs=rpc.wp.getUsersBlogs('MigrationAdmin',password);site=blogs[0]['blogid']
            upload_server=(rpc,site)
            tap('media','background-upload-media');wait('queue-media-upload','background-upload-ready',timeout=90);capture('background-upload-ready')
            if a.interrupt_active_upload:
                name,payload=next(iter(expected.items()))
                matching_media=verify_interrupted_upload(files_dir,name,payload,rpc,site,uploaded_media_ids)
            elif a.foreground_file_upload:
                if a.staged_file_batch:
                    def fixture_items():
                        entries=rpc.wp.getMediaLibrary(site,'MigrationAdmin',password,{'number':100})
                        return [item for item in entries if urlsplit(item['link']).path.rsplit('/',1)[-1] in expected]

                    first,second=list(expected)
                    tap('upload-file-batch','batch-cancel-open')
                    tap('media-batch-add','batch-cancel-add');choose_document_rows([first],'media-batch-add')
                    assert wait('media-batch-file-0','batch-cancel-selected')[0]['text']==first
                    tap('page-back','batch-cancel')
                    assert not fixture_items(), 'Cancel uploaded a staged file'
                    tap('upload-file-batch','batch-open')
                    assert not any(row.get('id','').startswith('media-batch-file-') for row in dump('batch-reset'))
                    tap('media-batch-add','batch-first-add');choose_document_rows([first],'media-batch-add')
                    tap('media-batch-add','batch-second-add');choose_document_rows([second],'media-batch-add')
                    assert wait('media-batch-file-1','batch-second-selected')[0]['text']==second
                    tap('media-batch-remove-0','batch-remove-first')
                    assert wait('media-batch-file-0','batch-removed-row')[0]['text']==second
                    tap('media-batch-add','batch-replace-first');choose_document_rows([first],'media-batch-add')
                    assert wait('media-batch-file-1','batch-two-ready')[0]['text']==first
                    assert not fixture_items(), 'A staged file reached the site before batch confirmation'
                    tap('media-batch-submit','batch-submit')
                    report['stagedNativeSelectionsConfirmedTogether']=True
                else:
                    tap('upload-files','foreground-upload-open')
                    choose_document_rows(expected,'upload-files',a.native_multi_select)
                wait('Background upload complete','foreground-upload-complete',timeout=90)
                capture('foreground-upload-complete')
            else:
                tap('queue-media-upload','background-upload-queue');choose_document_rows(expected)
                wait('Upload queued','background-upload-queued');capture('background-upload-queued')
            if a.restart_pending_uploads:
                before_restart=json.loads(command('shell','cat',files_dir+'/upload-queue.json'))
                waiting=[row['name'] for row in before_restart['uploads'] if row['name'] in expected and row['status']=='queued']
                assert waiting, 'The device has no persisted pending fixture to recover'
                report['queuedBeforeForceStop']=waiting
                start()
                report['coldUploadQueueRestarted']=True
            elif not a.interrupt_active_upload and not a.foreground_file_upload:
                command('shell','uitest','uiInput','keyEvent','1');report['backgroundedForUpload']=True
            completed={};deadline=time.monotonic()+60
            while time.monotonic()<deadline:
                raw=command('shell','cat',files_dir+'/upload-queue.json')
                state=json.loads(raw)
                picked=[row for row in state.get('uploads',[]) if row.get('name') in expected]
                completed={row['name']:str(row['mediaId']) for row in picked if row['status']=='complete' and str(row['mediaId']).isdigit()}
                uploaded_media_ids=list(completed.values())
                if set(completed)==set(expected):break
                failed=next((row for row in picked if row.get('status')=='failed'),None)
                if failed:raise AssertionError('Background upload failed: '+str(failed.get('error') or failed))
                time.sleep(.5)
            assert set(completed)==set(expected) and len(set(uploaded_media_ids))==len(expected), 'Every selected upload must complete'
            if a.interrupt_active_upload:
                found=matching_media()
                uploaded_media_ids=list(set(uploaded_media_ids+found))
                assert found==list(completed.values()), 'Explicit retry must create exactly one matching media item'
                report['activeUploadInterruption']['serverMediaCountAfterRetry']=len(found)
            (out/'upload-queue.json').write_text(safe(raw),encoding='utf8')
            start();wait('posts','background-upload-restart',timeout=90);tap('media','background-upload-media-reopen');wait('Background upload complete','background-upload-status',timeout=90)
            assert wait('media-upload-id','background-upload-id')[0]['text'] in uploaded_media_ids
            capture('background-upload-complete')
            results=[]
            for name,media_id in completed.items():
                detail=rpc.wp.getMediaItem(site,'MigrationAdmin',password,media_id)
                assert str(detail.get('attachment_id') or detail.get('id') or '')==media_id
                link=str(detail.get('link') or '');url=urlsplit(link)
                assert url.scheme=='http' and url.hostname in ('127.0.0.1','localhost') and url.port==18767
                with urlopen(link,timeout=10) as response:assert response.read()==expected[name]
                results.append({'name':name,'mediaId':media_id,'sha256':hashlib.sha256(expected[name]).hexdigest()})
            upload_check='nativeForegroundUpload' if a.foreground_file_upload else 'nativeBackgroundUpload'
            report[upload_check]={'mediaId':results[-1]['mediaId'],'queueVerified':True,
                                              'contentVerifiedByRealServer':True,'files':results}
            if a.native_multi_select:
                report[upload_check]['confirmedThroughOneNativeSelection']=True
            if a.restart_pending_uploads:
                assert set(report['queuedBeforeForceStop'])<=set(completed)
                report['nativeBackgroundUpload']['coldRecoveredFiles']=report['queuedBeforeForceStop']
            tap('page-back','background-upload-dashboard');tap('logout','background-upload-logout');wait('login','background-upload-logged-out');start();wait('login','background-upload-logout-restart');report['logoutPersisted']=True;report['passed']=True
        if a.image_block_only:
            import xmlrpc.client

            rpc = xmlrpc.client.ServerProxy('http://127.0.0.1:18767/blog/xmlrpc.php')
            site = rpc.wp.getUsersBlogs('MigrationAdmin',password)[0]['blogid']
            with image_block_fixture(rpc,site,'MigrationAdmin',password) as fixture:
                if a.image_block_alt:
                    import base64
                    import urllib.request
                    fixture['altText'] = 'WordPress image "example" & details'
                    token = base64.b64encode(('MigrationAdmin:'+app_password.read_text().strip()).encode()).decode()
                    endpoint = 'http://127.0.0.1:18767/blog/?rest_route=/wp/v2/media/'+fixture['mediaId']
                    request = urllib.request.Request(endpoint, method='POST',
                                                     data=json.dumps({'alt_text':fixture['altText']}).encode(),
                                                     headers={'Authorization':'Basic '+token,'Content-Type':'application/json'})
                    with urllib.request.urlopen(request,timeout=20) as response:
                        assert json.load(response)['alt_text']==fixture['altText']
                tap('posts','image-block-posts')
                tap('edit-post-'+fixture['postId'],'image-block-open-draft')
                wait('post-content','image-block-ready')
                tap('insert-media','image-block-media-library')
                tap('media-insert-'+fixture['mediaId'],'image-block-pick-fixture')
                wait('Block: Image','image-block-rendered',timeout=90)
                tap('block-editor-done','image-block-finish-visual-editor')
                tap('save-draft','image-block-save')
                deadline = time.monotonic() + 45
                saved = None
                while time.monotonic() < deadline:
                    saved = rpc.wp.getPost(site,'MigrationAdmin',password,fixture['postId'])
                    block = verified_image_block(saved,fixture)
                    if block:
                        report['imageBlockOnServer'] = block
                        break
                    time.sleep(.7)
                else:
                    if saved:
                        (out/'image-block-last-content.txt').write_text(saved['post_content'],encoding='utf8')
                    raise AssertionError('The site did not store the selected attachment as a core/image block')
            report['imageBlockFixturesRemoved'] = True
            report['passed'] = True
            raise SystemExit(0)
        if a.media_metadata_only:
            import base64
            import urllib.request
            import xmlrpc.client

            base = 'http://127.0.0.1:18767/blog'
            rpc = xmlrpc.client.ServerProxy(base + '/xmlrpc.php')
            site = rpc.wp.getUsersBlogs('MigrationAdmin',password)[0]['blogid']
            token = base64.b64encode(('MigrationAdmin:'+app_password.read_text().strip()).encode()).decode()
            name = 'ltb-wp-media-metadata-' + secrets.token_hex(5)
            fixture = rpc.wp.uploadFile(site,'MigrationAdmin',password,{
                'name':name+'.png','type':'image/png','bits':xmlrpc.client.Binary(png_rgba(32,24)),'overwrite':False})
            media_id = str(fixture['id'])
            expected = {'title':name+' title','caption':name+' caption',
                        'description':name+' description','alt_text':name+' alt'}
            try:
                tap('media','metadata-media')
                tap('media-details-'+media_id,'metadata-open')
                for field,value in expected.items():
                    tap('media-'+field.replace('_','-'),'metadata-edit-'+field,value)
                tap('media-save','metadata-save')
                request = urllib.request.Request(base+'/?rest_route=/wp/v2/media/'+media_id+'&context=edit',
                                                 headers={'Authorization':'Basic '+token})
                deadline = time.monotonic() + 25
                actual = {}
                while time.monotonic() < deadline:
                    with urllib.request.urlopen(request,timeout=20) as response:
                        saved = json.load(response)
                    actual = {field:saved[field] if field=='alt_text' else saved[field]['raw'] for field in expected}
                    if actual == expected:
                        break
                    time.sleep(.6)
                assert actual==expected, actual
                report['verifiedMediaMetadata']={'mediaId':media_id,'fields':actual}
                tap('page-back','metadata-list')
                tap('media-details-'+media_id,'metadata-reopen')
                assert wait('media-alt-text','metadata-reopened-alt')[0]['text']==expected['alt_text']
                tap('media-delete','metadata-delete')
                tap('Delete permanently','metadata-delete-confirm')
                wait('media-search','metadata-deleted')
                try:
                    rpc.wp.getMediaItem(site,'MigrationAdmin',password,media_id)
                    raise AssertionError('Deleted media remains on the private site')
                except xmlrpc.client.Fault as error:
                    assert error.faultCode==404
                report['mediaDeletedThroughNativeUi']=True
            finally:
                try:
                    rpc.wp.getMediaItem(site,'MigrationAdmin',password,media_id)
                except xmlrpc.client.Fault as error:
                    assert error.faultCode==404
                else:
                    assert rpc.wp.deletePost(site,'MigrationAdmin',password,media_id)
                    try:
                        rpc.wp.getMediaItem(site,'MigrationAdmin',password,media_id)
                        raise AssertionError('The dedicated media fixture still exists')
                    except xmlrpc.client.Fault as error:
                        assert error.faultCode==404
                report['privateFixtureRemoved']=True
            report['passed']=True
            raise SystemExit(0)
        if a.media_variants:
            import xmlrpc.client
            rpc=xmlrpc.client.ServerProxy('http://127.0.0.1:18767/blog/xmlrpc.php');blogs=rpc.wp.getUsersBlogs('MigrationAdmin',password);site=blogs[0]['blogid']
            name='native-variants-'+str(int(time.time()))+'.png'
            uploaded=rpc.wp.uploadFile(site,'MigrationAdmin',password,{'name':name,'type':'image/png','bits':xmlrpc.client.Binary(png_rgba(640,480)),'overwrite':False})
            media_id=str(uploaded['id']);report['variantsFixture']={'id':media_id,'realServerSeeded':True}
            detail=rpc.wp.getMediaItem(site,'MigrationAdmin',password,media_id);meta=detail.get('metadata') or {}
            sizes=meta.get('sizes') or {};assert 'thumbnail' in sizes and 'medium' in sizes,sizes
            tap('media','variants-media');wait('media-details-'+media_id,'variants-list',timeout=90);tap('media-details-'+media_id,'variants-open')
            wait('640 × 480','variants-dimensions',timeout=90);wait('Variants 2','variants-count');wait('media-size-thumbnail','variants-thumbnail');wait('media-size-medium','variants-medium')
            assert 'thumbnail' in wait('media-size-thumbnail','variants-thumb-text')[0]['text']
            assert 'medium' in wait('media-size-medium','variants-medium-text')[0]['text']
            capture('media-variants');report['nativeMediaVariants']={'mediaId':media_id,'count':2,'names':['medium','thumbnail'],'uiVerified':True}
            tap('media-delete','variants-delete');tap('Delete permanently','variants-delete-confirm');wait('media-search','variants-deleted')
            try:rpc.wp.getMediaItem(site,'MigrationAdmin',password,media_id);raise AssertionError('Deleted media remains on server')
            except xmlrpc.client.Fault as error:assert error.faultCode==404
            report['privateFixtureRemoved']=True;tap('page-back','variants-dashboard');tap('logout','variants-logout');wait('login','variants-logged-out');start();wait('login','variants-logout-restart');report['logoutPersisted']=True;report['passed']=True
        title='Harmony native '+str(int(time.time()));body='Private native editor roundtrip.';seeded_post=''
        if a.background_upload or a.media_variants:
            pass
        elif a.classic:
            import xmlrpc.client
            rpc=xmlrpc.client.ServerProxy('http://127.0.0.1:18767/blog/xmlrpc.php');site=rpc.wp.getUsersBlogs('MigrationAdmin',password)[0]['blogid']
            body='<p>Native Gutenberg paragraph.</p>'
            seeded_post=str(rpc.wp.newPost(site,'MigrationAdmin',password,{'post_type':'post','post_status':'draft','post_title':title,'post_content':body}))
            report['classicFixture']={'id':seeded_post,'realServerSeeded':True}
        if not a.background_upload and not a.media_variants:
         tap('posts','posts');wait('new-post','post-list');tap('edit-post-'+seeded_post if seeded_post else 'new-post','create')
         if any(r.get('text')=='Restore your local draft?' for r in dump('initial-draft-prompt')):
            tap('Restore draft','recover-previous-private-draft');report['previousPrivateDraftRecovered']=True
         if not a.classic:tap('post-title','title',title);tap('post-content','content',body)
         assert wait('post-title','entered-title')[0]['text']==title
        if a.auth_rest:
            import xmlrpc.client
            tap('open-block-editor','auth-rest-open-editor');wait('block-editor-auth-rest','auth-rest-ready',timeout=90);capture('auth-rest-ready')
            tap('block-editor-auth-rest','auth-rest-verify');wait('REST authenticated','auth-rest-status',timeout=90)
            assert wait('block-editor-rest-user','auth-rest-user')[0]['text']=='migrationadmin'
            draft_id=wait('block-editor-rest-draft','auth-rest-draft')[0]['text'];assert draft_id.isdigit() and int(draft_id)>0
            capture('auth-rest-verified');report['nativeEditorAuthRest']={'user':'migrationadmin','draftId':draft_id,'bridgeVerified':True}
            tap('block-editor-done','auth-rest-done');tap('save-draft','auth-rest-save');wait(title,'auth-rest-saved',timeout=90)
            rpc=xmlrpc.client.ServerProxy('http://127.0.0.1:18767/blog/xmlrpc.php');blogs=rpc.wp.getUsersBlogs('MigrationAdmin',password);site=blogs[0]['blogid'];posts=rpc.wp.getPosts(site,'MigrationAdmin',password,{'number':100,'post_status':'draft'})
            post=next(x for x in posts if x['post_title']==title);report['nativeDraft']={'id':post['post_id'],'status':post['post_status'],'contentVerifiedByRealServer':True}
            start();wait('posts','draft-restart');tap('posts','restored-posts');wait(title,'persisted-draft');capture('persisted-draft');tap('Back','dashboard-back');tap('logout','logout');wait('login','logged-out');start();wait('login','logout-restart');report['logoutPersisted']=True
            assert rpc.wp.deletePost(site,'MigrationAdmin',password,post['post_id']);report['privateFixtureRemoved']=True;report['passed']=True
        if not a.auth_rest and not a.background_upload and not a.media_variants and a.blocks:
            initial='Native Gutenberg paragraph.';edited='Native Gutenberg changed paragraph.'
            body=('<p>'+initial+'</p>') if a.classic else '<!-- wp:paragraph -->\n<p>'+initial+'</p>\n<!-- /wp:paragraph -->'
            if not a.classic:tap('post-content','block-source',body)
            assert wait('post-content','source-confirmed')[0]['text']==body,'Source HTML mismatch';tap('open-block-editor','open-block-editor')
            wait(initial,'block-ready',timeout=90);capture('block-ready')
            tap(initial,'block-edit',edited);wait(edited,'block-edited');capture('block-edited')
            if a.classic_background:
                tap(edited,'background-final-focus');edited+=' Background.'
                command('shell','uitest','uiInput','keyEvent','2072','2017');command('shell','uitest','uiInput','keyEvent','2055');command('shell','uitest','uiInput','text',edited)
                command('shell','uitest','uiInput','keyEvent','1')
                deadline=time.monotonic()+20
                while time.monotonic()<deadline:
                    state=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/drafts.json'))
                    draft=next((item for item in state['drafts'] if item['post']['id']==seeded_post),None)
                    if draft and edited in draft['post']['content']:break
                    time.sleep(.2)
                assert draft and edited in draft['post']['content'],'Background editor changes were not durable'
                start();wait('posts','background-restart');tap('posts','background-posts');tap('edit-post-'+seeded_post,'background-reopen');tap('Restore draft','background-restore')
                assert edited in wait('post-content','background-content')[0]['text'];report['classicBackgroundColdRestore']=True
                tap('open-block-editor','background-block-reopen');wait(edited,'background-block-ready')
            tap('block-editor-done','block-done');body=wait('post-content','block-serialized')[0]['text']
            assert edited in body and initial not in body,body
            assert ('<p>' in body) if a.classic else ('<!-- wp:paragraph -->' in body),body
            report['nativeClassicEditing']=a.classic
            report['nativeGutenbergEditing']=True
        if not a.auth_rest and not a.background_upload and not a.media_variants and a.local_draft:
            wait('Draft saved on this device','local-autosaved');capture('local-draft');start();wait('posts','local-draft-restart');tap('posts','local-posts');tap('edit-post-'+seeded_post if seeded_post else 'new-post','reopen-local-draft');wait('Restore your local draft?','restore-prompt');tap('Restore draft','restore-local');assert wait('post-title','restored-title')[0]['text']==title;assert wait('post-content','restored-content')[0]['text']==body;capture('local-restored');report['localDraftColdRestart']=True
        if not a.auth_rest and not a.background_upload and not a.media_variants:
         tap('save-draft','save-draft');wait(title,'saved',timeout=90);capture('saved')
         import xmlrpc.client
         rpc=xmlrpc.client.ServerProxy('http://127.0.0.1:18767/blog/xmlrpc.php');blogs=rpc.wp.getUsersBlogs('MigrationAdmin',password);site=blogs[0]['blogid'];posts=rpc.wp.getPosts(site,'MigrationAdmin',password,{'number':100,'post_status':'draft'})
         post=next(x for x in posts if x['post_title']==title);assert post['post_content']==body;report['nativeDraft']={'id':post['post_id'],'status':post['post_status'],'contentVerifiedByRealServer':True}
        if not a.auth_rest and not a.background_upload and not a.media_variants and a.conflict:
            tap('edit-post-'+str(post['post_id']),'conflict-open');wait('post-content','conflict-editor');time.sleep(1.1)
            remote_body='Newer server content for conflict regression.';local_body='Local content kept after reviewing conflict.'
            assert rpc.wp.editPost(site,'MigrationAdmin',password,post['post_id'],{'post_content':remote_body})
            tap('post-content','conflict-local-edit',local_body);tap('save-draft','conflict-save');wait('post-conflict','conflict-detected')
            assert wait('conflict-site-content','conflict-server-version')[0]['text']==remote_body;assert wait('conflict-local-content','conflict-local-version')[0]['text']==local_body
            assert rpc.wp.getPost(site,'MigrationAdmin',password,post['post_id'])['post_content']==remote_body;capture('conflict');report['conflictPreventedOverwrite']=True
            tap('conflict-keep-local','conflict-resolve');tap('Replace site version','conflict-confirm');wait(title,'conflict-saved')
            assert rpc.wp.getPost(site,'MigrationAdmin',password,post['post_id'])['post_content']==local_body;report['conflictExplicitLocalResolution']=True
            tap('edit-post-'+str(post['post_id']),'second-conflict-open');wait('post-content','second-conflict-editor');time.sleep(1.1)
            remote_body='Keep this newer site version.';assert rpc.wp.editPost(site,'MigrationAdmin',password,post['post_id'],{'post_content':remote_body})
            tap('post-content','second-local-edit','Discard this local change.');tap('save-draft','second-conflict-save');wait('post-conflict','second-conflict')
            tap('conflict-use-site','choose-site');tap('Use site version','confirm-site');assert wait('post-content','site-restored')[0]['text']==remote_body;capture('site-restored');report['conflictSiteResolution']=True
            tap('Back','conflict-editor-back')
        if not a.auth_rest and not a.background_upload and not a.media_variants and a.media:
            import base64
            name='native-media-'+str(int(time.time()))+'.png';uploaded=rpc.wp.uploadFile(site,'MigrationAdmin',password,{'name':name,'type':'image/png','bits':xmlrpc.client.Binary(base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jwioAAAAASUVORK5CYII=')),'overwrite':False});media_id=str(uploaded['id'])
            tap('Back','media-dashboard');tap('media','media-library');tap('media-details-'+media_id,'media-detail-open');wait('image/png','media-image-type');wait('1 × 1','media-size')
            media_title='Native media '+str(int(time.time()));caption='Native media caption';description='Native attachment description'
            tap('media-title','media-title-edit',media_title);tap('media-caption','media-caption-edit',caption);tap('media-description','media-description-edit',description);tap('media-save','media-save');time.sleep(2)
            detail=rpc.wp.getMediaItem(site,'MigrationAdmin',password,media_id);assert detail['title']==media_title and detail['caption']==caption and detail['description']==description;report['nativeMediaMetadata']=True;capture('media-details')
            tap('page-back','media-list-back');tap('page-back','media-dashboard-back');tap('posts','media-posts');tap('edit-post-'+str(post['post_id']),'media-post-edit');tap('insert-media','media-picker-open');tap('media-insert-'+media_id,'media-picker-insert');wait(caption,'media-block-caption',timeout=90);capture('media-block')
            tap('block-editor-done','media-block-done');tap('save-draft','media-post-save');wait(title,'media-post-saved');stored=rpc.wp.getPost(site,'MigrationAdmin',password,post['post_id'])['post_content'];assert '<!-- wp:image' in stored and 'wp-image-'+media_id in stored and caption in stored;report['nativeMediaCoreBlockSave']=True
            tap('page-back','media-delete-dashboard');tap('media','media-delete-list');tap('media-details-'+media_id,'media-delete-open');tap('media-delete','media-delete');tap('Delete permanently','media-delete-confirm');wait('media-search','media-deleted')
            try:rpc.wp.getMediaItem(site,'MigrationAdmin',password,media_id);raise AssertionError('Deleted media remains on server')
            except xmlrpc.client.Fault as error:assert error.faultCode==404
            report['nativeMediaDeletion']=True;tap('page-back','media-finish-dashboard');tap('posts','media-return-posts')
        if not a.auth_rest and not a.background_upload and not a.media_variants and a.comments:
            assert rpc.wp.editPost(site,'MigrationAdmin',password,post['post_id'],{'post_status':'publish','comment_status':'open'})
            comment=str(rpc.wp.newComment(site,'MigrationAdmin',password,post['post_id'],{'content':'Native comment moderation fixture.','author':'MigrationAdmin'}))
            assert rpc.wp.editComment(site,'MigrationAdmin',password,comment,{'status':'hold'})
            tap('Back','comment-dashboard');tap('comments','comments');wait('comment-status-'+comment,'comment-row');tap('comment-approve-'+comment,'approve-comment');wait('approve','approved-comment')
            assert rpc.wp.getComment(site,'MigrationAdmin',password,comment)['status']=='approve';report['nativeCommentApproval']=True
            tap('comment-edit-'+comment,'edit-comment');tap('comment-text','comment-new-text','Native edited comment.');tap('comment-submit','save-comment');wait('Native edited comment.','comment-saved')
            assert rpc.wp.getComment(site,'MigrationAdmin',password,comment)['content']=='Native edited comment.';report['nativeCommentEdit']=True
            tap('comment-reply-'+comment,'reply-comment');tap('comment-text','reply-text','Native threaded reply.');tap('comment-submit','reply-submit');wait('Native threaded reply.','reply-saved')
            replies=rpc.wp.getComments(site,'MigrationAdmin',password,{'post_id':post['post_id'],'number':100});reply=next(x for x in replies if str(x['parent'])==comment);assert reply['content']=='Native threaded reply.';report['nativeCommentReply']=True;capture('comments')
            tap('comment-delete-'+comment,'trash-comment');tap('Move to Trash','confirm-trash');time.sleep(2);assert rpc.wp.getComment(site,'MigrationAdmin',password,comment)['status']=='trash';report['nativeCommentTrash']=True
            assert rpc.wp.deleteComment(site,'MigrationAdmin',password,reply['comment_id']);assert rpc.wp.deleteComment(site,'MigrationAdmin',password,comment);report['commentFixturesRemoved']=True
        if not a.auth_rest and not a.background_upload and not a.media_variants:
         start();wait('posts','draft-restart');tap('posts','restored-posts');wait(title,'persisted-draft');capture('persisted-draft');tap('Back','dashboard-back');tap('logout','logout');wait('login','logged-out');start();wait('login','logout-restart');report['logoutPersisted']=True
         assert rpc.wp.deletePost(site,'MigrationAdmin',password,post['post_id']);report['privateFixtureRemoved']=True;report['passed']=True
    except Exception as error:
        report['error']=safe(str(error))
        if installed:
            try:dump('failure');capture('failure')
            except Exception:pass
        raise
    finally:
        cleanup_errors=[]
        try:
            if installed:
                try:command('shell','aa','force-stop',bundle)
                except Exception as error:cleanup_errors.append(safe(str(error)))
            for path in picked_device_files:
                try:
                    command('shell','rm','-f',path)
                    assert 'No such file' in command('shell','ls','-l',path)
                except Exception as error:cleanup_errors.append(safe(str(error)))
            if upload_server:
                from pathlib import PurePosixPath
                from urllib.parse import unquote, urlsplit
                from urllib.request import urlopen
                rpc,site=upload_server
                removed=[]
                try:
                    items=rpc.wp.getMediaLibrary(site,'MigrationAdmin',password,{'number':100})
                    for item in items:
                        link=item.get('link') or ''
                        url=urlsplit(link)
                        name=PurePosixPath(unquote(url.path)).name
                        if name not in upload_fixture_payloads:
                            continue
                        assert url.scheme=='http' and url.hostname in ('127.0.0.1','localhost') and url.port==18767
                        with urlopen(link,timeout=10) as response:
                            assert response.read()==upload_fixture_payloads[name]
                        media_id=str(item['attachment_id'])
                        assert rpc.wp.deletePost(site,'MigrationAdmin',password,media_id)
                        removed.append(media_id)
                    assert set(uploaded_media_ids)<=set(removed), 'A recorded upload fixture could not be verified for cleanup'
                except Exception as error:cleanup_errors.append(safe(str(error)))
                report['privateFixtureRemoved']=bool(removed) and not cleanup_errors
                report['removedUploadFixtureIds']=removed
            if conflict_fixture:
                try:
                    rpc,site,user,post_id=conflict_fixture
                    assert rpc.wp.deletePost(site,user,password,post_id)
                    try:
                        if rpc.wp.getPost(site,user,password,post_id)['post_status']=='trash':
                            assert rpc.wp.deletePost(site,user,password,post_id)
                        rpc.wp.getPost(site,user,password,post_id)
                        raise AssertionError('Draft conflict fixture remains on the server')
                    except xmlrpc.client.Fault as error:
                        assert error.faultCode==404
                    report['fixtureRemoved']=True
                except Exception as error:cleanup_errors.append(safe(str(error)))
            if server_observer:
                try:
                    report['serverDiagnosticObserverRemoved']=server_observer.close()
                    assert report['serverDiagnosticObserverRemoved'], 'Temporary server observer remains present'
                except Exception as error:cleanup_errors.append(safe(str(error)))
            if installed and isolated_run:
                try:
                    report['uninstallOutput']=command('uninstall',bundle)
                    packages=command('shell','bm','dump','-a')
                    report['absenceVerified']=re.search(r'(?<![A-Za-z0-9_.])'+re.escape(bundle)+r'(?![A-Za-z0-9_.])',packages) is None
                    report['uninstalled']=report['absenceVerified']
                    assert report['absenceVerified'], 'The installed test package is still present after cleanup'
                except Exception as error:
                    report['uninstalled']=False
                    report['absenceVerified']=False
                    cleanup_errors.append(safe(str(error)))
            elif isolated_run and not installed:
                try:
                    packages=command('shell','bm','dump','-a')
                    report['absenceVerified']=re.search(r'(?<![A-Za-z0-9_.])'+re.escape(bundle)+r'(?![A-Za-z0-9_.])',packages) is None
                except Exception as error:
                    report['absenceVerified']=False
                    cleanup_errors.append(safe(str(error)))
            for name,stage in [('applicationPasswordHostStaging',host_password_stage),
                               ('applicationPasswordDeviceStaging',device_password_stage),
                               ('privateApplicationPasswordStaging',private_password_stage)]:
                if stage is not None:
                    try:report[name]=stage.close()
                    except Exception as error:
                        report[name]={'sourceSha256':stage.digest,'createdByThisRun':stage.created,'cleanupVerified':False}
                        cleanup_errors.append(safe(str(error)))
        finally:
            if cleanup_errors:
                report['cleanupErrors']=cleanup_errors
                report['passed']=False
            (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
        report['phase']='finished'
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
        if cleanup_errors:raise AssertionError('Device or server fixture cleanup failed')
