"""Complete production queue UI round, with delayed HTTP bytes and real HOME.

No client persistence is seeded. Native files, actual UIAbility events and HTTP
traces independently witness normal closure or explicit user removal.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shlex
import shutil
import socket
import subprocess
import sys
import time
import urllib.request
import psutil

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from task04_hdc_mapping import create_reverse,remove_reverse

def main():
    p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True)
    p.add_argument('--remove-before-css',action='store_true');p.add_argument('--cold-before-css',action='store_true')
    p.add_argument('--shared-retain-before-css',action='store_true');p.add_argument('--render-probe',action='store_true');p.add_argument('--jpeg-render-probe',action='store_true');p.add_argument('--controlled-429-user-retry',action='store_true');args=p.parse_args()
    assert not args.jpeg_render_probe or args.render_probe
    assert not(args.remove_before_css and args.cold_before_css)
    assert not args.render_probe or not(args.remove_before_css or args.cold_before_css or args.shared_retain_before_css)
    assert not args.shared_retain_before_css or args.remove_before_css
    assert not args.controlled_429_user_retry or (args.render_probe and not args.jpeg_render_probe)
    project=args.project.resolve();out=args.evidence.resolve();assert project.is_relative_to(ROOT/'_sources') and out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
    shutil.copy2(__file__,out/'test-source.py');shutil.copy2(Path(__file__).with_name('task04_hdc_mapping.py'),out/'mapping-source.py')
    scope=(project/'AppScope/app.json5').read_text();matches=re.findall(r'["\']?bundleName["\']?\s*:\s*["\']([^"\']+)',scope)
    assert len(matches)==1;bundle=matches[0];assert re.fullmatch(r'org\.wikipedia\.harmony\.integration\.articleagent\d+v\d+',bundle)
    port=52716;serial='127.0.0.1:15555';binary=str(hdc_bin());files='/data/app/el2/100/base/'+bundle+'/haps/entry/files/'
    remote='/data/local/tmp/ltb-wiki-article-agent-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]+'.json'
    started=time.monotonic()
    report={'startedAtEpoch':time.time(),'passed':False,'productionQueueUsed':True,'componentOnly':False,'networkMockOnly':True,'canonicalCaseVerdict':False,
        'fullClientParity':False,'clientPersistenceSeeded':False,'fakeClockOrSdkCallbackInjected':False,'removeBeforeCss':args.remove_before_css,'coldBeforeCss':args.cold_before_css,'sharedRetainBeforeCss':args.shared_retain_before_css,'steps':[]}
    installed=False;preexisting=True;held=False;mapping=None;service=None;host_port=None;baseline=[]
    subject=out/'.subject.hap'
    def command(*parts,timeout=45):
        if parts and parts[0]=='shell':parts=('shell',' '.join(shlex.quote(str(part)) for part in parts[1:]))
        result=subprocess.run([binary,'-t',serial,*parts],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
        assert result.returncode==0 and '[Fail]' not in result.stdout,'HDC operation failed: '+str(parts[:2])
        return result.stdout
    def packages():
        raw=command('shell','bm','dump','-a');assert 'error:' not in raw.lower();return raw
    def present(raw=None):return bool(re.search(r'(?<![\w.])'+re.escape(bundle)+r'(?![\w.])',raw if raw is not None else packages()))
    def own_json(name):
        raw=command('shell','cat',files+name+'.json')
        try:return json.loads(raw)
        except ValueError:return None
    def events(name):
        raw=command('shell','cat',files+name+'.jsonl');rows=[]
        for line in raw.splitlines():
            try:rows.append(json.loads(line))
            except ValueError:pass
        return rows
    def rows(node):
        yield node.get('attributes',{})
        for child in node.get('children',[]):yield from rows(child)
    def dump(name):
        command('shell','rm','-f',remote)
        output=command('shell','uitest','dumpLayout','-p',remote,'-a')
        raw=command('shell','cat',remote)
        try:tree=json.loads(raw)
        except ValueError:
            (out/(name+'-dump-failure.txt')).write_text(output,encoding='utf8');raise
        (out/(name+'.json')).write_text(raw,encoding='utf8');return tree
    def visible(tree,control):return [row for row in rows(tree) if row.get('id')==control and row.get('visible')!='false']
    def click(row):
        bounds=list(map(int,re.findall(r'-?\d+',row.get('bounds',''))));assert len(bounds)==4
        return command('shell','uitest','uiInput','click',str((bounds[0]+bounds[2])//2),str((bounds[1]+bounds[3])//2))
    def control(control_id,name):
        for attempt in range(30):
            tree=dump(name+'-'+str(attempt));found=visible(tree,control_id)
            if len(found)==1 and found[0].get('enabled')=='true':return found[0]
            skip=visible(tree,'onboarding-skip')
            if skip and control_id!='onboarding-skip':click(skip[0]);time.sleep(.3);continue
            attrs=list(rows(tree));target=next((row for row in attrs if row.get('id')==control_id),None)
            scrolls=[row for row in attrs if row.get('type')=='Scroll' and row.get('visible')=='true']
            if scrolls:
                rect=list(map(int,re.findall(r'-?\d+',scrolls[-1].get('bounds',''))))
                original=list(map(int,re.findall(r'-?\d+',(target or {}).get('origBounds',''))))
                if len(rect)==4:
                    x1,y1,x2,y2=rect;down=len(original)!=4 or original[1]>=y1
                    command('shell','uitest','uiInput','swipe',str((x1+x2)//2),str(y2-100 if down else y1+100),str((x1+x2)//2),str(y1+100 if down else y2-100),'500')
            time.sleep(.4)
        raise AssertionError('Production control unavailable: '+control_id)
    def tap(control_id,name,text=None):
        row=control(control_id,name);click(row)
        if text is not None:
            command('shell','uitest','uiInput','keyEvent','2072','2017');command('shell','uitest','uiInput','keyEvent','2055')
            command('shell','uitest','uiInput','text',text)
            tree=dump(name+'-keyboard');keys=visible(tree,'KeyHideKbd')
            if len(keys)==1:click(keys[0])
            elif any(row.get('bundleName')=='com.huawei.hmos.inputmethod' and row.get('visible')=='true' for row in rows(tree)):command('shell','uitest','uiInput','keyEvent','Back')
        report['steps'].append({'id':control_id,'realUi':True,'inputText':text is not None})
    def wait_for(predicate,seconds=90):
        deadline=time.monotonic()+seconds
        while time.monotonic()<deadline:
            value=predicate()
            if value:return value
            time.sleep(.3)
        raise AssertionError('Expected production state was not observed before deadline')
    def requests():
        path=out/'service/requests.jsonl'
        return [json.loads(line) for line in path.read_text().splitlines()] if path.exists() else []
    def resource_requests():return [row for row in requests() if row['phase']=='requested']
    def empty_queue():
        state=own_json('offline');return isinstance(state,dict) and state.get('jobs')==[]
    def marker(name,payload):
        (out/'service'/name).write_text(json.dumps({'releaseNetworkBytes':True,**payload}),encoding='utf8')
    try:
        with lock_path('long-term-benchmark-full-build.lock').open('a+') as sdk_lease:
            flock(sdk_lease,LOCK_EX)
            receipt=json.loads((project/'.benchmark-build-receipt.json').read_text());shutil.copy2(project/'.benchmark-build-receipt.json',out/'build-receipt.json')
            for source in receipt['sources']:
                path=(project/source['path']).resolve();assert path.is_relative_to(project)
                assert hashlib.sha256(path.read_bytes()).hexdigest()==source['sha256'],source['path']
            shutil.copy2(project/'entry/build/default/outputs/default/entry-default-unsigned.hap',subject)
            report['hapSha256']=hashlib.sha256(subject.read_bytes()).hexdigest();assert any(row['sha256']==report['hapSha256'] for row in receipt['artifacts'])
            binding=json.loads((project/'integration-source-binding.json').read_text());assert binding['queueClockSchedulerUnmodified'] and binding['networkMockOnly']
            assert "http://127.0.0.1:52716" in (project/'entry/src/main/ets/core/ResourceTransportOriginConfig.ts').read_text()
            shutil.copy2(project/'integration-source-binding.json',out/'integration-binding.json')
        with lock_path('ltb-arkts-device-'+hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as device_lease:
            flock(device_lease,LOCK_EX);held=True
            try:
                baseline=packages();(out/'packages-before.txt').write_text(baseline,encoding='utf8');preexisting=present(baseline);report['preInstallPresent']=preexisting
                assert not preexisting,'Preserving preexisting application and data'
                report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeInstall']>=2048,'Resource deferred before installation'
                service_script=Path(__file__).with_name('article_agent_graph_service.py')
                shutil.copy2(service_script,out/'service-source.py');shutil.copy2(Path(__file__).with_name('exclusive_http_server.py'),out/'exclusive-listener-source.py')
                with (out/'service.stdout.log').open('wb') as stdout,(out/'service.stderr.log').open('wb') as stderr:
                    service=subprocess.Popen([sys.executable,str(service_script),'--evidence',str(out/'service')]+(['--render-probe'] if args.render_probe else [])+(['--jpeg-render-probe'] if args.jpeg_render_probe else [])+(['--controlled-429-user-retry'] if args.controlled_429_user_retry else []),cwd=ROOT,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
                wait_for(lambda:(out/'service/service.json').exists(),10);profile=json.loads((out/'service/service.json').read_text());host_port=profile['port']
                assert profile['sourceSha256']==hashlib.sha256(service_script.read_bytes()).hexdigest() and profile['exclusiveBind']
                fixture=json.loads((out/'service/fixture.json').read_text());title=fixture['title'];expected_count=44 if args.jpeg_render_probe else 43;assert fixture['resourceCount']==expected_count
                report['actualResourceCount']=expected_count;report['jpegRenderProbe']=args.jpeg_render_probe
                mapping=create_reverse(command,serial,port,host_port);report['mappingCreation']=mapping;assert mapping['creationVerified']
                assert psutil.virtual_memory().available//1048576>=2048,'Resource deferred before installation'
                installed=True;output=command('install',str(subject),timeout=120);(out/'install.txt').write_text(output,encoding='utf8')
                assert 'successfully' in output.lower() and 'insufficient' not in output.lower() and all(int(value)==0 for value in re.findall(r'code:\s*(\d+)',output));assert present()
                command('shell','aa','start','-b',bundle,'-a','EntryAbility');wait_for(lambda:own_json('library'),45)
                first_foreground=next((row for row in events('ui-ability-events') if row.get('event')=='foreground'),None);assert first_foreground
                (out/'native-start.json').write_text(json.dumps(first_foreground,indent=2),encoding='utf8')
                state=own_json('library');assert state['settings']['downloadSaved'] and not state['settings'].get('downloadWifiOnly',False)
                if state['settings']['language']!='en':
                    tap('nav-more','open-more');tap('settings','open-settings');tap('settings-language','language-en','en');tap('save-settings','save-language')
                tap('nav-search','search');tap('search-input','query',title);tap('search-submit','submit')
                save=control('search-save-en-'+title,'find-actual-save')
                before=events('ui-ability-events');seen={(row.get('pid'),row.get('at'),row.get('event')) for row in before}
                dispatched=time.monotonic();click(save);command('shell','uitest','uiInput','keyEvent','Home')
                report['homeAfterSaveDispatchSeconds']=round(time.monotonic()-dispatched,3)
                background=wait_for(lambda:next((row for row in events('ui-ability-events') if row.get('event')=='background' and (row.get('pid'),row.get('at'),row.get('event')) not in seen),None),15)
                (out/'native-background-event.json').write_text(json.dumps(background,indent=2));marker('home-confirmed.json',{'actualHomeCommandReturned':True,'nativeBackgroundEvent':background})
                initial=wait_for(lambda:next((row for row in (own_json('offline') or {}).get('jobs',[]) if row['status']=='downloading' and len(row['resources'])==len(fixture['initialRoots'])),None),45)
                assert all(not row.get('record') for row in initial['resources']);(out/'initial-background-graph.json').write_text(json.dumps(initial,indent=2))
                def registered_roots():
                    state=own_json('offline-agent')
                    entries=state.get('entries',[]) if isinstance(state,dict) else []
                    return state if len(entries)==len(fixture['initialRoots']) and {row['url'] for row in entries}==set(fixture['initialRoots']) and all(row.get('id') and row.get('file') for row in entries) else None
                manifest=wait_for(registered_roots,30)
                (out/'initial-native-task-manifest.json').write_text(json.dumps(manifest,indent=2))
                report['actualInitialRootCount']=len(fixture['initialRoots'])
                report['initialRootsHavePersistedActualNativeTaskIds']=True
                report['initialGraphMatchesDeclaredRootsAfterRealHome']=True
                if len(fixture['initialRoots'])==2:
                    report['twoInitialRootsHavePersistedActualNativeTaskIds']=True
                    report['initialGraphOnlyTwoRootsAfterRealHome']=True
                initial_ids={row['url']:row['id'] for row in manifest['entries']}
                if args.shared_retain_before_css:
                    shared_title=fixture['sharedTitle']
                    command('shell','aa','start','-b',bundle,'-a','EntryAbility');command('shell','uitest','uiInput','keyEvent','Back')
                    tap('search-save-en-'+shared_title,'shared-save-actual-article')
                    report['secondArticleChosenFromActualInitialSearchResults']=True
                    def two_shared_jobs():
                        state=own_json('offline');jobs=state.get('jobs',[]) if isinstance(state,dict) else []
                        return state if {row['key'] for row in jobs}=={'en:'+title,'en:'+shared_title} and all({resource['url'] for resource in row['resources']}==set(fixture['initialRoots']) for row in jobs) else None
                    shared_state=wait_for(two_shared_jobs,45)
                    shared_manifest=own_json('offline-agent');assert {row['url']:row['id'] for row in shared_manifest['entries']}==initial_ids
                    shared_saved=own_json('library')['saved']
                    page_ids={row['page']['title']:row['page']['pageId'] for row in shared_saved if row['page']['title'] in [title,shared_title]}
                    assert set(page_ids)=={title,shared_title}
                    document_ids={row['document']['page']['title']:row['document']['page']['pageId'] for row in shared_state['jobs']}
                    assert len(set(document_ids.values()))==2 and all(value>0 for value in document_ids.values())
                    trace=requests();css=fixture['initialRoots'][0]
                    assert any(row['phase']=='requested' and row.get('url')==css for row in trace)
                    assert not any(row['phase']=='response-start' and row.get('url')==css for row in trace)
                    assert next(row for row in shared_manifest['entries'] if row['url']==css).get('started',0)>0
                    (out/'two-shared-logical-jobs.json').write_text(json.dumps(shared_state,indent=2))
                    (out/'shared-native-task-manifest.json').write_text(json.dumps(shared_manifest,indent=2))
                    (out/'shared-distinct-article-identities.json').write_text(json.dumps({'readOnly':True,'savedArticlePageIds':page_ids,'parsedDocumentPageIds':document_ids,'logicalIdentityIsLanguageAndTitle':True},indent=2))
                    report['twoLogicalArticlesShareTheSameNativeTaskIds']=True
                    report['sharedCssReallyInFlightWithResponseBytesHeld']=True
                if args.cold_before_css:
                    original=own_json('offline-agent');css_entry=next(row for row in original['entries'] if row['url']==fixture['initialRoots'][0]);css_task=css_entry['id'];css_file=css_entry['file']
                    old_pid=background['pid'];opened_before=sum(row['event']=='opened' for row in events('offline-agent-events'))
                    command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                    foreground=wait_for(lambda:next((row for row in reversed(events('ui-ability-events')) if row['event']=='foreground' and row['pid']!=old_pid),None),30)
                    wait_for(lambda:sum(row['event']=='opened' for row in events('offline-agent-events'))>opened_before,30)
                    command('shell','uitest','uiInput','keyEvent','Home')
                    second_background=wait_for(lambda:next((row for row in reversed(events('ui-ability-events')) if row['event']=='background' and row['pid']==foreground['pid']),None),15)
                    (out/'inflight-cold-handoff.json').write_text(json.dumps({'beforePid':old_pid,'afterForeground':foreground,'finalBackground':second_background,'originalCssTaskId':css_task,'persistedCssFileUuid':css_file,'beforeManifest':original,'afterManifest':own_json('offline-agent')},indent=2))
                    report['inFlightProcessColdHandoffVerified']=True
                if args.remove_before_css:
                    command('shell','aa','start','-b',bundle,'-a','EntryAbility');command('shell','uitest','uiInput','keyEvent','Back')
                    tap('nav-more','remove-more');tap('offline-downloads','remove-downloads');tap('download-remove-'+title,'explicit-remove-download')
                    if args.shared_retain_before_css:
                        def only_shared_job():
                            state=own_json('offline');jobs=state.get('jobs',[]) if isinstance(state,dict) else []
                            return state if len(jobs)==1 and jobs[0]['key']=='en:'+shared_title else None
                        remaining=wait_for(only_shared_job,30)
                        retained=own_json('offline-agent');assert {row['url']:row['id'] for row in retained['entries']}==initial_ids
                        saved=own_json('library')['saved'];assert next(row for row in saved if row['page']['title']==title)['downloadRequested'] is False
                        assert next(row for row in saved if row['page']['title']==shared_title)['downloadRequested'] is True
                        (out/'after-first-shared-removal.json').write_text(json.dumps({'offline':remaining,'native':retained,'saved':saved},indent=2))
                        report['firstRemovalRetainsOtherArticlesActualNativeTasks']=True
                        tap('download-remove-'+shared_title,'explicit-remove-last-reference')
                    wait_for(empty_queue)
                    saved=own_json('library')['saved'];assert saved and all(row.get('downloadRequested') is False for row in saved)
                    intentions=own_json('saved-downloads');assert isinstance(intentions,list) and any(row['excluded'] for row in intentions)
                    if args.shared_retain_before_css:
                        assert {'en:'+title,'en:'+shared_title}.issubset({row['key'] for row in intentions if row['excluded']})
                        report['lastSharedReferenceRemovalPersistsBothExcludedIntents']=True
                    assert not own_json('offline-agent')['entries']
                    cancelled_events=events('offline-agent-events');removed={row['id'] for row in cancelled_events if row['event']=='removed'}
                    assert set(initial_ids.values()).issubset(removed)
                    (out/'actual-native-cancellation-events.json').write_text(json.dumps(cancelled_events,indent=2))
                    report['initialNativeTaskRemovalsObserved']=len(set(initial_ids.values()) & removed)
                    marker('css-release.json',{'afterActualUserRemoval':True});time.sleep(1)
                    report['explicitRemovePersistsUserIntentAndCancelsNativeFiles']=True
                else:
                    marker('css-release.json',{'initialGraphObservedInRealClient':True})
                    if args.controlled_429_user_retry:
                        failing_url=fixture['controlled429Url']
                        def incomplete_rate_limited():
                            state=own_json('offline');jobs=state.get('jobs',[]) if isinstance(state,dict) else []
                            return next((job for job in jobs if job['status'] in ['failed','waiting'] and any(item['url']==failing_url and not item.get('record') for item in job['resources'])),None)
                        incomplete=wait_for(incomplete_rate_limited,90)
                        assert any(row['phase']=='controlled-resource-429' and row['url']==failing_url for row in requests())
                        assert incomplete['status']!='ready'
                        (out/'controlled-429-incomplete-state.json').write_text(json.dumps(incomplete,indent=2))
                        report['controlled429MissingResourceNeverReady']=True
                        command('shell','aa','start','-b',bundle,'-a','EntryAbility');command('shell','uitest','uiInput','keyEvent','Back')
                        tap('nav-more','retry-more');tap('offline-downloads','retry-downloads')
                        retry=control('download-retry-'+title,'actual-retry-before-network-restored')
                        marker('429-resource-restored.json',{'externalResourceRestoredOnly':True})
                        click(retry);report['steps'].append({'id':'download-retry-'+title,'realUi':True,'inputText':False})
                        # This case proves explicit foreground user recovery. HOME
                        # during the remaining cooldown would additionally require
                        # natural OS redelivery, which has its own failed evidence.
                        report['controlled429RecoveryTrigger']='actual foreground user Downloads Retry; not natural OS delivery'
                    final=wait_for(lambda:next((row for row in (own_json('offline') or {}).get('jobs',[]) if row['status']=='ready'),None),180)
                    assert len(final['resources'])==expected_count and all(row.get('record') for row in final['resources'])
                    expected={row['url']:row for row in fixture['resources']};assert {row['url'] for row in final['resources']}==set(expected)
                    native=[]
                    for begin in range(0,expected_count,8):
                        group=final['resources'][begin:begin+8]
                        for row in group:assert row['record']['key']==expected[row['url']]['sha256']
                        native.append(command('shell','sha256sum',*[files+'offline-resources/'+row['record']['key'] for row in group]))
                    native_hashes=''.join(native);(out/'native-resource-files.sha256').write_text(native_hashes,encoding='utf8')
                    for row in final['resources']:assert row['record']['key']+'  '+files+'offline-resources/'+row['record']['key'] in native_hashes
                    (out/'complete-background-graph.json').write_text(json.dumps(final,indent=2))
                    task_events=events('offline-agent-events')
                    completed={row['file']:row['id'] for row in task_events if row['event']=='completed'}
                    assert len(completed)==expected_count and all(completed.values())
                    registered={row['id'] for row in task_events if row['event']=='registered'}
                    assert set(completed.values()).issubset(registered)
                    (out/'actual-native-task-events.json').write_text(json.dumps(task_events,indent=2))
                    report['actualNativeTaskCompletions']=len(completed)
                    if expected_count==43:report['fortyThreeActualNativeTaskCompletions']=len(completed)
                    assert not own_json('offline-agent')['entries']
                    if args.controlled_429_user_retry:
                        command('shell','uitest','uiInput','keyEvent','Home')
                        report['controlled429HomeOnlyAfterCompleteResourceGraph']=True
                    lease=wait_for(lambda:next((row for row in reversed(events('download-lease-events')) if row['event']=='released' and row['owner']=='foreground' and row['at']>=final['updated']),None),15)
                    (out/'background-writer-released.json').write_text(json.dumps(lease,indent=2))
                    report['fullResourceGraphHashesBeforeForeground']=not args.controlled_429_user_retry;report['backgroundWriterLeaseReleased']=True
                    if args.controlled_429_user_retry:report['fullResourceGraphHashesAfterActualUserRetry']=True
                    if expected_count==43:report['fullFortyThreeGraphHashesBeforeForeground']=not args.controlled_429_user_retry
                    if args.cold_before_css:
                        assert css_file in completed
                        report['persistedCssFileUuidRetainedThroughProcessColdHandoff']=True
                        reused=completed[css_file]==css_task
                        if not reused:
                            assert any(row['event']=='removed' and row['id']==css_task and row['file']==css_file for row in task_events)
                            assert any(row['event']=='registered' and row['id']==completed[css_file] and row['file']==css_file for row in task_events)
                        report['originalCssTaskReusedAfterColdHandoff']=reused
                        report['actualCompletedCssTaskIdAfterColdHandoff']=completed[css_file]
                count=len(resource_requests());marker('deny-resources.json',{'coldCachePhase':True})
                before_cold=events('ui-ability-events');old_pid=before_cold[-1]['pid'];cold_started_ms=int(time.time()*1000)
                command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility')
                foreground=wait_for(lambda:next((row for row in reversed(events('ui-ability-events')) if row['event']=='foreground' and row['pid']!=old_pid),None),30)
                (out/'actual-cold-foreground-event.json').write_text(json.dumps(foreground,indent=2));report['actualProcessColdRestartVerified']=True
                if args.remove_before_css:
                    time.sleep(2);assert not own_json('offline')['jobs'];assert all(row.get('downloadRequested') is False for row in own_json('library')['saved'])
                    report['removedDownloadDoesNotReappearAfterColdStart']=True
                else:
                    tap('nav-saved','cold-saved');tap('saved-all-articles','cold-all');tap('saved-en-'+title,'cold-open-actual-article')
                    def downloaded_reader():
                        tree=dump('cold-reader')
                        return tree if visible(tree,'reader-offline') and visible(tree,'article-web') else None
                    wait_for(downloaded_reader,45)
                    if args.render_probe:
                        def real_render_observation():
                            candidates=events('reader-observation')
                            for row in reversed(candidates):
                                if row.get('kind')!='dom' or row.get('observedAt',0)<cold_started_ms:continue
                                payload=row.get('payload')
                                for _ in range(3):
                                    if isinstance(payload,str):
                                        try:payload=json.loads(payload)
                                        except ValueError:break
                                if not isinstance(payload,dict):continue
                                image=next((image for image in payload.get('images',[]) if image.get('id')=='offline-agent-image'),None)
                                css=next((style for style in payload.get('styles',[]) if style.get('selector')=='.offlineAgent'),None)
                                math=payload.get('mathJax',{})
                                if image and image.get('complete') and image.get('naturalWidth')==192 and image.get('naturalHeight')==192 and image.get('bounds',{}).get('width',0)>0 and css and css.get('color')=='rgb(18, 52, 86)' and math.get('version')=='4.1.3' and math.get('hasStartupDocument') and any(container.get('jax')=='SVG' and container.get('fractionNodes',0)>0 and container.get('glyphNodes',0)>0 and container.get('bounds',{}).get('width',0)>0 for container in math.get('containers',[])):
                                    metrics=[]
                                    for metric in candidates:
                                        if metric.get('kind')=='resource' and metric.get('observedAt',0)>=cold_started_ms:
                                            try:metrics.append(json.loads(metric['payload']))
                                            except (ValueError,TypeError):pass
                                    if not any(metric.get('arrayBuffer') is True and metric.get('mime')=='image/png' and metric.get('byteLength')==next(item['bytes'] for item in fixture['resources'] if item['mime']=='image/png') for metric in metrics):return None
                                    if args.jpeg_render_probe:
                                        jpeg=next((item for item in payload.get('images',[]) if item.get('id')=='offline-agent-jpeg'),None)
                                        if not jpeg or not jpeg.get('complete') or [jpeg.get('naturalWidth'),jpeg.get('naturalHeight')]!=fixture['jpegDimensions'] or jpeg.get('bounds',{}).get('width',0)<=0 or jpeg.get('bounds',{}).get('height',0)<=0:return None
                                        if not any(metric.get('arrayBuffer') is True and metric.get('mime')=='image/jpeg' and metric.get('byteLength')==next(item['bytes'] for item in fixture['resources'] if item['mime']=='image/jpeg') for metric in metrics):return None
                                    return {'dom':payload,'resourceMetrics':metrics,'realObservedAt':row['observedAt'],'coldProcessPid':foreground['pid']}
                            return None
                        observed=wait_for(real_render_observation,45)
                        (out/'actual-cold-reader-render-observation.json').write_text(json.dumps(observed,indent=2),encoding='utf8')
                        report['actualColdPngNaturalDimensions']=True;report['actualColdCssComputedColor']=True;report['actualGoldenMathJaxSvgFraction']=True;report['observerInvokedTypesetOrMutatedDom']=False
                        if args.jpeg_render_probe:report['actualColdJpegNaturalDimensions']=fixture['jpegDimensions']
                    find_click=[0.0]
                    def opened_find():
                        tree=dump('cold-find-open')
                        if visible(tree,'reader-find-input'):return True
                        buttons=visible(tree,'reader-find')
                        if len(buttons)==1 and time.monotonic()-find_click[0]>=5:
                            click(buttons[0]);find_click[0]=time.monotonic()
                        return False
                    wait_for(opened_find,45)
                    report['steps'].append({'id':'reader-find','realUi':True,'inputText':False})
                    tap('reader-find-input','cold-find-body','Complete offline graph fixture.')
                    def actual_body_match():
                        tree=dump('cold-reader-body-match');counts=visible(tree,'reader-find-count')
                        if len(counts)!=1:return None
                        match=re.fullmatch(r'\s*(\d+)\s*/\s*(\d+)\s*',counts[0].get('text',''))
                        return {'activeMatch':int(match[1]),'matches':int(match[2])} if match and int(match[2])>0 else None
                    report['actualColdWebBodySearch']=wait_for(actual_body_match,45)
                    assert any(row['phase']=='article-network-denied' for row in requests())
                    report['coldArticleNetworkFailureIndependentlyObserved']=True
                    report['actualColdReaderUsesDownloadedArticle']=True
                assert len(resource_requests())==count;report['noResourceRedownloadAfterColdStart']=True
                assert not command('shell','ls','-A',files+'offline-agent').strip();report['nativeTemporaryFilesRetired']=True
                report['passed']=True
            except BaseException as error:
                report.update(errorType=type(error).__name__,error=str(error))
                try:(out/'failure-offline.json').write_text(json.dumps(own_json('offline'),indent=2))
                except Exception:pass
                try:dump('failure-ui')
                except Exception:pass
            finally:
                if installed and not preexisting:
                    # Preserve real private observations before uninstall even
                    # when an image/CSS/math assertion times out. Diagnostic
                    # reads cannot turn a failed rendering assertion into PASS.
                    if args.render_probe:
                        try:
                            observed=events('reader-observation')
                            (out/'all-reader-observations-before-cleanup.json').write_text(json.dumps(observed,indent=2),encoding='utf8')
                            report['readerObservationRowsPreserved']=len(observed)
                        except Exception as error:report['readerObservationCaptureErrorType']=type(error).__name__
                    for observation_name in ['ui-ability-events','offline-agent-events','download-lease-events']:
                        try:(out/(observation_name+'-before-cleanup.json')).write_text(json.dumps(events(observation_name),indent=2),encoding='utf8')
                        except Exception as error:report[observation_name+'CaptureErrorType']=type(error).__name__
                    try:
                        if present():
                            try:command('shell','aa','force-stop',bundle)
                            except Exception as error:report['forceStopErrorType']=type(error).__name__
                            try:report['uninstallOutput']=command('uninstall',bundle)
                            except Exception as error:report['uninstallErrorType']=type(error).__name__
                    except Exception as error:report['cleanupPrecheckErrorType']=type(error).__name__
                    try:
                        after=packages();(out/'packages-after.txt').write_text(after,encoding='utf8');report['absenceVerified']=not present(after);report['uninstalled']=report['absenceVerified']
                    except Exception as error:report['absenceCheckErrorType']=type(error).__name__
                    report['passed']=report['passed'] and report.get('absenceVerified',False)
                if mapping:
                    try:report['mappingCleanup']=remove_reverse(command,mapping)
                    except Exception as error:report['mappingCleanupErrorType']=type(error).__name__
                    report['passed']=report['passed'] and report.get('mappingCleanup',{}).get('absenceVerified',False)
                try:
                    command('shell','rm','-f',remote)
                    report['ownUiDumpAbsenceVerified']=command('shell','sh','-c','if test -e '+shlex.quote(remote)+'; then echo PRESENT; else echo ABSENT; fi').strip()=='ABSENT'
                except Exception as error:report['ownUiDumpCleanupErrorType']=type(error).__name__
                report['passed']=report['passed'] and report.get('ownUiDumpAbsenceVerified',False)
            held=False
    except BaseException as error:report.update(errorType=type(error).__name__,error=str(error),passed=False)
    finally:
        if service is not None:
            try:
                if service.poll() is None:service.terminate();service.wait(timeout=15)
            except Exception as error:report['serviceCleanupErrorType']=type(error).__name__
            report['ownedServiceProcessAbsent']=service.poll() is not None
            if host_port is not None:
                with socket.socket() as probe:
                    probe.settimeout(1);report['ownedServiceListenerAbsenceVerified']=probe.connect_ex(('127.0.0.1',host_port))!=0
            report['passed']=report['passed'] and report.get('ownedServiceProcessAbsent',False) and report.get('ownedServiceListenerAbsenceVerified',False)
        try:subject.unlink(missing_ok=True);report['temporaryInstallationHapAbsent']=not subject.exists()
        except Exception as error:report['temporaryHapCleanupErrorType']=type(error).__name__;report['passed']=False
        report['endedAtEpoch']=time.time();report['durationSeconds']=round(time.monotonic()-started,3)
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','productionQueueUsed','removeBeforeCss','fullFortyThreeGraphHashesBeforeForeground','actualColdReaderUsesDownloadedArticle','absenceVerified','errorType','error']}))
    raise SystemExit(0 if report['passed'] else 1)

if __name__=='__main__':main()
