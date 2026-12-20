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
    parser.add_argument('--serial', default='127.0.0.1:10178')
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--probe', action='store_true')
    parser.add_argument('--network', action='store_true', help='Also exercise live Wikipedia read-only search, article and save')
    parser.add_argument('--list-bulk',action='store_true',help='Exercise native selection/copy/move/remove and deduplication')
    parser.add_argument('--list-picker-probe',action='store_true',help='Capture the real document export picker for subsequent file roundtrip regression')
    parser.add_argument('--article', default='Earth')
    parser.add_argument('--offline', action='store_true', help='Exercise the durable download queue and restart reading')
    parser.add_argument('--reader-only', action='store_true', help='Inspect live article rendering only')
    parser.add_argument('--reader-features', action='store_true', help='Exercise native lead image, gallery and attribution before downloading')
    parser.add_argument('--offline-gallery', action='store_true', help='After a complete download and process restart, open uncached gallery attribution in offline-reader mode')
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
    if args.discussion_manage and not (args.discussion and args.discussion_draft): parser.error('--discussion-manage requires --discussion --discussion-draft')
    if args.continuous_background and not args.background: parser.error('--continuous-background requires --background')
    if args.natural_background and not args.background: parser.error('--natural-background requires --background')
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
    binary = str(hdc_bin()); bundle = 'org.wikipedia.harmony.baseline'
    report = {'schemaVersion': 1, 'kind': 'shared-client-real-ui-regression', 'platform': 'harmony', 'serial': args.serial, 'agentResult': False, 'steps': [], 'passed': False}
    test_source=Path(__file__).read_bytes();(out/'test-source.py').write_bytes(test_source);report['testSourceSha256']=hashlib.sha256(test_source).hexdigest()
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as build_lock:
        flock(build_lock,LOCK_EX)
        source_hap=ROOT/'clients/wikipedia-android/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap'
        hap=out/'subject.hap';shutil.copyfile(source_hap,hap)
        receipt=(ROOT/'clients/wikipedia-android/harmony/.benchmark-build-receipt.json').read_bytes()
        artifact_hash=hashlib.sha256(hap.read_bytes()).hexdigest();assert any(item['sha256']==artifact_hash for item in json.loads(receipt)['artifacts'])
        report['artifact']={'sha256':artifact_hash,'bytes':hap.stat().st_size};(out/'build-receipt.json').write_bytes(receipt)
    def command(*values):
        result = subprocess.run([binary, '-t', args.serial, *values], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=45)
        if result.returncode: raise RuntimeError(result.stdout + result.stderr)
        return result.stdout
    def dump(name):
        remote = re.search(r'/data/\S+\.json', command('shell', 'uitest', 'dumpLayout'))
        if not remote: raise RuntimeError('UI hierarchy unavailable')
        payload = command('shell', 'cat', remote.group()); (out / (name + '.json')).write_text(payload, encoding='utf-8')
        return payload
    def tap(control, name, text=None):
        wait_for(control,name+'-available')
        for attempt in range(3):
            result = tap_control(binary, args.serial, control, name, out / (name + '-before-'+str(attempt)+'.json'), action_type='inputText' if text is not None else 'click', text_value=text or '', replace_text=text is not None, hide_keyboard=text is not None)
            report['steps'].append(result)
            if result['performed'] or result.get('found'):break
            time.sleep(1)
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
    lease = lock_path('ltb-arkts-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16])
    with lease.open('a+') as lock:
        flock(lock, LOCK_EX)
        try:
            if args.fresh_test_data:
                report['freshTestData'] = command('uninstall', bundle)
            installed = command('install', '-r', str(hap)); report['install'] = installed
            if 'successfully' not in installed.lower(): raise RuntimeError(installed)
            command('shell', 'aa', 'force-stop', bundle)
            report['launch'] = command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
            deadline = time.monotonic() + 45
            initial = ''
            while time.monotonic() < deadline:
                time.sleep(1)
                initial = dump('01-launch')
                if 'home-search' in initial or 'error-message' in initial: break
            if args.probe:
                print(json.dumps({'hasHome': 'home-search' in initial, 'hasError': 'error-message' in initial, 'evidence': str(out)}))
                return
            assert 'home-search' in initial and 'error-message' not in initial, 'Application initialization failed'
            if args.sync_auth_guard:
                tap('nav-saved','sync-guard-saved');tap('reading-sync','sync-guard-open');tap('reading-sync-enable','sync-guard-enable');click_text('Enable','sync-guard-confirm',dialog=True)
                wait_for('Sign in with a permanent Wikipedia account','sync-guard-rejected',timeout=90)
                library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))
                assert not library.get('readingSync',{}).get('enabled',False)
                report['readingSyncAnonymousGuard']={'rejected':True,'enabled':False,'serverWrites':False}
                tap('nav-explore','sync-guard-return')
            if args.explore:
                payload=wait_for('feed-loaded-date','explore-loaded',timeout=100)
                loaded=next(row['text'] for row in attributes(payload) if row.get('id')=='feed-loaded-date')
                card=next(row['id'] for row in attributes(payload) if row.get('id','').startswith('feed-card-') and row['id'].endswith('-featured'))
                target='feed-open-'+card[len('feed-card-'):]+'-0'
                reveal(target,'explore-featured');tap(target,'explore-open-featured');wait_for('article-web','explore-reader');verify_reader('explore-reader')
                tap('nav-explore','explore-return');reveal('feed-customize','explore-customize-visible');tap('feed-customize','explore-customize')
                tap('feed-toggle-news','explore-hide-news');tap('feed-up-popular','explore-reorder')
                library_path='/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'
                preferences=json.loads(command('shell','cat',library_path))['feedPreferences']
                assert preferences[0]['kind']=='popular' and not next(p for p in preferences if p['kind']=='news')['enabled']
                tap('feed-settings-done','explore-customize-done')
                command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');wait_for('home-search','explore-restarted')
                assert json.loads(command('shell','cat',library_path))['feedPreferences']==preferences
                reveal('feed-customize','explore-reset-visible');tap('feed-customize','explore-reset-open');reveal('feed-reset','explore-reset-button');tap('feed-reset','explore-reset');tap('feed-settings-done','explore-reset-done')
                reveal('feed-date','explore-date-visible');tap('feed-date','explore-history-date','2026-02-04');tap('feed-refresh','explore-history-load')
                wait_for('2026-02-04 Ã‚Â· en','explore-history-loaded',timeout=100)
                command('shell','uitest','screenCap','-p','/data/local/tmp/wikipedia-explore.png');command('file','recv','/data/local/tmp/wikipedia-explore.png',str(out/'explore.png'))
                report['explore']={'loaded':loaded,'featuredReader':True,'visibilityAndOrderPersisted':True,'historicalDate':'2026-02-04'}
            if args.offline:
                title = args.article
                if args.background:
                    tap('nav-more', 'background-settings-more'); tap('settings', 'background-settings')
                    settings=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))['settings']
                    if not settings.get('downloadWifiOnly',False):tap('download-wifi-only', 'background-wifi-restrict')
                    tap('save-settings', 'background-settings-save')
                tap('nav-search', 'offline-search'); tap('search-input', 'offline-query', title)
                wait_for('article-en-' + title, 'offline-results'); tap('article-en-' + title, 'offline-open')
                wait_for('article-web', 'offline-reader'); verify_reader('online-reader')
                if args.reader_features:
                    tap('reader-contents','gallery-return-top');tap('reader-introduction','gallery-introduction');wait_for('reader-lead-image','gallery-top-visible')
                    tap('reader-lead-image', 'gallery-lead-open')
                    wait_for('gallery-image', 'gallery-open')
                    wait_for('gallery-license', 'gallery-attribution', timeout=90)
                    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-gallery.png')
                    command('file', 'recv', '/data/local/tmp/wikipedia-gallery.png', str(out / 'gallery.png'))
                    tap('gallery-next', 'gallery-next'); wait_for('gallery-license', 'gallery-next-attribution', timeout=90)
                    tap('image-close', 'gallery-close'); wait_for('article-web', 'gallery-return-reader')
                    report['galleryAttribution'] = True
                if args.references:
                    for attempt in range(10):
                        rows = attributes(dump('reference-search-' + str(attempt)))
                        references = [row for row in rows if re.fullmatch(r'\[[0-9]+\]', row.get('text', '')) and row.get('visible') == 'true']
                        if references: break
                        web = next(row for row in rows if row.get('id') == 'article-web')
                        x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', web['bounds']))
                        command('shell', 'uitest', 'uiInput', 'swipe', str((x1+x2)//2), str(y2-80), str((x1+x2)//2), str(y1+120), '600')
                    assert references, 'No visible citation found in the real article'
                    reference = references[0]; x1, y1, x2, y2 = map(int, re.findall(r'-?\d+', reference['bounds']))
                    command('shell', 'uitest', 'uiInput', 'click', str((x1+x2)//2), str((y1+y2)//2))
                    report['steps'].append({'step':'open-inline-reference','realUi':True,'text':reference['text'],'bounds':reference['bounds']})
                    wait_for('Reference ', 'reference-dialog')
                    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-reference.png')
                    command('file', 'recv', '/data/local/tmp/wikipedia-reference.png', str(out / 'reference.png'))
                    command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back'); time.sleep(1)
                    closed = dump('reference-closed'); assert 'article-web' in closed and 'Reference ' not in closed
                    report['referenceDialog'] = True
                if args.edit_preview:
                    tap('reader-more', 'preview-more'); tap('reader-edit', 'preview-edit')
                    wait_for('edit-source', 'preview-source')
                    preview_text = "'''Wikipedia migration preview 20261210'''\n\nPreview only; no edit is published."
                    tap('edit-source', 'preview-draft-input', preview_text)
                    tap('edit-preview', 'preview-render'); wait_for('edit-preview-web', 'preview-web')
                    wait_for('Wikipedia migration preview 20261210', 'preview-rendered-text', timeout=90)
                    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-preview.png')
                    command('file', 'recv', '/data/local/tmp/wikipedia-preview.png', str(out / 'preview.png'))
                    tap('preview-back', 'preview-back-to-source'); wait_for('Wikipedia migration preview 20261210', 'preview-source-retained')
                    command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back'); wait_for('article-web', 'preview-return-reader')
                    library = json.loads(command('shell', 'cat', '/data/app/el2/100/base/' + bundle + '/haps/entry/files/library.json'))
                    draft = next(d for d in library['drafts'] if d['page']['title'] == title)
                    assert draft['text'] == preview_text and draft['baseRevision'] > 0
                    report['editPreview'] = {'liveEndpoint':True,'draftRetained':True,'published':False}
                if args.section_edit:
                    if 'reader-edit-section' not in dump('section-edit-entry'): tap('reader-more','section-edit-menu')
                    tap('reader-edit-section','section-edit-list');wait_for('edit-section-0','section-edit-list-loaded')
                    tap('edit-section-0','section-edit-introduction');wait_for('edit-source','section-edit-source')
                    original=next(row.get('text','') for row in attributes(dump('section-source-loaded')) if row.get('id')=='edit-source')
                    assert len(original)>100 and 'Lovelace' in original
                    tap('edit-source','section-edit-draft',"'''Local section preview'''\n\nDo not publish.")
                    tap('edit-preview','section-edit-preview');wait_for('Local section preview','section-preview-rendered',timeout=90)
                    tap('preview-back','section-edit-back');tap('keep-draft','section-edit-keep')
                    library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))
                    draft=next(d for d in library['drafts'] if d.get('section')=='0' and d['page']['title']==title)
                    assert draft['baseRevision']>0 and draft['text'].startswith("'''Local section")
                    command('shell','uitest','uiInput','keyEvent','Back');wait_for('article-web','section-return-reader')
                    report['sectionEdit']={'liveSource':True,'section':'0','separateDraft':True,'preview':True,'published':False}
                if args.contributions:
                    tap('nav-more','contribution-more');tap('contributions','contribution-open');tap('contribution-user','contribution-username','Jay.addison');tap('contributions-load','contribution-load')
                    wait_for('activity-page-','contribution-reference-user');dump('contribution-reference-rows')
                    report['referenceContributions']={'user':'Jay.addison','realUi':True}
                    tap('contribution-user','contribution-paging-user','ClueBot NG');tap('contributions-load','contribution-paging-load')
                    wait_for('50 changes','contribution-first-page');tap('activity-more','contribution-next-page');wait_for('100 changes','contribution-second-page')
                    tap('activity-search','contribution-filter','no-such-title-20261210');wait_for('0 changes','contribution-filter-empty')
                    tap('activity-search','contribution-clear-filter','');wait_for('100 changes','contribution-filter-restored')
                    rows=attributes(dump('contribution-diff-target'));page_id=next(row['id'] for row in rows if row.get('id','').startswith('activity-page-'));target=page_id.replace('activity-page-','activity-diff-');reveal(target,'contribution-diff-visible')
                    tap(target,'contribution-diff-open');wait_for('revision-diff-title','contribution-diff-loaded');tap('diff-back','contribution-diff-back');wait_for('contribution-user','contribution-list-return')
                    report['contributions']={'user':'ClueBot NG','pagination':[50,100],'search':True,'revisionDiff':True}
                    tap('nav-search','contribution-reader-search');tap('search-input','contribution-reader-query',title);wait_for('article-en-'+title,'contribution-reader-results');tap('article-en-'+title,'contribution-reader-open');wait_for('article-web','contribution-reader-restored')
                if args.discussion:
                    if 'reader-discussion' not in dump('discussion-entry'): tap('reader-more', 'discussion-more')
                    tap('reader-discussion', 'discussion-open'); wait_for('talk-title', 'discussion-loaded')
                    if args.discussion_draft:
                        tap('talk-archives', 'discussion-archives-open'); wait_for('talk-archive-title', 'discussion-archives-loaded')
                        command('shell','uitest','uiInput','keyEvent','Back'); wait_for('talk-title','discussion-archives-return')
                        tap('talk-new-topic','discussion-new-topic'); tap('talk-subject','discussion-subject','Local migration draft')
                        tap('talk-message','discussion-message','This is a local regression draft. Do not publish.')
                        tap('talk-save-draft','discussion-save-draft'); wait_for('Discussion draft saved','discussion-draft-saved')
                        tap('talk-message','discussion-background-message','Background-saved local draft. Do not publish.')
                        command('shell','uitest','uiInput','keyEvent','Home')
                        deadline=time.monotonic()+15
                        while time.monotonic()<deadline:
                            library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))
                            if any(d['text']=='Background-saved local draft. Do not publish.' for d in library.get('talkDrafts',[])): break
                            time.sleep(.5)
                        else: raise AssertionError('Discussion draft was not saved on background transition')
                        command('shell','aa','start','-a','EntryAbility','-b',bundle); wait_for('talk-message','discussion-background-resume')
                        tap('talk-message','discussion-restore-test-message','This is a local regression draft. Do not publish.')
                        if args.discussion_manage:
                            tap('talk-preview','discussion-preview');wait_for('This is a local regression draft.','discussion-preview-rendered',timeout=90)
                            tap('preview-back','discussion-preview-back');wait_for('talk-message','discussion-preview-retained')
                        command('shell','uitest','uiInput','keyEvent','Back'); wait_for('talk-title','discussion-draft-return')
                        tap('talk-new-topic','discussion-reopen-draft'); wait_for('This is a local regression draft. Do not publish.','discussion-draft-restored')
                        tap('talk-templates','discussion-saved-messages'); tap('talk-template-new','discussion-template-new')
                        subject='Saved message '+out.name
                        tap('talk-template-subject','discussion-template-subject',subject)
                        tap('talk-template-message','discussion-template-message','Reusable local message. Do not publish.')
                        tap('talk-template-save','discussion-template-save'); wait_for(subject,'discussion-template-saved')
                        library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))
                        template=next(item for item in library['talkTemplates'] if item['subject']==subject)
                        if args.discussion_manage:
                            tap('talk-template-new','template-second-new');tap('talk-template-subject','template-second-subject','Second '+out.name)
                            tap('talk-template-message','template-second-body','Second local saved message.');tap('talk-template-save','template-second-save')
                            key=str(template['id']); reveal('talk-template-edit-'+key,'template-edit-reveal');tap('talk-template-edit-'+key,'template-edit')
                            tap('talk-template-message','template-edit-body','Edited reusable local message. Do not publish.');tap('talk-template-save','template-edit-save')
                            reveal('talk-template-down-'+key,'template-down-reveal');tap('talk-template-down-'+key,'template-down')
                            library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))
                            assert next(t for t in library['talkTemplates'] if t['id']==template['id'])['message']=='Edited reusable local message. Do not publish.'
                            assert sorted(library['talkTemplates'],key=lambda t:t['order'])[-1]['id']==template['id']
                            reveal('talk-template-select-all','template-select-reveal');tap('talk-template-select-all','template-select-all');tap('talk-template-delete-selected','template-bulk-delete');click_text('Delete','template-confirm-delete',dialog=True)
                            wait_for('talk-template-undo','template-deleted');tap('talk-template-undo','template-undo')
                            restored=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))
                            assert sorted(restored['talkTemplates'],key=lambda t:t['id'])==sorted(library['talkTemplates'],key=lambda t:t['id'])
                            tap('talk-template-examples','template-examples');wait_for('Vandalism warning','template-examples-loaded')
                            reveal('talk-example-1','template-example-reveal');tap('talk-example-1','template-example-customize');wait_for('{{{username}}}','template-example-placeholders')
                            command('shell','uitest','uiInput','keyEvent','Back');wait_for('talk-template-new','template-example-return')
                            report['discussionTemplateManagement']={'examples':True,'edit':True,'reorder':True,'bulkDeleteUndo':True,'published':False}
                        reveal('talk-template-use-'+str(template['id']),'discussion-template-use-reveal');tap('talk-template-use-'+str(template['id']),'discussion-template-use')
                        wait_for('Edited reusable local message. Do not publish.' if args.discussion_manage else 'Reusable local message. Do not publish.','discussion-template-inserted')
                        tap('talk-subject','discussion-restore-subject','Local migration draft')
                        tap('talk-message','discussion-restore-message','This is a local regression draft. Do not publish.')
                        command('shell','uitest','uiInput','keyEvent','Back'); wait_for('talk-title','discussion-draft-second-return')
                        library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))
                        draft=next(d for d in library['talkDrafts'] if d['subject']=='Local migration draft')
                        assert draft['text']=='This is a local regression draft. Do not publish.' and not draft['commentId']
                        report['discussionDraft']={'persisted':True,'backgroundSaved':True,'reopened':True,'templates':True,'archives':True,'published':False}
                    wait_for('talk-topic-0', 'discussion-topic'); tap('talk-topic-0', 'discussion-read')
                    wait_for('talk-back', 'discussion-thread')
                    wait_for('Add new text under old text.', 'discussion-header-rendered')
                    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-talk.png')
                    command('file', 'recv', '/data/local/tmp/wikipedia-talk.png', str(out / 'discussion.png'))
                    tap('talk-back', 'discussion-return-topics')
                    tap('talk-topic-1', 'discussion-read-topic'); wait_for('talk-web', 'discussion-replies')
                    time.sleep(2); dump('discussion-replies-rendered')
                    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-talk.png')
                    command('file', 'recv', '/data/local/tmp/wikipedia-talk.png', str(out / 'discussion-replies.png'))
                    if args.discussion_manage:
                        tap('talk-expand','discussion-collapse');wait_for('Expand replies','discussion-collapsed')
                        tap('talk-expand','discussion-expand');wait_for('Collapse replies','discussion-expanded')
                        for attempt in range(20):
                            rows=attributes(dump('discussion-reply-search-'+str(attempt)))
                            replies=[row for row in rows if row.get('text','').startswith('Reply to ') and row.get('visible')=='true' and row.get('clickable')=='true']
                            if replies: break
                            web=next(row for row in rows if row.get('id')=='talk-web');x1,y1,x2,y2=map(int,re.findall(r'-?\d+',web['bounds']))
                            command('shell','uitest','uiInput','swipe',str((x1+x2)//2),str(y2-120),str((x1+x2)//2),str(y1+120),'600')
                        assert replies,'No visible per-comment reply link'
                        click_text(replies[0]['text'],'discussion-individual-reply');wait_for('Reply to discussion','discussion-reply-compose')
                        tap('talk-message','discussion-individual-draft','Local reply draft. Do not publish.');tap('talk-save-draft','discussion-individual-save')
                        library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))
                        assert any(d['commentId'] and d['text']=='Local reply draft. Do not publish.' for d in library['talkDrafts'])
                        command('shell','uitest','uiInput','keyEvent','Back');wait_for('talk-web','discussion-individual-return')
                        report['discussionReplyControls']={'collapseExpand':True,'individualReplyDraft':True,'published':False}
                    tap('talk-back', 'discussion-return-from-replies')
                    wait_for('Mark as unread', 'discussion-read-marker')
                    tap('talk-search', 'discussion-filter', 'no-such-discussion-20261210')
                    wait_for('No matching topics', 'discussion-empty-filter')
                    command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
                    if 'article-web' not in dump('discussion-after-back'): command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
                    wait_for('article-web', 'discussion-return-reader')
                    report['discussion'] = {'liveEndpoint':True,'threadRead':True,'search':True,'published':False}
                if args.revision_diff:
                    if 'reader-revisions' not in dump('revisions-entry-state'): tap('reader-more', 'revisions-more-menu')
                    tap('reader-revisions', 'revision-history-open'); wait_for('30 revisions loaded', 'revision-first-page')
                    tap('revisions-more', 'revision-next-page'); wait_for('60 revisions loaded', 'revision-next-page-loaded')
                    rows = attributes(dump('revision-diff-target'))
                    target = next(row['id'] for row in rows if row.get('id', '').startswith('revision-diff-') and row.get('visible') == 'true')
                    tap(target, 'revision-compare'); wait_for('revision-diff-title', 'revision-comparison')
                    command('shell', 'uitest', 'screenCap', '-p', '/data/local/tmp/wikipedia-diff.png')
                    command('file', 'recv', '/data/local/tmp/wikipedia-diff.png', str(out / 'revision-diff.png'))
                    tap('diff-back', 'revision-compare-back'); command('shell', 'uitest', 'uiInput', 'keyEvent', 'Back')
                    wait_for('article-web', 'revision-return-reader'); report['revisionDiff'] = {'pagination':True,'liveCoreRest':True}
                tap('reader-find', 'find-open'); tap('reader-find-input', 'find-text', title.split()[0])
                payload = wait_for('reader-find-count', 'find-matches')
                time.sleep(2); payload = dump('find-matches-final')
                assert re.search(r'"text"\s*:\s*"[1-9][0-9]* / [1-9][0-9]*"', payload), 'Find in article produced no matches'
                tap('reader-find-next', 'find-next'); tap('reader-find', 'find-close')
                tap('reader-contents', 'contents-open'); wait_for('reader-section-0', 'contents-visible'); tap('reader-section-0', 'contents-navigate')
                wait_for('article-web', 'section-reader')
                tap('save-article', 'offline-save'); tap('save-to-list-0', 'offline-save-list'); wait_for('Article saved', 'offline-saved')
                tap('nav-more', 'offline-more'); tap('offline-downloads', 'downloads-open')
                payload = dump('downloads-initial')
                if args.background:
                    reveal('download-status-'+title,'background-target')
                    assert 'Waiting for Wi-Fi' in wait_for('Waiting for Wi-Fi', 'background-waiting'), 'Wi-Fi restriction was not enforced'
                    remote_index = '/data/app/el2/100/base/' + bundle + '/haps/entry/files/offline.json'
                    initial_index = json.loads(command('shell', 'cat', remote_index))
                    pending = next(j for j in initial_index['jobs'] if j['document']['page']['title'] == title)
                    assert pending['status'] == 'waiting' and not any(r['record'] for r in pending['resources'])
                    (out / 'background-before.json').write_text(json.dumps(initial_index, indent=2), encoding='utf8')
                    tap('nav-more', 'background-unrestrict-more'); tap('settings', 'background-unrestrict-settings')
                    tap('download-wifi-only', 'background-unrestrict'); tap('save-settings', 'background-unrestrict-save')
                    command('shell', 'uitest', 'uiInput', 'keyEvent', 'Home')
                    dump('background-home')
                    # Native diagnostic delivery documented by Huawei. It invokes the
                    # OS extension callback; it is not a product/test reducer hook.
                    while time.time() * 1000 < pending.get('nextAttempt', 0) + 1000: time.sleep(1)
                    started=time.monotonic()
                    trigger = 'Waiting for native dataTransfer; no callback trigger sent.' if args.continuous_background else ('Waiting for natural OS WorkScheduler delivery; no callback trigger sent.' if args.natural_background else command('shell', 'hidumper', '-s', '1904', '-a', '-t ' + bundle + ' DownloadWorker'))
                    (out / 'background-trigger.txt').write_text(trigger, encoding='utf8')
                    deadline = time.monotonic() + (45*60 if args.natural_background else (600 if args.continuous_background else 180))
                    while time.monotonic() < deadline:
                        current_index = json.loads(command('shell', 'cat', remote_index))
                        current_job = next(j for j in current_index['jobs'] if j['document']['page']['title'] == title)
                        if current_job['status'] == 'ready': break
                        time.sleep(3)
                    logs = command('shell', 'hilog', '-x')
                    (out / 'background-worker.log').write_text('\n'.join(line for line in logs.splitlines() if 'Wikipedia DownloadWorker' in line or 'Wikipedia continuous download' in line), encoding='utf8')
                    (out / 'background-after.json').write_text(json.dumps(current_index, indent=2), encoding='utf8')
                    assert current_job['status'] == 'ready', 'OS background worker did not complete the queue'
                    if args.continuous_background:
                        assert 'Wikipedia continuous download started' in logs,'No native continuous-transfer execution evidence'
                        report['continuousTransfer']={'realOsService':True,'callbackInjected':False,'homeWhileDownloading':True,'elapsedSeconds':round(time.monotonic()-started,2)}
                    else:
                        assert 'Wikipedia DownloadWorker acquired queue lease' in logs,'No native background-worker execution evidence'
                        report['backgroundWorker']={'nativeCallback':True,'trigger':'natural OS scheduling' if args.natural_background else 'OS hidumper documented callback delivery','noForegroundReader':True,'elapsedSeconds':round(time.monotonic()-started,2)}
                elif 'download-cancel-' + title in payload:
                    try:
                        tap('download-cancel-' + title, 'download-cancel'); wait_for('cancelled', 'download-cancelled')
                        tap('download-retry-' + title, 'download-retry'); report['cancelRetryExercised'] = True
                    except AssertionError:
                        raced = dump('download-cancel-race')
                        if 'reader-offline' in raced:
                            tap('nav-more', 'cancel-race-more'); tap('offline-downloads', 'cancel-race-downloads')
                            raced = dump('cancel-race-ready')
                        if 'download-read-' + title not in raced: raise
                        report['cancelRetryExercised'] = False
                        report['cancelRace'] = 'Download completed before the cancel control was operated'
                command('shell', 'aa', 'force-stop', bundle)
                command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility'); wait_for('home-search', 'download-restart')
                tap('nav-more', 'download-restart-more'); tap('offline-downloads', 'download-restart-open')
                deadline = time.monotonic() + 1200
                while time.monotonic() < deadline:
                    manifest=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/offline.json'))
                    active=next(job for job in manifest['jobs'] if job['document']['page']['title']==title)
                    dump('download-progress')
                    if active['status']=='ready':break
                    if active['status']=='failed' and not active.get('nextAttempt'):raise AssertionError('Download failed: '+active.get('error',''))
                    time.sleep(4)
                else:raise AssertionError('Download did not complete in 20 minutes')
                reveal('download-read-'+title,'download-complete-visible')
                remote = '/data/app/el2/100/base/' + bundle + '/haps/entry/files/'
                manifest = json.loads(command('shell', 'cat', remote + 'offline.json'))
                (out / 'offline-manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding='utf8')
                job = next(j for j in manifest['jobs'] if j['document']['page']['title'] == title)
                assert job['status'] == 'ready' and len(job['resources']) > 3
                objects = []
                for resource in job['resources']:
                    record = resource['record']; assert record and re.fullmatch('[a-f0-9]{64}', record['key'])
                    digest = command('shell', 'sha256sum', remote + 'offline-resources/' + record['key']).split()[0]
                    assert digest == record['key'], 'Native resource digest mismatch'
                    objects.append({k: record[k] for k in ['url', 'key', 'bytes', 'mime']})
                report['nativeResources'] = {'count': len(objects), 'bytes': sum(r['bytes'] for r in objects), 'allHashesVerified': True}
                (out / 'resource-inventory.json').write_text(json.dumps(objects, indent=2), encoding='utf8')
                command('shell', 'aa', 'force-stop', bundle)
                command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility'); wait_for('home-search', 'saved-restart')
                tap('nav-saved', 'saved-restart-open'); tap('list-0', 'saved-default-open'); tap('saved-en-' + title, 'saved-offline-read')
                wait_for('reader-offline', 'reading-offline-marker'); verify_reader('downloaded-reader')
                if args.offline_gallery:
                    metadata=[item for item in objects if '/w/api.php?' in item['url'] and 'prop=imageinfo&' in item['url']]
                    assert job.get('resourceSchema',0)>=2 and metadata,'Download lacks durable gallery metadata'
                    tap('reader-contents','offline-gallery-contents');tap('reader-introduction','offline-gallery-introduction')
                    wait_for('reader-lead-image','offline-gallery-top');tap('reader-lead-image','offline-gallery-open')
                    wait_for('gallery-image','offline-gallery-image');wait_for('gallery-license','offline-gallery-license',timeout=90)
                    command('shell','uitest','screenCap','-p','/data/local/tmp/wikipedia-offline-gallery.png')
                    command('file','recv','/data/local/tmp/wikipedia-offline-gallery.png',str(out/'offline-gallery.png'))
                    tap('gallery-next','offline-gallery-next');wait_for('gallery-license','offline-gallery-next-license',timeout=90)
                    report['offlineGallery']={'metadataObjects':len(metadata),'leadAndNextAttribution':True,'earlierGalleryVisitInThisRun':False}
                    tap('image-close','offline-gallery-close');wait_for('reader-offline','offline-gallery-return')
                report['scenarios'] = ['mobile-html-reader', 'native-find-in-page', 'contents-navigation', 'process-restart-download-state', 'native-resource-sha256', 'cached-reader-after-restart']
                report['networkDisabled'] = False
                report['passed'] = True; return
            if args.reader_only:
                tap('nav-search', 'reader-search'); tap('search-input', 'reader-query', 'Earth')
                wait_for('article-en-Earth', 'reader-results'); tap('article-en-Earth', 'reader-open')
                wait_for('article-web', 'reader-container'); verify_reader('reader')
                report['passed'] = True; report['scenario'] = 'live-article-rendering'; return
            tap('nav-saved', '02-saved'); tap('new-list', '03-new-list')
            name = 'Science ' + str(int(time.time()))
            tap('list-name', '04-name', name); tap('list-description', '05-description', 'Shared baseline regression')
            tap('save-list', '06-create')
            assert name in dump('07-list-created'), 'New list missing from visible UI'
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility'); time.sleep(2)
            tap('nav-saved', '08-saved-after-restart')
            assert name in dump('09-persistence'), 'Reading list lost after process restart'
            tap('nav-more', '10-more'); tap('settings', '11-settings')
            tap('settings-language', '12-language', 'de'); tap('save-settings', '13-save-settings')
            assert 'Settings saved' in dump('14-settings-saved')
            command('shell', 'aa', 'force-stop', bundle)
            command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility'); time.sleep(2)
            tap('nav-more', '15-more-after-restart'); tap('settings', '16-settings-after-restart')
            assert '"text":"de"' in dump('17-language-persistence').replace(' ', ''), 'Language setting lost'
            tap('settings-language', '18-invalid-language', '../en'); tap('save-settings', '19-invalid-save')
            assert 'Invalid Wikipedia language code' in dump('20-validation')
            tap('settings-language', '21-restore-language', 'en'); tap('save-settings', '22-restore-settings')
            if args.network:
                tap('nav-search', '23-search'); tap('search-input', '24-query', 'Earth')
                wait_for('article-en-Earth', '25-results')
                tap('article-en-Earth', '26-open')
                wait_for('article-web', '27-article')
                verify_reader('27-article')
                tap('save-article', '28-save'); tap('save-to-list-0', '29-save-default')
                wait_for('Article saved', '30-saved')
                tap('nav-history', '31-history')
                assert 'Earth' in dump('32-visited'), 'Opened article missing from history'
                command('shell', 'aa', 'force-stop', bundle)
                command('shell', 'aa', 'start', '-b', bundle, '-a', 'EntryAbility')
                wait_for('home-search', '33-restart')
                tap('nav-saved', '34-saved'); tap('list-0', '35-default-list')
                assert 'Earth' in dump('36-saved-persistence'), 'Saved article lost after restart'
                tap('nav-history', '37-history-after-restart')
                assert 'article-en-Earth' in dump('38-history-persistence'), 'History lost after restart'
                report['liveReadOnlyNetwork'] = True
                if args.list_bulk:
                    tap('nav-saved','bulk-lists')
                    rows=attributes(dump('bulk-destination'));destination=next(row['id'] for row in rows if row.get('text')==name and row.get('id','').startswith('list-')).split('-')[-1]
                    tap('list-0','bulk-source');tap('list-select','bulk-select');reveal('select-en-Earth','bulk-select-visible');tap('select-en-Earth','bulk-select-earth');reveal('list-copy','bulk-copy-visible');tap('list-copy','bulk-copy');tap('transfer-to-'+destination,'bulk-copy-destination')
                    library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'))
                    copied=[row for row in library['saved'] if row['listId']==int(destination) and row['page']['title']=='Earth'];assert len(copied)==1
                    tap('nav-saved','bulk-return-lists');tap('list-'+destination,'bulk-open-copy');tap('list-select','bulk-select-copy');tap('list-select-all','bulk-select-all');tap('list-move','bulk-move');tap('transfer-to-0','bulk-move-default')
                    library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'));assert not [row for row in library['saved'] if row['listId']==int(destination)];assert len([row for row in library['saved'] if row['listId']==0 and row['page']['title']=='Earth'])==1
                    tap('nav-saved','bulk-second-lists');tap('list-0','bulk-second-source');tap('list-select','bulk-second-select');reveal('select-en-Earth','bulk-second-visible');tap('select-en-Earth','bulk-second-earth');reveal('list-copy','bulk-second-copy-visible');tap('list-copy','bulk-second-copy');tap('transfer-to-'+destination,'bulk-second-target')
                    tap('nav-saved','bulk-remove-lists');tap('list-'+destination,'bulk-remove-list');tap('list-select','bulk-remove-select');tap('list-select-all','bulk-remove-all');tap('list-remove-selected','bulk-remove-confirm');click_text('Remove','bulk-remove',dialog=True)
                    command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');wait_for('home-search','bulk-restart')
                    library=json.loads(command('shell','cat','/data/app/el2/100/base/'+bundle+'/haps/entry/files/library.json'));assert not [row for row in library['saved'] if row['listId']==int(destination)];assert len([row for row in library['saved'] if row['listId']==0 and row['page']['title']=='Earth'])==1
                    report['bulkReadingLists']={'realUi':True,'copy':True,'moveDeduplicates':True,'removeSelected':True,'restart':True}
                if args.list_picker_probe:
                    tap('nav-saved','file-lists');tap('export-lists','file-export');time.sleep(3);dump('file-export-picker')
                    command('shell','uitest','screenCap','-p','/data/local/tmp/wikipedia-file-picker.png');command('file','recv','/data/local/tmp/wikipedia-file-picker.png',str(out/'file-picker.png'))
                    report['pickerProbe']=True;report['passed']=False;return
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
            try: dump('failure')
            except Exception: pass
            raise
        finally:
            (out / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
            command('shell', 'aa', 'force-stop', bundle)
    print(json.dumps(report, ensure_ascii=False))

if __name__ == '__main__': main()
