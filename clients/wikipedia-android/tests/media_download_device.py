"""Real UI regression for the shared client. Never dispatches benchmark reducers."""
from __future__ import annotations
import argparse
import hashlib
import json
import re
import shutil
import shlex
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
    parser.add_argument('--media-title',default='')
    parser.add_argument('--background-download',action='store_true')
    parser.add_argument('--download-controls',action='store_true')
    parser.add_argument('--serial', default='127.0.0.1:10178')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--probe', action='store_true')
    parser.add_argument('--import-file', type=Path)
    parser.add_argument('--network', action='store_true', help='Also exercise live Wikipedia read-only search, article and save')
    parser.add_argument('--list-bulk',action='store_true',help='Exercise native selection/copy/move/remove and deduplication')
    parser.add_argument('--list-picker-probe',action='store_true',help='Capture the real document export picker for subsequent file roundtrip regression')
    parser.add_argument('--article', default='Ada Lovelace')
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
    parser.add_argument('--project',type=Path,default=ROOT/'clients/wikipedia-android/harmony')
    args = parser.parse_args()
    if args.discussion_manage and not (args.discussion and args.discussion_draft): parser.error('--discussion-manage requires --discussion --discussion-draft')
    if args.continuous_background and not args.background: parser.error('--continuous-background requires --background')
    if args.natural_background and not args.background: parser.error('--natural-background requires --background')
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
    binary = str(hdc_bin()); bundle = 'org.wikipedia.harmony.baseline'
    report = {'schemaVersion': 1, 'kind': 'shared-client-real-ui-regression', 'platform': 'harmony', 'serial': args.serial, 'agentResult': False, 'steps': [], 'passed': False}
    test_source=Path(__file__).read_bytes();(out/'test-source.py').write_bytes(test_source);report['testSourceSha256']=hashlib.sha256(test_source).hexdigest()
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock,LOCK_EX)
        source_hap=args.project.resolve()/'entry/build/default/outputs/default/entry-default-unsigned.hap'
        hap=out/'subject.hap';shutil.copyfile(source_hap,hap)
        receipt=(args.project.resolve()/'.benchmark-build-receipt.json').read_bytes()
        artifact_hash=hashlib.sha256(hap.read_bytes()).hexdigest();assert any(item['sha256']==artifact_hash for item in json.loads(receipt)['artifacts'])
        report['artifact']={'sha256':artifact_hash,'bytes':hap.stat().st_size};(out/'build-receipt.json').write_bytes(receipt)
        restore=out/'restore.hap';shutil.copyfile(ROOT/'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap',restore)
    def command(*values):
        command_values=('shell',shlex.join(values[1:])) if values[0]=='shell' else values
        result = subprocess.run([binary, '-t', args.serial, *command_values], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=45)
        if result.returncode or '[Fail]' in result.stdout: raise RuntimeError(result.stdout + result.stderr)
        return result.stdout
    def dump(name):
        for attempt in range(5):
            response=command('shell','uitest','dumpLayout');remote=re.search(r'/data/\S+\.json',response)
            if remote:break
            (out/(name+'-dump-warning-'+str(attempt)+'.txt')).write_text(response,encoding='utf8');time.sleep(1)
        if not remote: raise RuntimeError('UI hierarchy unavailable after five attempts')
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
            if 'error-message' in payload: raise AssertionError('Application reported an error; see ' + name)
            time.sleep(1)
        raise AssertionError('Timed out waiting for ' + control)
    def attributes(payload):
        def walk(node):
            yield node.get('attributes', {})
            for child in node.get('children', []): yield from walk(child)
        return list(walk(json.loads(payload)))
    def wait_save_surface(name,allow_downloads=False):
        deadline=time.monotonic()+120
        while time.monotonic()<deadline:
            payload=dump(name);rows=attributes(payload)
            if any(r.get('type')=='TextInput' and r.get('visible')=='true' for r in rows):return payload
            if allow_downloads and any(r.get('id','').startswith('media-download-status-') for r in rows):return payload
            if any(r.get('id')=='error-message' for r in rows):raise AssertionError('Application reported a save error')
            time.sleep(1)
        raise AssertionError('Native save surface did not appear')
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
        
        if len(rows)>1:rows=[r for r in rows if r.get('type')=='Option']
        assert len(rows)==1,(value,len(rows));r=rows[0];x1,y1,x2,y2=map(int,re.findall(r'-?\d+',r['bounds']))
        command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));report['steps'].append({'step':name,'text':value,'bounds':r['bounds'],'realUi':True});time.sleep(1)
    def dismiss_ime(name):
        rows=attributes(dump(name))
        for row in rows:
            if row.get('type')=='Scroll':
                bounds=list(map(int,re.findall(r'-?\d+',row.get('bounds',''))));original=list(map(int,re.findall(r'-?\d+',row.get('origBounds',''))))
                if len(bounds)==4 and len(original)==4 and original[3]-bounds[3]>300:command('shell','uitest','uiInput','keyEvent','2');time.sleep(1);return
    lease=lock_path('ltb-arkts-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock,LOCK_EX)
        try:
            report['install']=command('install','-r',str(hap));command('shell','aa','force-stop',bundle)
            command('shell','aa','start','-b',bundle,'-a','EntryAbility','-U','https://en.wikipedia.org/wiki/'+__import__('urllib.parse',fromlist=['quote']).quote(args.article.replace(' ','_')))
            wait_for('article-web','reader',timeout=100)
            if args.download_controls:
                assert args.media_title,'Select an explicit media title for the controls regression'
                state_path='/data/app/el2/100/base/'+bundle+'/haps/entry/files/media-downloads.json'
                previous=json.loads(command('shell','cat',state_path))
                old=[j for j in previous['jobs'] if j['filename']==args.media_title.removeprefix('File:').replace('_',' ')]
                tap('nav-more','controls-more');tap('media-downloads','controls-existing-downloads')
                for job in old:
                    reveal('media-file-remove-'+job['id'],'remove-owned-cache');tap('media-file-remove-'+job['id'],'remove-owned-cache')
                report['removedOwnCachedTasks']=len(old)
                command('shell','aa','start','-b',bundle,'-a','EntryAbility','-U','https://en.wikipedia.org/wiki/'+__import__('urllib.parse',fromlist=['quote']).quote(args.article.replace(' ','_')))
                wait_for('article-web','controls-reader',timeout=100)
            tap('reader-contents','contents');tap('reader-introduction','introduction')
            tap('reader-lead-image','gallery-open');wait_for('gallery-license','gallery-license',timeout=90)
            title=next(r['text'] for r in attributes(dump('gallery-title')) if r.get('id')=='gallery-title')
            if args.media_title:
                for attempt in range(60):
                    if title.replace('_',' ')==args.media_title.replace('_',' '):break
                    reveal('gallery-next','next-visible');tap('gallery-next','select-media-'+str(attempt));time.sleep(1)
                    title=next(r['text'] for r in attributes(dump('selected-title')) if r.get('id')=='gallery-title')
                assert title.replace('_',' ')==args.media_title.replace('_',' '),'Requested real gallery item was not found'
            report['mediaTitle']=title
            reveal('gallery-save-file','save-visible');tap('gallery-save-file','save-file');time.sleep(.1 if args.download_controls else 4)
            payload=wait_save_surface('save-picker',allow_downloads=True);rows=attributes(payload)
            save_control='gallery-save-file'
            if any(r.get('id','').startswith('media-download-status-') for r in rows):
                native_state=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/media-downloads.json'))
                job=next(j for j in native_state['jobs'] if j['filename']==title.removeprefix('File:').replace('_',' '))
                job_id=job['id'];report['nativeTaskId']=job['taskId'];report['expectedBytes']=job['expectedBytes']
                if args.download_controls:
                    assert job['status'] in ['waiting','downloading'],'Transfer completed before pause could be tested'
                    wait_for('media-file-pause-'+job_id,'pause-visible');tap('media-file-pause-'+job_id,'pause-transfer');wait_for('paused','paused-transfer')
                    first=json.loads(command('shell','cat',state_path))['jobs'][0];time.sleep(2)
                    second=json.loads(command('shell','cat',state_path))['jobs'][0]
                    assert first['status']==second['status']=='paused' and first['received']==second['received']
                    command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                    wait_for('nav-more','paused-cold-home');tap('nav-more','paused-more');tap('media-downloads','paused-downloads');wait_for('media-file-resume-'+job_id,'paused-cold-restored')
                    report['pauseSurvivesColdRestart']=True;tap('media-file-resume-'+job_id,'resume-transfer')
                    tap('media-file-cancel-'+job_id,'cancel-transfer');wait_for('media-file-retry-'+job_id,'cancelled-transfer')
                    cancelled=next(j for j in json.loads(command('shell','cat',state_path))['jobs'] if j['id']==job_id)
                    assert cancelled['status']=='cancelled';report['nativeCancellationPersisted']=True
                    missing=command('shell','stat','-c','%s','/data/app/el2/100/base/'+bundle+'/haps/entry/files/media-downloads/'+job_id+'.bin')
                    assert 'No such file' in missing;report['cancelledOwnedFileRemoved']=True
                    tap('media-file-retry-'+job_id,'retry-transfer')
                    job=json.loads(command('shell','cat',state_path))['jobs'][0]
                    assert job['id']!=job_id and job['taskId']!=report['nativeTaskId'];job_id=job['id'];report['nativeRetryCreatesNewTask']=True

                if args.background_download:
                    report['beforeBackground']=job
                    command('shell','uitest','uiInput','keyEvent','Home');time.sleep(8)
                    command('shell','aa','force-stop',bundle);time.sleep(5)
                    command('shell','aa','start','-b',bundle,'-a','EntryAbility');wait_for('nav-more','background-home');tap('nav-more','background-more');tap('media-downloads','background-downloads')
                    report['backgroundAndProcessRestartExercised']=True
                deadline=time.monotonic()+600
                while time.monotonic()<deadline:
                    rows=attributes(dump('media-download-progress'))
                    save=next((r for r in rows if r.get('id','')=='media-file-save-'+job_id),None)
                    if save:break
                    assert not any(r.get('id','')=='media-download-status-'+job_id and r.get('text','').startswith('failed') for r in rows),'Native media task failed'
                    time.sleep(2)
                assert save,'Download did not finish'
                save_control=save['id'];report['systemDownloadCompleted']=True
                command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                wait_for('nav-more','cold-home');tap('nav-more','cold-more');tap('media-downloads','cold-media-downloads');wait_for(save_control,'cold-ready')
                report['coldDownloadRestored']=True;tap(save_control,'save-downloaded-file');time.sleep(3)
                payload=wait_save_surface('save-picker');rows=attributes(payload)
            command('shell','uitest','screenCap','-p','/data/local/tmp/wiki-media-save.png');command('file','recv','/data/local/tmp/wiki-media-save.png',str(out/'save-picker.png'))
            assert 'error-message' not in payload,'Media download failed'
            report['pickerControls']=[{'id':r.get('id'),'text':r.get('text'),'type':r.get('type')} for r in rows if r.get('visible')=='true' and (r.get('text') or r.get('type')=='TextInput')]
            command('shell','uitest','uiInput','keyEvent','Back')
            wait_for('Media save cancelled','cancelled');report['pickerCancellationReturns']=True
            reveal(save_control,'save-again-visible');tap(save_control,'save-again');time.sleep(3)
            rows=attributes(wait_save_surface('save-again-picker'));inputrow=next(r for r in rows if r.get('type')=='TextInput' and r.get('visible')=='true')
            filename=inputrow['text'];assert filename==title.removeprefix('File:').replace('_',' ')
            original_filename=filename
            name=Path(filename);filename='wiki-'+hashlib.sha256(out.name.encode()).hexdigest()[:10]+name.suffix
            for filename_attempt in range(3):
                x1,y1,x2,y2=map(int,re.findall(r'-?\d+',inputrow['bounds']))
                command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));time.sleep(1)
                command('shell','uitest','uiInput','keyEvent','2072','2017');time.sleep(.5)
                command('shell','uitest','uiInput','keyEvent','2055');time.sleep(.5)
                dump('filename-cleared-'+str(filename_attempt))
                command('shell','uitest','uiInput','text',filename);time.sleep(1)
                rows=attributes(dump('unique-filename-'+str(filename_attempt)))
                inputrow=next(r for r in rows if r.get('type')=='TextInput' and r.get('visible')=='true')
                if inputrow.get('text')==filename:break
            assert inputrow.get('text')==filename,'Native picker filename differs from typed filename'
            keyboard=next((r for r in rows if r.get('id')=='KeyHideKbd' and r.get('visible')=='true'),None)
            if keyboard:
                x1,y1,x2,y2=map(int,re.findall(r'-?\d+',keyboard['bounds']));command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2))
            report['originalSuggestedFilename']=original_filename
            rows=attributes(dump('destination'));assert any(r.get('text')=='将文件保存至 "Download"' for r in rows),'Select the Download destination'
            rows=attributes(dump('confirm-save'));buttons=[r for r in rows if r.get('type')=='Column' and r.get('clickable')=='true' and r.get('visible')=='true' and re.fullmatch(r'\[\d+,\d+\]\[\d+,\d+\]',r.get('bounds',''))]
            buttons=[r for r in buttons if list(map(int,re.findall(r'\d+',r['bounds'])))[1]<300]
            assert len(buttons)==3,'System save toolbar changed';confirm=max(buttons,key=lambda r:int(re.findall(r'\d+',r['bounds'])[0]));x1,y1,x2,y2=map(int,re.findall(r'\d+',confirm['bounds']))
            command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));wait_for('Media file saved','saved',timeout=180)
            remote='/data/service/el2/100/hmdfs/account/files/Docs/Download/'+filename
            sha256=command('shell','sha256sum',remote).split()[0];sha1=command('shell','sha1sum',remote).split()[0];size=int(command('shell','stat','-c','%s',remote).strip())
            import urllib.request,urllib.parse
            api='https://en.wikipedia.org/w/api.php?'+urllib.parse.urlencode({'action':'query','format':'json','formatversion':'2','prop':'imageinfo','iiprop':'sha1|url','titles':title})
            with urllib.request.urlopen(urllib.request.Request(api,headers={'User-Agent':'WikipediaHarmonyMigrationRegression/1.0'}),timeout=60) as response:info=json.load(response)['query']['pages'][0]['imageinfo'][0]
            actual=int(sha1,16);assert actual==int(info['sha1'],16),'Saved file differs from original MediaWiki image SHA-1'
            report['savedOriginal']={'sha256':sha256,'bytes':size,'serverSha1':info['sha1'],'remoteFile':remote,'exactServerBytes':True};report['passed']=True
        except Exception as error:
            report['error']=str(error)
            try:dump('failure')
            except Exception:pass
            raise
        finally:
            command('shell','aa','force-stop',bundle)
            try:command('install','-r',str(restore));report['productionPackageRestored']=True
            finally:(out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__':main()
