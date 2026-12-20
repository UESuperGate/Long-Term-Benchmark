"""Real UI regression for the shared client. Never dispatches benchmark reducers."""
from __future__ import annotations
import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--fresh', action='store_true', help='Start with empty isolated benchmark app data')
    parser.add_argument('--require-empty-install', action='store_true', help='Require that the test bundle is absent before installation')
    parser.add_argument('--project', type=Path, default=ROOT/'clients/wikipedia-android/harmony')
    parser.add_argument('--reexport', action='store_true', help='After importing the Android fixture, export and reimport it through native pickers')
    parser.add_argument('--expect-invalid', action='store_true', help='Require malformed-file rejection with unchanged library')
    parser.add_argument('--cancel-pickers', action='store_true', help='Cancel native import and export pickers and require unchanged library')
    parser.add_argument('--check-title', help='Require the imported English article button to display this normalized title')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--probe', action='store_true')
    parser.add_argument('--import-file', type=Path)
    parser.add_argument('--network', action='store_true', help='Also exercise live Wikipedia read-only search, article and save')
    parser.add_argument('--list-bulk',action='store_true',help='Exercise native selection/copy/move/remove and deduplication')
    parser.add_argument('--list-picker-probe',action='store_true',help='Capture the real document export picker for subsequent file roundtrip regression')
    parser.add_argument('--article', default='Earth')
    parser.add_argument('--offline', action='store_true', help='Exercise the durable download queue and restart reading')
    parser.add_argument('--reader-only', action='store_true', help='Inspect live article rendering only')
    parser.add_argument('--reader-features', action='store_true', help='Exercise native lead image, gallery and attribution before downloading')
    parser.add_argument('--background', action='store_true', help='Queue under Wi-Fi restriction, then hand off through the native OS WorkScheduler callback')
    parser.add_argument('--continuous-background',action='store_true',help='Verify native dataTransfer on Home; requires --background')
    parser.add_argument('--natural-background', action='store_true', help='Wait for normal OS scheduling rather than diagnostic callback delivery; requires --background')
    parser.add_argument('--references', action='store_true', help='Open a real inline citation and dismiss its dialog using native Back')
    parser.add_argument('--edit-preview', action='store_true', help='Render a synthetic draft through the live preview endpoint; never publish')
    parser.add_argument('--section-edit', action='store_true', help='Load a real article section, persist its own draft and preview it; never publish')
    parser.add_argument('--contributions', action='store_true', help='Read live contributions, paginate, filter and compare a revision')
    parser.add_argument('--explore', action='store_true', help='Read the real aggregate feed and persist Explore visibility/order')
    parser.add_argument('--sync-auth-guard', action='store_true', help='Verify anonymous users cannot enable server reading-list sync')
    parser.add_argument('--revision-diff', action='store_true', help='Read revision pagination and a live core REST diff through native UI')
    parser.add_argument('--discussion', action='store_true', help='Read live DiscussionTools topics, nested replies and search; never publish')
    parser.add_argument('--discussion-draft', action='store_true', help='Create and reopen a local discussion draft and browse archives; never publish')
    parser.add_argument('--discussion-manage', action='store_true', help='Exercise example messages, edit/reorder/delete/undo and individual replies; requires --discussion --discussion-draft')
    parser.add_argument('--fresh-test-data', action='store_true', help='Reinstall the task-specific bundle to start with an empty library')
    args = parser.parse_args()
    if args.expect_invalid and not args.import_file: parser.error('--expect-invalid requires --import-file')
    if args.fresh and args.require_empty_install: parser.error('Select one installation mode')
    if args.discussion_manage and not (args.discussion and args.discussion_draft): parser.error('--discussion-manage requires --discussion --discussion-draft')
    if args.continuous_background and not args.background: parser.error('--continuous-background requires --background')
    if args.natural_background and not args.background: parser.error('--natural-background requires --background')
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
    binary = str(hdc_bin())
    project = args.project.resolve()
    bundle = json.loads((project/'AppScope/app.json5').read_text(encoding='utf8'))['app']['bundleName']
    assert re.fullmatch(r'org\.wikipedia\.harmony\.(?:baseline|integration\.[a-z0-9]+)',bundle)
    report = {'schemaVersion': 1, 'kind': 'shared-client-real-ui-regression', 'platform': 'harmony', 'serial': args.serial, 'agentResult': False, 'steps': [], 'passed': False}
    test_source=Path(__file__).read_bytes();(out/'test-source.py').write_bytes(test_source);report['testSourceSha256']=hashlib.sha256(test_source).hexdigest()
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock,LOCK_EX)
        source_hap=project/'entry/build/default/outputs/default/entry-default-unsigned.hap'
        receipt=(project/'.benchmark-build-receipt.json').read_bytes()
        for source in json.loads(receipt)['sources']:
            current=project/source['path']
            assert hashlib.sha256(current.read_bytes()).hexdigest()==source['sha256'], 'Stale build input: '+source['path']
        hap=out/'subject.hap';shutil.copyfile(source_hap,hap)
        artifact_hash=hashlib.sha256(hap.read_bytes()).hexdigest();assert any(item['sha256']==artifact_hash for item in json.loads(receipt)['artifacts'])
        report['artifact']={'sha256':artifact_hash,'bytes':hap.stat().st_size};(out/'build-receipt.json').write_bytes(receipt)
    def command(*values):
        result = subprocess.run([binary, '-t', args.serial, *values], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=45)
        if result.returncode or '[Fail]' in result.stdout: raise RuntimeError(result.stdout + result.stderr)
        return result.stdout
    def dump(name):
        remote = re.search(r'/data/\S+\.json', command('shell', 'uitest', 'dumpLayout'))
        if not remote: raise RuntimeError('UI hierarchy unavailable')
        payload = command('shell', 'cat', remote.group()); (out / (name + '.json')).write_text(payload, encoding='utf-8')
        return payload
    def tap(control, name, text=None):
        result = tap_control(binary, args.serial, control, name, out / (name + '-before.json'), action_type='inputText' if text is not None else 'click', text_value=text or '', replace_text=text is not None, hide_keyboard=text is not None)
        report['steps'].append(result)
        if not result['performed']: raise AssertionError(f'Visible control {control} was not operated: {result}')
        time.sleep(.4)
    def wait_for(control, name, timeout=50):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            payload = dump(name)
            if control in payload: return payload
            if 'onboarding-skip' in payload:
                tap('onboarding-skip','skip-onboarding');continue
            if 'error-message' in payload: raise AssertionError('Application reported an error; see ' + name)
            time.sleep(1)
        raise AssertionError('Timed out waiting for ' + control)
    def attributes(payload):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []): yield from walk(child)
        return list(walk(json.loads(payload)))
    def reveal(control, name):
        for attempt in range(18):
            rows=attributes(dump(name+'-scroll-'+str(attempt)))
            matches=[row for row in rows if row.get('id')==control and row.get('visible')=='true']
            if matches:
                bounds=list(map(int,re.findall(r'-?\d+',matches[0].get('bounds',''))))
                if len(bounds)==4 and bounds[3]>bounds[1] and bounds[2]>bounds[0]: return
            scrolls=[row for row in rows if row.get('type')=='Scroll' and row.get('visible')=='true']
            assert scrolls, 'No visible scroll container for '+control
            x1,y1,x2,y2=map(int,re.findall(r'-?\d+',scrolls[0]['bounds']))
            target=next((row for row in rows if row.get('id')==control),None)
            target_bounds=list(map(int,re.findall(r'-?\d+',target.get('origBounds','')))) if target else []
            upward = not (len(target_bounds)==4 and target_bounds[1]<y1) if target else attempt<9
            command('shell','uitest','uiInput','swipe',str((x1+x2)//2),str(y2-120 if upward else y1+120),str((x1+x2)//2),str(y1+120 if upward else y2-120),'600')
        raise AssertionError('Could not reveal '+control)
    def click_text(value,name,dialog=False):
        payload=dump(name+'-before')
        if dialog:
            def dialogs(node):
                if node.get('attributes',{}).get('type')=='AlertDialog': yield node
                for child in node.get('children',[]): yield from dialogs(child)
            nodes=list(dialogs(json.loads(payload)));assert len(nodes)==1
            rows=attributes(json.dumps(nodes[0]))
        else: rows=attributes(payload)
        matches=[row for row in rows if row.get('text')==value and row.get('visible')=='true' and (dialog or row.get('clickable')=='true')]
        assert len(matches)==1, (value,matches)
        x1,y1,x2,y2=map(int,re.findall(r'-?\d+',matches[0]['bounds']))
        command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2))
        report['steps'].append({'step':name,'realUi':True,'text':value,'bounds':matches[0]['bounds']});time.sleep(.5)
    def verify_reader(name):
        # ArkWeb's accessibility tree can retain its initial about:blank label
        # even after real content is visible. Check the native load completion,
        # and retain an actual screenshot for visual inspection instead.
        pid = command('shell', 'pidof', bundle).strip().split()[0]
        deadline = time.monotonic() + 50
        completed = []
        while time.monotonic() < deadline:
            log = command('shell', 'hilog', '-x')
            completed = [line for line in log.splitlines() if re.search(r'\s' + re.escape(pid) + r'\s', line) and 'OnPageEnd httpStatusCode:200 url:data:text/html' in line]
            if completed: break
            time.sleep(1)
        assert completed, 'Native Web engine did not complete the article document'
        report['nativeWebCompletion'] = [line.split('url:')[0].strip() for line in completed]
        dump(name + '-rendered')
        command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-reader.png')
        command('file', 'recv', '/data/local/tmp/wikipedia-reader.png', str(out / 'reader.png'))
        assert (out / 'reader.png').is_file(), 'Reader screenshot was not captured'
    def click_visible(value,name):
        payload=wait_for(value,name)
        rows=[r for r in attributes(payload) if (r.get('text')==value or (name=='import-select' and r.get('text','').startswith(value))) and r.get('visible')=='true']
        assert len(rows)==1,(value,len(rows));r=rows[0];x1,y1,x2,y2=map(int,re.findall(r'-?\d+',r['bounds']))
        command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));report['steps'].append({'step':name,'text':value,'bounds':r['bounds'],'realUi':True});time.sleep(1)
    lease=lock_path('ltb-arkts-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock,LOCK_EX)
        installed=False
        test_files=[]
        try:
            if args.require_empty_install:
                assert bundle not in command('shell','bm','dump','-a').split(), 'Choose a device without the Wikipedia test bundle'
            if args.fresh:
                try:command('uninstall',bundle)
                except RuntimeError:pass
            report['install']=command('install','-r',str(hap));installed=True
            command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');wait_for('home-search','home')
            remote='/data/app/el2/100/base/'+bundle+'/haps/entry/files/'
            before=json.loads(command('shell','cat',remote+'library.json'))
            # File import/export is available without an account. Requiring a
            # pre-existing encrypted login session made a fresh run impossible.
            tap('nav-saved','lists')
            if args.cancel_pickers:
                for control in ['import-lists','export-lists']:
                    tap(control,'cancel-'+control+'-open');time.sleep(2);dump('cancel-'+control+'-picker')
                    command('shell','uitest','uiInput','keyEvent','2')
                    screen=wait_for('import-lists','cancel-'+control+'-returned')
                    assert not any(r.get('id')=='error-message' and r.get('text') for r in attributes(screen)), 'Cancellation was reported as an error'
                    after=json.loads(command('shell','cat',remote+'library.json'))
                    assert after==before, 'Picker cancellation changed the library'
                    report[control+'Cancelled']=True
                report['libraryUnchanged']=True;report['passed']=True
                return
            folder='/data/service/el2/100/hmdfs/account/files/Docs/Download'
            if args.import_file:
                payload=args.import_file.read_bytes();filename='Wikipedia-import-'+str(int(time.time()))+'.json'
                (out/'import-source.json').write_bytes(payload);report['importSourceSha256']=hashlib.sha256(payload).hexdigest()
                staging='/data/local/tmp/'+filename
                test_files.extend([staging,folder+'/'+filename])
                command('file','send',str(args.import_file.resolve()),staging)
                command('shell','cp',staging,folder+'/'+filename)
                expected_digest=report['importSourceSha256']
                for attempt in range(8):
                    digest=re.search(r'\b[0-9a-f]{64}\b',command('shell','sha256sum',folder+'/'+filename))
                    if digest and digest[0]==expected_digest:break
                    time.sleep(.75)
                else:
                    report['fixtureTransferReadbackSha256']=digest[0] if digest else None
                    raise AssertionError('Fixture transfer did not preserve bytes')
                command('shell','rm','-f',staging)
                report['filename']=filename
            else:
                tap('export-lists','export');wait_for('dialog_confirm','export-picker')
                rows=attributes(dump('export-name'));field=next(r for r in rows if r.get('type')=='TextInput' and r.get('text')=='Wikipedia reading lists.json');x1,y1,x2,y2=map(int,re.findall(r'-?\d+',field['bounds']))
                filename='Wikipedia-regression-'+str(int(time.time()))+'.json';report['filename']=filename
                command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));command('shell','uitest','uiInput','keyEvent','2072','2017');command('shell','uitest','uiInput','keyEvent','2055');command('shell','uitest','uiInput','text',filename)
                rows=attributes(dump('export-keyboard'));keyboard=next((r for r in rows if r.get('id')=='KeyHideKbd' and r.get('visible')=='true'),None)
                if keyboard:tap('KeyHideKbd','hide-keyboard')
                click_visible('Download','export-download-folder');row=next(r for r in attributes(dump('export-save-visible')) if r.get('id')=='dialog_confirm' and r.get('visible')=='true');x1,y1,x2,y2=map(int,re.findall(r'-?\d+',row['bounds']));command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));report['steps'].append({'step':'export-save','realUi':True,'id':'dialog_confirm','bounds':row['bounds']});wait_for('Reading lists exported','export-complete',timeout=90)
                report['exportRealUi']=True
            tap('import-lists','import');time.sleep(2);dump('import-picker')
            command('shell','uitest','screenCap','-p','/data/local/tmp/wikipedia-list-import.png');command('file','recv','/data/local/tmp/wikipedia-list-import.png',str(out/'import-picker.png'))
            click_visible('浏览','import-browse');click_visible('我的手机','import-phone');click_visible('Download','import-download');click_visible(filename,'import-select')
            if args.expect_invalid:
                error_ui=wait_for('error-message','import-invalid-error',timeout=60)
                error_rows=attributes(error_ui)
                report['visibleError']=next(r.get('text') for r in error_rows if r.get('id')=='error-message')
                after=json.loads(command('shell','cat',remote+'library.json'))
                assert after==before, 'Invalid file changed the library'
                report['invalidFileRejected']=True;report['libraryUnchanged']=True;report['passed']=True
                return
            wait_for('Reading lists imported','import-complete',timeout=90)
            after=json.loads(command('shell','cat',remote+'library.json'))
            if args.check_title:
                tap('list-0','import-title-open-list')
                title_id='saved-en-'+args.check_title
                screen=wait_for(title_id,'import-normalized-title')
                assert any(r.get('id')==title_id and r.get('text')==args.check_title for r in attributes(screen)), 'Imported title display differs from Android'
                report['normalizedTitleVisible']=True
                tap('nav-saved','import-title-return-lists')
            if not args.import_file:assert len(after['lists'])==len(before['lists']) and len(after['saved'])==len(before['saved'])
            def identities(state):return sorted((p['listId'],p['page']['language'],p['page']['title'].replace('_',' ')) for p in state['saved'])
            if not args.import_file:assert identities(after)==identities(before)
            else:
                assert set(identities(before)).issubset(set(identities(after)))
                expected=json.loads(payload)['readingListsV1']
                for entry in expected:
                    actual=next(item for item in after['lists'] if item['title']==entry['name'])
                    for page in entry.get('pages',[]):assert (actual['id'],page['lang'],page['title'].replace('_',' ')) in identities(after)
                report['fileFixtureImported']=True;report['importSourcePath']=str(args.import_file)
            if args.reexport:
                assert args.import_file, '--reexport requires --import-file'
                tap('export-lists','reexport');wait_for('dialog_confirm','reexport-picker')
                rows=attributes(dump('reexport-name'));field=next(r for r in rows if r.get('type')=='TextInput' and r.get('text')=='Wikipedia reading lists.json');x1,y1,x2,y2=map(int,re.findall(r'-?\d+',field['bounds']))
                exported_name='Wikipedia-roundtrip-'+str(time.time_ns())+'.json'
                command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));command('shell','uitest','uiInput','keyEvent','2072','2017');command('shell','uitest','uiInput','keyEvent','2055');command('shell','uitest','uiInput','text',exported_name)
                rows=attributes(dump('reexport-keyboard'));keyboard=next((r for r in rows if r.get('id')=='KeyHideKbd' and r.get('visible')=='true'),None)
                if keyboard:tap('KeyHideKbd','reexport-hide-keyboard')
                click_visible('Download','reexport-download-folder')
                save_rows=attributes(dump('reexport-save-visible'))
                filename_fields=[r for r in save_rows if r.get('type')=='TextInput' and r.get('visible')=='true' and r.get('text','').endswith(exported_name.split('roundtrip-')[-1])]
                assert len(filename_fields)==1, 'Expected one visible generated filename field'
                actual_name=filename_fields[0].get('text','')
                assert actual_name.endswith(exported_name.split('roundtrip-')[-1]) and '/' not in actual_name and '\\' not in actual_name, 'Unexpected picker filename'
                report['requestedExportFilename']=exported_name;exported_name=actual_name
                test_files.append(folder+'/'+exported_name)
                row=next(r for r in save_rows if r.get('id')=='dialog_confirm' and r.get('visible')=='true');x1,y1,x2,y2=map(int,re.findall(r'-?\d+',row['bounds']))
                command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));wait_for('Reading lists exported','reexport-complete',timeout=90)
                exported=command('shell','cat',folder+'/'+exported_name);contents=json.loads(exported)
                (out/'harmony-reexport.json').write_text(exported,encoding='utf8')
                def file_entries(lists):return sorted((row['name'],page['lang'],page['title'].replace('_',' '),page.get('ns',0)) for row in lists for page in row.get('pages',[]))
                assert file_entries(contents['readingListsV1'])==file_entries(expected), 'Exported identities differ from Android fixture'
                report['exportRealUi']=True;report['exportedFilename']=exported_name
                tap('import-lists','reimport');click_visible('浏览','reimport-browse');click_visible('我的手机','reimport-phone');click_visible('Download','reimport-download');click_visible(exported_name,'import-select');wait_for('Reading lists imported','reimport-complete',timeout=90)
                roundtrip=json.loads(command('shell','cat',remote+'library.json'))
                assert identities(roundtrip)==identities(after) and len(roundtrip['lists'])==len(after['lists']), 'Reimport created duplicate memberships/lists'
                report['sameFileRoundtripDeduplicates']=True
            for folder in ['/storage/Users/currentUser/Download','/storage/media/100/local/files/Download']:
                try:
                    listing=command('shell','ls',folder)
                    if 'No such file' in listing or 'Permission denied' in listing:continue
                    report['publicDownloadFolder']={'path':folder,'listing':listing};break
                except Exception:pass
            report['importRealUi']=True;report['sameFileRoundtripDeduplicates']=args.reexport or not bool(args.import_file);report['passed']=True
        except Exception as error:
            report['error']=str(error)
            try:dump('failure')
            except Exception:pass
            raise
        finally:
            try:
                if args.require_empty_install:
                    for path in test_files:
                        command('shell','rm','-f',path)
                    report['removedTestFiles']=True
                if installed:
                    command('shell','aa','force-stop',bundle);command('uninstall',bundle);report['cleanupUninstalled']=True
            except Exception as error:
                report['cleanupError']=str(error)
                if args.require_empty_install:report['passed']=False
            if hap.exists():hap.unlink();report['subjectHapRemoved']=True
            (out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__':main()
