"""Native Saved candidate smoke; no benchmark case acceptance or direct state seeding."""
import argparse
import hashlib
import json
import re
import shlex
import shutil
import subprocess
import sys
import time
from pathlib import Path
import psutil

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_filelock import LOCK_EX, LOCK_UN, flock, lock_path
from ltb_paths import hdc_bin
from ltb_arkts_ui import tap_control
from task04_gateway_host import GatewaySession
from task04_hdc_mapping import create_reverse, remove_reverse


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--serial', default='127.0.0.1:15555')
    parser.add_argument('--role', choices=['base','final'], default='final')
    parser.add_argument('--article-fixture', type=Path)
    parser.add_argument('--verify-download-intent',action='store_true')
    parser.add_argument('--verify-independent-sort',action='store_true')
    parser.add_argument('--verify-scoped-undo',action='store_true')
    parser.add_argument('--verify-default-only',action='store_true')
    parser.add_argument('--verify-backoff-service',type=Path)
    parser.add_argument('--real-gateway',action='store_true')
    args = parser.parse_args()
    out = args.evidence.resolve()
    out.mkdir(parents=True, exist_ok=False)
    project = args.project.resolve()
    bundle = 'org.wikipedia.harmony.integration.task04'+args.role
    assert bundle in (project/'AppScope/app.json5').read_text(encoding='utf8'), 'Unexpected candidate bundle'
    binary = str(hdc_bin())
    report = {'kind':'native-ui-smoke-only','passed':False,'steps':[], 'behaviors':{},
              'taskBindingsChanged':False,'agentResultStarted':False,'fullClientParity':False}
    report['role']=args.role
    service=None
    gateway=None
    gateway_reverse_created=False
    gateway_mapping=None
    if args.real_gateway:
        assert not args.verify_backoff_service
        binding=json.loads((project/'integration-source-binding.json').read_text(encoding='utf8'))
        assert binding['origin']=='http://127.0.0.1:52216' and binding['productProfile']=='task04_final'
        report['realGatewayRequested']=True
    if args.verify_backoff_service:
        service=json.loads((args.verify_backoff_service/'service.json').read_text())
        assert service['networkMockOnly']
        binding=json.loads((project/'integration-source-binding.json').read_text())
        assert binding['networkMockOnly'] and binding['queueClockSchedulerUnmodified']
        shutil.copy2(project/'integration-source-binding.json',out/'integration-source-binding.json')
        report['networkMockOnly']=True
        report['naturalSchedulerAcceptance']=False
    shutil.copy2(Path(__file__),out/'test-source.py')
    if args.real_gateway:
        shutil.copy2(Path(__file__).with_name('task04_hdc_mapping.py'),out/'reverse-mapping-source.py')
        shutil.copy2(Path(__file__).with_name('task04_gateway_host.py'),out/'gateway-host-source.py')
    report['testSourceSha256']=hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    fixture=None
    if args.article_fixture:
        assert args.role=='final'
        fixture=json.loads(args.article_fixture.read_text(encoding='utf8'))
        assert fixture['independentReadback'] and re.fullmatch(r'Task04Smoke\d+',fixture['title'])
        shutil.copy2(args.article_fixture,out/'article-fixture.json')
    assert not args.verify_download_intent or fixture, 'Download intent requires an actual article fixture'
    assert not service or fixture and fixture.get('networkMockOnly'), 'Controlled graph fixture must be explicitly marked mock only'
    install_attempted=False
    preexisting=True
    device_held=False

    def command(*items):
        if items and items[0] == 'shell':
            items = ('shell', ' '.join(shlex.quote(item) for item in items[1:]))
        result = subprocess.run([binary,'-t',args.serial,*items],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=45)
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        if items and items[0] == 'install' and ('successfully' not in result.stdout.lower() or re.search(r'code:\s*\d+|insufficient',result.stdout,re.I)):
            raise RuntimeError('Installation rejected: '+result.stdout+result.stderr)
        return result.stdout

    def dump(name):
        match=None
        for _ in range(8):
            result = command('shell','uitest','dumpLayout')
            match = re.search(r'/data/\S+\.json',result)
            if match:break
            time.sleep(.7)
        assert match, result
        raw = command('shell','cat',match.group())
        (out / (name+'.json')).write_text(raw,encoding='utf8')
        return raw

    def present():
        listing=command('shell','bm','dump','-a')
        assert 'error:' not in listing.lower(), 'Unable to inspect installed bundles'
        return bool(re.search(r'(?<![\w.])'+re.escape(bundle)+r'(?![\w.])',listing))

    def rows(node):
        yield node.get('attributes', {})
        for child in node.get('children', []):yield from rows(child)

    def library():
        return json.loads(command('shell','cat',f'/data/app/el2/100/base/{bundle}/haps/entry/files/library.json'))

    def own_json(name):return json.loads(command('shell','cat',f'/data/app/el2/100/base/{bundle}/haps/entry/files/'+name+'.json'))

    def own_events(name):
        raw=command('shell','cat',f'/data/app/el2/100/base/{bundle}/haps/entry/files/'+name+'.jsonl')
        return [json.loads(line) for line in raw.splitlines() if line.strip()]

    def tap(control, name, text=None):
        for attempt in range(30):
            try:
                result = tap_control(binary,args.serial,control,name,out/(name+f'-{attempt}.json'),
                                     action_type='inputText' if text is not None else 'click',
                                     text_value=text or '',replace_text=text is not None,hide_keyboard=text is not None)
            except RuntimeError as error:
                if 'layout unavailable' not in str(error) and 'Get window nodes failed' not in str(error):raise
                report.setdefault('layoutRetryWarnings',[]).append(str(error));time.sleep(.7);continue
            if result.get('performed'):
                report['steps'].append(result)
                if text is not None:
                    tree=json.loads(dump(name+'-ime-state'))
                    if any(row.get('bundleName')=='com.huawei.hmos.inputmethod' and row.get('visible')=='true' for row in rows(tree)):
                        command('shell','uitest','uiInput','keyEvent','Back')
                        report['steps'].append({'name':name+'-hide-system-ime','realUi':True,'verifiedBundle':'com.huawei.hmos.inputmethod','key':'Back'})
                        time.sleep(.5)
                time.sleep(.7)
                return
            raw = dump(name+'-scan')
            overlay = next((row for row in rows(json.loads(raw)) if row.get('text') in ['同意','允许','Allow','OK','确定'] and row.get('visible') == 'true'),None)
            if overlay:
                bounds=list(map(int,re.findall(r'-?\d+',overlay.get('bounds',''))))
                if len(bounds)==4:
                    command('shell','uitest','uiInput','click',str((bounds[0]+bounds[2])//2),str((bounds[1]+bounds[3])//2))
            if 'onboarding-skip' in raw and control != 'onboarding-skip':
                tap('onboarding-skip','skip-onboarding')
            target=next((row for row in rows(json.loads(raw)) if row.get('id')==control),None)
            scrolls=[row for row in rows(json.loads(raw)) if row.get('type')=='Scroll' and row.get('visible')=='true']
            scroll=scrolls[-1] if scrolls else None
            if scroll and (target or control in ['settings-language','save-settings'] or control.startswith(('saved-','download-','save-sheet-'))):
                bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))))
                original=list(map(int,re.findall(r'-?\d+',(target or {}).get('origBounds',''))))
                if len(bounds)==4:
                    x1,y1,x2,y2=bounds
                    below=len(original)!=4 or original[1]>=y1
                    command('shell','uitest','uiInput','swipe',str((x1+x2)//2),str(y2-120 if below else y1+120),str((x1+x2)//2),str(y1+120 if below else y2-120),'600')
            time.sleep(.5)
        raise AssertionError('Control unavailable: '+control)

    def tap_text(text,name):
        matches=[row for row in rows(json.loads(dump(name+'-before'))) if row.get('text')==text and row.get('visible')=='true']
        assert matches,'Missing dialog button '+text
        bounds=list(map(int,re.findall(r'-?\d+',matches[-1]['bounds'])))
        command('shell','uitest','uiInput','click',str((bounds[0]+bounds[2])//2),str((bounds[1]+bounds[3])//2))
        report['steps'].append({'name':name,'text':text,'realUi':True,'bounds':matches[-1]['bounds']})
        time.sleep(.8)

    with lock_path('long-term-benchmark-full-build.lock').open('a+') as lease:
        flock(lease,LOCK_EX)
        shutil.copy2(project/'.benchmark-build-receipt.json',out/'build-receipt.json')
        shutil.copy2(project/'entry/build/default/outputs/default/entry-default-unsigned.hap',out/'subject.hap')
        receipt=json.loads((out/'build-receipt.json').read_text())
        for source in receipt['sources']:
            path=(project/source['path']).resolve()
            assert path.is_relative_to(project) and hashlib.sha256(path.read_bytes()).hexdigest()==source['sha256'],source['path']
        app_digest=hashlib.sha256((project/'AppScope/app.json5').read_bytes()).hexdigest()
        assert any(row['path']=='AppScope/app.json5' and row['sha256']==app_digest for row in receipt['sources']), 'Bundle source differs from compiled receipt'
        digest=hashlib.sha256((out/'subject.hap').read_bytes()).hexdigest()
        assert any(row['sha256']==digest for row in receipt['artifacts'])
        report['hapSha256']=digest
    with lock_path('ltb-arkts-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease,LOCK_EX)
        device_held=True
        try:
            preexisting=present()
            report['preInstallPresent']=preexisting
            assert not preexisting, 'Candidate bundle already exists; preserving its data'
            report['requiredAvailableMiB']=2048
            report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576
            report['resourceDeferred']=report['availableMiBBeforeInstall']<report['requiredAvailableMiB']
            assert not report['resourceDeferred'], 'Insufficient available host memory; deferred before installing'
            mappings=command('fport','ls')
            if args.real_gateway:
                gateway=GatewaySession(out/'gateway').start()
                gateway_mapping=create_reverse(command,args.serial,52216,gateway.port);gateway_reverse_created=True
                report['gatewayReverseCreation']=gateway_mapping
                assert gateway_mapping['creationVerified'],'The gateway reverse mapping was not verified'
                report['gatewayHostPort']=gateway.port
                report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576
                assert report['availableMiBBeforeInstall']>=2048,'Resource deferred before installing'
            elif args.serial+'    tcp:18765 tcp:18765    [Reverse]' not in mappings:
                command('rport','tcp:18765','tcp:18765')
            if service:
                port=str(service['port'])
                if args.serial+'    tcp:'+port+' tcp:'+port+'    [Reverse]' not in mappings:command('rport','tcp:'+port,'tcp:'+port)
            install_attempted=True
            report['installOutput']=command('install',str(out/'subject.hap'))
            report['installed']=present()
            assert report['installed'], 'Installation did not register candidate bundle'
            command('shell','aa','start','-b',bundle,'-a','EntryAbility')
            time.sleep(3)
            tap('nav-saved','open-saved')
            raw=dump('all-empty')
            if args.role=='final':
                assert 'saved-all-articles' in raw and 'No saved articles' in raw
                report['behaviors']['allArticlesEmpty']=True
                tap('saved-collections','collections')
                assert 'No collections' in dump('collections-empty')
            else:
                assert 'saved-all-articles' not in raw and 'reading-filter' in raw and 'new-list' in raw
                report['behaviors']['basePreservesLegacySaved']=True
            tap('new-list','new-collection')
            tap('list-name','collection-name','Saved smoke')
            tap('save-list','save-collection')
            raw=dump('created-collection')
            assert 'Saved smoke' in raw
            report['behaviors']['createCollectionThroughUi']=True
            command('shell','aa','force-stop',bundle)
            command('shell','aa','start','-b',bundle,'-a','EntryAbility')
            time.sleep(3)
            tap('nav-saved','cold-open-saved')
            if args.role=='final':tap('saved-collections','cold-collections')
            assert 'Saved smoke' in dump('cold-persisted-collection')
            report['behaviors']['collectionSurvivesColdStart']=True
            search='saved-search' if args.role=='final' else 'reading-filter'
            tap(search,'search-missing','NoSuchCollection')
            assert ('No collections' if args.role=='final' else 'No matching lists or articles') in dump('search-empty')
            tap(search,'search-match','Saved smoke')
            assert 'Saved smoke' in dump('search-match')
            report['behaviors']['collectionSearch']=True
            if args.role=='final':
                tap('saved-all-articles','switch-all')
                assert 'No saved articles' in dump('scoped-all-empty')
                report['behaviors']['searchScopedToActiveTab']=True
            if args.verify_independent_sort:
                assert args.role=='final'
                tap('saved-search','sort-clear-query','')
                tap('saved-collections','sort-collections')
                for collection_title in ['Zoo','Alpha']:
                    tap('new-list','sort-new-'+collection_title)
                    tap('list-name','sort-name-'+collection_title,collection_title)
                    tap('save-list','sort-save-'+collection_title)
                tap('saved-all-articles','sort-all-tab')
                tap('saved-sort','sort-all-dialog');tap_text('Name Z–A','sort-all-descending')
                tap('saved-collections','sort-collection-tab')
                tap('saved-sort','sort-collections-dialog');tap_text('Name A–Z','sort-collections-ascending')
                state=library()
                assert state['readingPageSort']==1 and state['readingListSort']==0
                ordered=[row.get('text','') for row in rows(json.loads(dump('independent-sorted-collections'))) if re.fullmatch(r'list-\d+',row.get('id',''))]
                assert ordered==['Alpha','Saved smoke','Zoo'],ordered
                assert not any(row.get('id')=='list-0' for row in rows(json.loads(dump('default-excluded-from-collections'))))
                (out/'independent-sort-persistence.json').write_text(json.dumps({'readingPageSort':state['readingPageSort'],'readingListSort':state['readingListSort'],'renderedCollections':ordered,'defaultStillStored':any(row['id']==0 for row in state['lists'])},indent=2),encoding='utf8')
                command('shell','aa','force-stop',bundle)
                command('shell','aa','start','-b',bundle,'-a','EntryAbility');time.sleep(3)
                tap('nav-saved','sort-cold-saved');tap('saved-collections','sort-cold-collections')
                assert library()['readingPageSort']==1 and library()['readingListSort']==0
                report['behaviors']['independentArticleCollectionSortSurvivesColdStart']=True
                report['behaviors']['collectionsExcludeStoredDefault']=True
            if fixture:
                title=fixture['title']
                if library()['settings']['language']!='en':
                    tap('nav-more','article-more')
                    tap('settings','article-settings')
                    tap('settings-language','article-language','en')
                    tap('save-settings','article-save-settings')
                    command('shell','aa','force-stop',bundle)
                    command('shell','aa','start','-b',bundle,'-a','EntryAbility');time.sleep(3)
                tap('nav-search','article-search')
                tap('search-input','article-query',title)
                tap('search-submit','article-search-submit')
                tap('search-save-en-'+title,'save-directly-from-search')
                if service:
                    deadline=time.monotonic()+120
                    failed=None
                    while time.monotonic()<deadline:
                        state=own_json('offline');failed=next((row for row in state['jobs'] if row['key']=='en:'+title and row['status']=='failed' and 'HTTP 429' in row['error']),None)
                        if failed:break
                        time.sleep(1)
                    assert failed and failed['nextAttempt']>0,'Missing actual HTTP429 persisted retry deadline'
                    assert len(failed['resources'])==40 and sum(bool(row['record']) for row in failed['resources'])>0
                    (out/'backoff-before-background.json').write_text(json.dumps(own_json('offline'),indent=2),encoding='utf8')
                    background_at=int(time.time()*1000)
                    command('shell','uitest','uiInput','keyEvent','Home')
                    dump('backoff-home')
                    report['behaviors']['realHTTP429PersistsResourceBackoff']=True
                    # Waiting observes this package's files only; no UI/device lease held.
                    flock(lease,LOCK_UN);device_held=False
                    try:
                        release_deadline=time.monotonic()+35
                        events=[];observation={}
                        while time.monotonic()<release_deadline:
                            try:
                                events=own_events('download-lease-events')
                                observation=own_json('download-scheduler-observation')
                            except Exception:
                                time.sleep(1);continue
                            if any(row['owner']=='foreground' and row['event']=='released' and row['at']>=background_at for row in events) and observation.get('pending'):break
                            time.sleep(1)
                        (out/'backoff-lease-events.json').write_text(json.dumps(events,indent=2),encoding='utf8')
                        (out/'backoff-scheduler.json').write_text(json.dumps(observation,indent=2),encoding='utf8')
                        assert any(row['owner']=='foreground' and row['event']=='released' and row['at']>=background_at for row in events),'Foreground writer lease was not released during pure backoff'
                        assert observation.get('pending') and any(row['workId']==1042 for row in observation.get('works',[])),'Deferred recovery was not registered'
                        report['behaviors']['pureBackoffReleasesNativeLeaseAndRegistersRecovery']=True
                        ledger=[json.loads(line) for line in (args.verify_backoff_service/'requests.jsonl').read_text().splitlines() if line.strip()]
                        limited=next(row for row in ledger if row.get('file')=='latin.js' and row['status']==429)
                        while time.time()<limited['at']+92:
                            time.sleep(min(5,max(.01,limited['at']+92-time.time())))
                        (out/'backoff-persisted-background.json').write_text(json.dumps(own_json('offline'),indent=2),encoding='utf8')
                    finally:
                        flock(lease,LOCK_EX);device_held=True
                    command('shell','aa','force-stop',bundle)
                    command('shell','aa','start','-b',bundle,'-a','EntryAbility');time.sleep(3)
                    ready_deadline=time.monotonic()+120;ready=None
                    while time.monotonic()<ready_deadline:
                        index=own_json('offline');ready=next((row for row in index['jobs'] if row['key']=='en:'+title and row['status']=='ready'),None)
                        if ready:break
                        time.sleep(1)
                    (out/'backoff-after-cold-resume.json').write_text(json.dumps(own_json('offline'),indent=2),encoding='utf8')
                    assert ready and len(ready['resources'])==40 and all(row['record'] for row in ready['resources'])
                    ledger=[json.loads(line) for line in (args.verify_backoff_service/'requests.jsonl').read_text().splitlines() if line.strip()]
                    shutil.copy2(args.verify_backoff_service/'requests.jsonl',out/'resource-service-requests.jsonl')
                    recovered=next(row for row in ledger if row.get('file')=='latin.js' and row['status']==200)
                    assert recovered['at']-limited['at']>=89,'Client retried before real backoff deadline'
                    report['retryDelaySeconds']=recovered['at']-limited['at']
                    report['behaviors']['realDeadlineColdResumeCommitsAll40CapturedResources']=True
                    tap('nav-search','backoff-restore-search')
                    tap('search-input','backoff-restore-query',title)
                    tap('search-submit','backoff-restore-submit')
                    tap('search-save-en-'+title,'backoff-restore-save-sheet')
                state=library();collection=next(row for row in state['lists'] if row['title']=='Saved smoke')
                memberships=lambda data:sorted(row['listId'] for row in data['saved'] if row['page']['language']=='en' and row['page']['title'].replace('_',' ')==title)
                if args.verify_default_only:
                    assert memberships(library())==[0]
                    tap('save-sheet-toggle','default-only-unsave')
                    assert memberships(library())==[]
                    raw=dump('default-only-sheet-dismissed')
                    assert 'save-sheet-toggle' not in raw and 'search-input' in raw
                    report['behaviors']['defaultOnlyUnsaveDismissesSheet']=True
                    tap('search-save-en-'+title,'default-only-reopen-save-sheet')
                    assert memberships(library())==[0]
                    report['behaviors']['reopeningSaveSheetRestoresDefaultMembership']=True
                tap('save-sheet-collection-'+str(collection['id']),'add-to-collection')
                deadline=time.monotonic()+15
                while True:
                    observed=library()
                    (out/'observed-save-memberships.json').write_text(json.dumps({'lists':observed['lists'],'saved':observed['saved'],'expectedListIds':[0,collection['id']],'observedMatchingListIds':memberships(observed)},indent=2),encoding='utf8')
                    if memberships(observed)==[0,collection['id']]:break
                    assert time.monotonic()<deadline,'Saved memberships differ; observed-save-memberships.json retained'
                    time.sleep(.4)
                report['behaviors']['saveFromSearchAndMultipleMemberships']=True
                tap('saved-collection-view','view-added-collection')
                assert 'list-select' in dump('added-collection-view')
                report['behaviors']['collectionToggleDismissesSheetAndOffersView']=True
                tap('nav-search','reopen-added-search')
                tap('search-save-en-'+title,'reopen-added-save-sheet')
                tap('save-sheet-toggle','request-named-unsave')
                assert 'save-sheet-unsave-dialog' in dump('unsave-confirmation')
                tap('save-sheet-unsave-cancel','cancel-named-unsave')
                assert memberships(library())==[0,collection['id']]
                report['behaviors']['cancelNamedUnsaveNoop']=True
                tap('save-sheet-collection-'+str(collection['id']),'remove-named-membership')
                assert memberships(library())==[0]
                assert 'save-sheet-toggle' not in dump('removed-collection-sheet-dismissed')
                report['behaviors']['collectionRemovalDismissesSheet']=True
                tap('search-save-en-'+title,'reopen-removed-save-sheet')
                tap('save-sheet-collection-'+str(collection['id']),'restore-named-membership')
                assert memberships(library())==[0,collection['id']]
                tap('nav-saved','saved-dedup')
                tap('saved-all-articles','all-dedup')
                tap('saved-search','clear-saved-search','')
                raw=dump('dedup-memberships')
                matches=[row for row in rows(json.loads(raw)) if row.get('id')=='saved-en-'+title]
                assert len(matches)==1 and 'Saved smoke' in raw
                report['behaviors']['deduplicatedAllArticles']=True
                tap('saved-filter-default-only','default-only')
                assert 'No saved articles' in dump('default-only-empty')
                tap('saved-select-all','select-empty')
                assert not [row for row in rows(json.loads(dump('empty-selection'))) if row.get('id')=='saved-selected-count' and row.get('text')!='0 selected']
                report['behaviors']['defaultOnlyAndEmptySelectAll']=True
                tap('saved-filter-default-only','all-memberships-again')
                tap('saved-select-all','select-deduplicated')
                assert '1 selected' in dump('deduplicated-selection')
                tap('saved-delete-selected','delete-selected')
                tap_text('Delete','confirm-delete')
                assert memberships(library())==[]
                tap('saved-delete-undo','undo-all-memberships')
                assert memberships(library())==[0,collection['id']]
                command('shell','aa','force-stop',bundle)
                command('shell','aa','start','-b',bundle,'-a','EntryAbility');time.sleep(3)
                tap('nav-saved','undo-cold-saved')
                assert memberships(library())==[0,collection['id']]
                report['behaviors']['deleteUndoSurvivesColdStart']=True
                tap('nav-search','sheet-create-search')
                tap('search-input','sheet-create-query',title)
                tap('search-submit','sheet-create-submit')
                tap('search-save-en-'+title,'sheet-create-entry')
                before_lists=library()['lists']
                tap('save-sheet-new','sheet-new-cancel-entry')
                tap('save-sheet-new-title','sheet-cancel-title','Cancelled collection')
                tap('save-sheet-new-cancel','sheet-cancel-create')
                assert library()['lists']==before_lists
                tap('save-sheet-new','sheet-new-entry')
                tap('save-sheet-new-title','sheet-new-title','Sheet created')
                tap('save-sheet-new-description','sheet-new-description','Native saved flow')
                tap('save-sheet-new-create','sheet-create')
                state=library();created=next(row for row in state['lists'] if row['title']=='Sheet created')
                assert created['description']=='Native saved flow'
                assert memberships(state)==sorted([0,collection['id'],created['id']])
                report['behaviors']['sheetNamedCreationAndCancel']=True
                if args.verify_scoped_undo:
                    retained=sorted([0,created['id']]);all_members=sorted([0,collection['id'],created['id']])
                    tap('nav-saved','scoped-saved');tap('saved-collections','scoped-collections')
                    tap('list-'+str(collection['id']),'scoped-open-collection')
                    tap('list-select','scoped-select');tap('list-select-all','scoped-select-all')
                    tap('list-remove-selected','scoped-remove');tap_text('Remove','scoped-confirm-remove')
                    assert memberships(library())==retained
                    tap('list-remove-undo','scoped-undo')
                    assert memberships(library())==all_members
                    report['behaviors']['collectionRemovalUndoPreservesOtherMemberships']=True
                    tap('list-select-all','expiry-select-all')
                    tap('list-remove-selected','expiry-remove');tap_text('Remove','expiry-confirm-remove')
                    assert memberships(library())==retained
                    waited=time.monotonic();time.sleep(5.5)
                    raw=dump('scoped-undo-expired')
                    assert 'list-remove-undo' not in raw and memberships(library())==retained
                    (out/'scoped-undo-expiry.json').write_text(json.dumps({'realElapsedSeconds':round(time.monotonic()-waited,3),'productClockChanged':False,'undoControlAbsent':True,'retainedListIds':retained},indent=2),encoding='utf8')
                    report['behaviors']['collectionRemovalUndoExpiresWithoutRestoring']=True
                    tap('nav-search','scoped-restore-search');tap('search-input','scoped-restore-query',title)
                    tap('search-submit','scoped-restore-submit');tap('search-save-en-'+title,'scoped-restore-sheet')
                    tap('save-sheet-collection-'+str(collection['id']),'scoped-restore-membership')
                    assert memberships(library())==all_members
                if args.verify_download_intent:
                    files=f'/data/app/el2/100/base/{bundle}/haps/entry/files/'
                    def private_json(name):return json.loads(command('shell','cat',files+name+'.json'))
                    def wait_ready(label):
                        deadline=time.monotonic()+180
                        while time.monotonic()<deadline:
                            state=private_json('offline')
                            (out/(label+'-offline.json')).write_text(json.dumps(state,indent=2),encoding='utf8')
                            job=next((row for row in state['jobs'] if row['key']=='en:'+title),None)
                            if job and job['status']=='ready':return job
                            time.sleep(2)
                        raise AssertionError('Saved article preparation did not reach resource-complete ready')
                    wait_ready('automatic-search-download')
                    intents=private_json('saved-downloads')
                    (out/'automatic-search-intents.json').write_text(json.dumps(intents,indent=2),encoding='utf8')
                    assert any(row['key']=='en:'+title and not row['excluded'] for row in intents)
                    report['behaviors']['searchSavePreparesArticleWithoutOpeningReader']=True
                    tap('nav-more','intent-downloads-more')
                    tap('offline-downloads','intent-downloads')
                    tap('download-remove-'+title,'intent-explicit-remove')
                    assert not any(row['key']=='en:'+title for row in private_json('offline')['jobs'])
                    assert any(row['key']=='en:'+title and row['excluded'] for row in private_json('saved-downloads'))
                    command('shell','aa','force-stop',bundle)
                    command('shell','aa','start','-b',bundle,'-a','EntryAbility');time.sleep(3)
                    tap('nav-saved','intent-cold-saved')
                    assert not any(row['key']=='en:'+title for row in private_json('offline')['jobs'])
                    assert any(row['key']=='en:'+title and row['excluded'] for row in private_json('saved-downloads'))
                    report['behaviors']['explicitRemoveDownloadSurvivesColdStart']=True
                    tap('saved-collections','intent-manual-collections')
                    tap('list-'+str(collection['id']),'intent-manual-list')
                    tap('download-list','intent-explicit-download')
                    wait_ready('manual-request-restores-download')
                    assert any(row['key']=='en:'+title and not row['excluded'] for row in private_json('saved-downloads'))
                    report['behaviors']['explicitDownloadRestoresRemovedIntent']=True
            report['passed']=all(report['behaviors'].values())
        except Exception as error:
            report['error']=str(error)
            if install_attempted and not preexisting:
                try: dump('failure')
                except Exception: pass
            raise
        finally:
            if not device_held:flock(lease,LOCK_EX);device_held=True
            if install_attempted and not preexisting:
                try:
                    if present():
                        for evidence_name in ['download-worker-events','download-lease-events']:
                            try:
                                events=own_events(evidence_name)
                                (out/(evidence_name+'.json')).write_text(json.dumps(events,indent=2),encoding='utf8')
                            except Exception as warning:report[evidence_name+'CaptureWarning']=type(warning).__name__
                        try: command('shell','aa','force-stop',bundle)
                        except Exception as error: report['forceStopWarning']=str(error)
                        report['uninstallOutput']=command('uninstall',bundle)
                except Exception as error: report['cleanupWarning']=str(error)
                try:
                    report['absenceVerified']=not present()
                    report['uninstalled']=report['absenceVerified']
                except Exception as error:
                    report['absenceVerified']=False
                    report['cleanupVerificationError']=str(error)
                report['passed']=report['passed'] and report['absenceVerified']
            if gateway_reverse_created:
                report['gatewayReverseCleanup']=remove_reverse(command,gateway_mapping)
                report['gatewayReverseAbsenceVerified']=report['gatewayReverseCleanup']['absenceVerified']
                if not report.get('gatewayReverseAbsenceVerified'):report['passed']=False
            if gateway is not None:
                report['gatewayCleanup']=gateway.stop()
                if not report['gatewayCleanup']['passed']:report['passed']=False
            if service:report['verdict']='mock_pass' if report['passed'] else 'mock_fail'
            (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({'passed':report['passed'],'behaviors':report['behaviors']}))
    if not report['passed']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
