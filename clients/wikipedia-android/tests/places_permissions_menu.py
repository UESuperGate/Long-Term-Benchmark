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
    parser.add_argument('--bundle',default='org.wikipedia.harmony.baseline')
    parser.add_argument('--permission',action='store_true')
    parser.add_argument('--location-lifecycle',action='store_true')
    parser.add_argument('--menu-actions',action='store_true')
    parser.add_argument('--directions-only',action='store_true')
    parser.add_argument('--serial', default='127.0.0.1:10178')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--probe', action='store_true');parser.add_argument('--reuse-widget',action='store_true');parser.add_argument('--featured',action='store_true')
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
    parser.add_argument('--project',type=Path,default=ROOT/'clients/wikipedia-android/harmony')
    args = parser.parse_args()
    if args.discussion_manage and not (args.discussion and args.discussion_draft): parser.error('--discussion-manage requires --discussion --discussion-draft')
    if args.continuous_background and not args.background: parser.error('--continuous-background requires --background')
    if args.natural_background and not args.background: parser.error('--natural-background requires --background')
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
    binary = str(hdc_bin()); bundle = args.bundle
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
        result = subprocess.run([binary, '-t', args.serial, *values], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=45)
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
    def snapshot(name):
        payload=dump(name)
        command('shell','uitest','screenCap','-p','/data/local/tmp/wiki-places-check.png')
        command('file','recv','/data/local/tmp/wiki-places-check.png',str(out/(name+'.png')))
        return payload
    lease=lock_path('ltb-arkts-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock,LOCK_EX)
        try:
            if 'control_center_media_card_title' in dump('initial-surface'):command('shell','uitest','uiInput','keyEvent','Back')
            if args.fresh_test_data:
                assert bundle.startswith('org.wikipedia.harmony.integration.places'),'Only isolated Places test packages may reset'
                command('uninstall',bundle)
            report['install']=command('install','-r',str(hap));command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility','--ps','wikiShortcut','places')
            time.sleep(4);payload=dump('started')
            if 'onboarding-skip' in payload:tap('onboarding-skip','skip-introduction')
            wait_for('places-status','places-started');time.sleep(4)
            if args.permission:
                tap('places-location','request-location');time.sleep(2);snapshot('permission-dialog')
                if 'permission_dialog_vertical_button_1' in dump('permission-check'):tap('permission_dialog_vertical_button_1','allow-while-using')
                else:report['permissionPreviouslyAllowed']=True
                time.sleep(20)
                payload=snapshot('location-result');rows=attributes(payload)
                report['locationMessages']=[r.get('text') for r in rows if r.get('id') in ['places-error','places-status']]
                state_path='/data/app/el2/100/base/'+bundle+'/haps/entry/files/places.json'
                report['placesState']=json.loads(command('shell','cat',state_path))
                report['permissionAllowedThroughSystemUi']=True
                report['locationFixed']=report['placesState']['position']['zoom']==15
                report['passed']=report['locationFixed']
                if args.location_lifecycle:
                    assert report['locationFixed'],'Need a real location before lifecycle regression'
                    pid=command('shell','pidof',bundle).strip().split()[0]
                    observed=[]
                    def location_logs(name):
                        raw=command('shell','hilog','-x');lines=[line for line in raw.splitlines() if re.search(r'\s'+re.escape(pid)+r'\s',line) and 'Wikipedia Places:' in line]
                        (out/(name+'.log')).write_text('\n'.join(lines),encoding='utf8')
                        for line in lines:
                            if line not in observed:observed.append(line)
                        (out/'location-events-accumulated.log').write_text('\n'.join(observed),encoding='utf8');return observed
                    before=location_logs('location-foreground');assert any('location subscribed' in line for line in before);assert any('location update received' in line for line in before)
                    command('shell','uitest','uiInput','keyEvent','Home');time.sleep(3);background=location_logs('location-background');assert sum('location unsubscribed' in line for line in background)>=1
                    command('shell','aa','start','-b',bundle,'-a','EntryAbility');wait_for('places-status','location-resumed');time.sleep(6);resumed=location_logs('location-resumed');assert sum('location subscribed' in line for line in resumed)>=2
                    tap('places-back','leave-places');time.sleep(2);closed=location_logs('location-view-closed');assert sum('location unsubscribed' in line for line in closed)>=2
                    report['locationSubscriptionLifecycle']=True;report['compassSubscriptionSupported']=any('compass subscribed' in line for line in closed)

            else:
                tap('places-list-mode','list-mode');rows=attributes(wait_for('places-page-','nearby-list'))
                pages=[r for r in rows if r.get('id','').startswith('places-page-') and r.get('visible')=='true'];assert pages
                state_path='/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'
                initial=json.loads(command('shell','cat',state_path))
                saved_ids={str(e['page']['pageId']) for e in initial['saved']}
                if args.menu_actions:pages=[r for r in pages if r['id'].removeprefix('places-page-') not in saved_ids];assert pages,'Need an unsaved visible page for isolated save/remove regression'
                control=pages[0]['id'];page_id=int(control.removeprefix('places-page-'))
                def reopen_menu(name):
                    wait_for(control,name+'-list')
                    for attempt in range(6):
                        time.sleep(1)
                        result=tap_control(binary,args.serial,control,name,out/(name+'-before-'+str(attempt)+'.json'),action_type='longClick');report['steps'].append(result)
                        if result['performed']:break
                    assert result['performed'],result
                    wait_for('places-copy',name+'-opened')
                result=tap_control(binary,args.serial,control,'long-press',out/'long-press-before.json',action_type='longClick');report['steps'].append(result);assert result['performed'];time.sleep(1)
                rows=attributes(snapshot('context-menu'));ids=[r.get('id') for r in rows if r.get('visible')=='true'];report['menuControls']=ids
                for name in ['places-share','places-new-tab','places-copy','places-directions']:assert name in ids,name
                tap('places-copy','copy-link');wait_for('Article link copied','copied')
                report['longPressMenu']=True;report['copyAcknowledged']=True
                if args.directions_only:
                    reopen_menu('directions-menu');tap('places-directions','directions');time.sleep(2);snapshot('directions-result');report['directionsAttempted']=True
                    reopen_menu('after-directions-menu');tap('places-copy','copy-after-directions');wait_for('Article link copied','copy-after-directions-result');report['menuAfterDirections']=True
                if args.menu_actions:
                    reopen_menu('save-menu');tap('places-save-default','save-default');wait_for('Article saved','saved')
                    state=json.loads(command('shell','cat',state_path));assert any(e['page']['pageId']==page_id and e['listId']==0 for e in state['saved']);report['defaultSavePersisted']=True
                    reopen_menu('choose-list-menu');tap('places-save-list','choose-list');wait_for('save-to-list-0','list-picker');snapshot('list-picker')
                    other=next((item for item in initial['lists'] if item['id']!=0),None);assert other,'Need a second existing test list'
                    tap('save-to-list-'+str(other['id']),'save-second-list');wait_for('Article saved','second-list-saved')
                    state=json.loads(command('shell','cat',state_path));assert {e['listId'] for e in state['saved'] if e['page']['pageId']==page_id}=={0,other['id']};report['multiListSavePersisted']=True
                    reopen_menu('selective-remove-menu');tap('places-remove','choose-remove-lists');wait_for('places-remove-selected','remove-picker');rows=attributes(dump('remove-default-selection'));boxes=[r for r in rows if r.get('id','').startswith('places-remove-list-')];assert boxes and all(r.get('checked')=='false' for r in boxes)
                    tap('places-remove-list-0','select-default-removal');tap('places-remove-selected','remove-selected');wait_for('Article removed from selected lists','removed-selected')
                    state=json.loads(command('shell','cat',state_path));assert {e['listId'] for e in state['saved'] if e['page']['pageId']==page_id}=={other['id']};report['selectiveRemovalPreservesOtherList']=True
                    reopen_menu('move-menu');tap('places-move-list','choose-move');wait_for('transfer-to-0','move-picker');tap('transfer-to-0','move-default');wait_for('Articles moved','moved')
                    state=json.loads(command('shell','cat',state_path));assert {e['listId'] for e in state['saved'] if e['page']['pageId']==page_id}=={0};report['movePersisted']=True
                    reopen_menu('remove-menu');tap('places-remove','remove-saved');wait_for('Article removed from saved lists','removed')
                    state=json.loads(command('shell','cat',state_path));assert not any(e['page']['pageId']==page_id for e in state['saved']);report['removePersisted']=True
                    reopen_menu('new-tab-menu');tap('places-new-tab','open-new-tab');wait_for('Article opened in a background tab','background-tab');wait_for('places-status','background-tab-map');state=json.loads(command('shell','cat',state_path));report['tabsBefore']=len(initial['tabs']);report['tabsAfter']=len(state['tabs']);assert len(state['tabs'])==len(initial['tabs'])+1;assert state['activeTab']==initial['activeTab'];assert state['tabs'][0]['stack'][0]['pageId']==page_id;tap('places-tabs','open-tabs');snapshot('tabs');command('shell','uitest','uiInput','keyEvent','Back');wait_for('places-status','tabs-return');report['backgroundTabPersistedWithoutSwitch']=True
                    reopen_menu('directions-menu');tap('places-directions','directions');time.sleep(2);snapshot('directions-result');report['directionsAttempted']=True
                    reopen_menu('after-directions-menu');tap('places-copy','copy-after-directions');wait_for('Article link copied','copy-after-directions-result');report['menuAfterDirections']=True
                report['passed']=True
        except Exception as error:
            report['error']=str(error)
            try:snapshot('failure')
            except Exception:pass
            raise
        finally:
            try:
                pid=command('shell','pidof',bundle).strip().split()[0];raw=command('shell','hilog','-x');lines=[line for line in raw.splitlines() if re.search(r'\s'+re.escape(pid)+r'\s',line) and 'Wikipedia Places:' in line];(out/'places-native-events.log').write_text('\n'.join(lines),encoding='utf8')
            except Exception:pass
            command('shell','aa','force-stop',bundle)
            if bundle=='org.wikipedia.harmony.baseline':command('install','-r',str(restore));report['productionPackageRestored']=True
            (out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps({k:v for k,v in report.items() if k not in ['steps','menuControls','install']},ensure_ascii=False))
if __name__=='__main__':main()
