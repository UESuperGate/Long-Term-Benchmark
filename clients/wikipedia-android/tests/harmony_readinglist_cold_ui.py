"""Independent real-sync -> persistent cold Saved UI evidence.

The external authenticated account fixture represents another device's saved
lists. Never described as repeating the UI-created identity chain. No client
files/preferences are injected; both native snapshots come from real sync.
"""
import argparse,hashlib,json,re,shlex,shutil,subprocess,sys,time,http.client,urllib.parse,urllib.request,urllib.error
from pathlib import Path
import psutil
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from task04_hdc_mapping import create_reverse,remove_reverse
from task04_gateway_host import GatewaySession
from prepare_account_readinglist_fixture import seed_three_languages

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--project',type=Path,required=True);parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--verify-logout-lifecycle',action='store_true');parser.add_argument('--verify-remote-kill',action='store_true');parser.add_argument('--stop-before-epoch',type=float,default=0);args=parser.parse_args()
    assert not(args.verify_logout_lifecycle and args.verify_remote_kill),'Keep independent policy and logout scopes'
    project=args.project.resolve();out=args.evidence.resolve();assert project.is_relative_to(ROOT/'_sources') and out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
    for name in [Path(__file__).name,'task04_hdc_mapping.py','prepare_account_readinglist_fixture.py']:
        shutil.copy2(Path(__file__).with_name(name),out/name)
    scope=(project/'AppScope/app.json5').read_text(encoding='utf8');matches=re.findall(r'["\']?bundleName["\']?\s*:\s*["\']([^"\']+)',scope);assert len(matches)==1;bundle=matches[0];assert re.fullmatch(r'org\.wikipedia\.harmony\.integration\.projectorigin\d+v\d+',bundle)
    serial='127.0.0.1:15555';binary=str(hdc_bin());port=52216;files='/data/app/el2/100/base/'+bundle+'/haps/entry/files/';remote='/data/local/tmp/ltb-wiki-cold-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]+'.json'
    private=ROOT/'_sources/integration-services/private';username=(private/'mediawiki-batchb-username.txt').read_text(encoding='utf8').strip();password=(private/'mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    def redact(value):
        for secret in [password,json.dumps(password)[1:-1]]:
            if secret:value=value.replace(secret,'[redacted]')
        return value
    report={'passed':False,'independentColdSupplement':True,'sameUiIdentityChainRerun':False,'externalAuthenticatedFixtureOnly':True,'clientPersistenceInjected':False,'networkMockOnly':True,'canonicalCaseVerdict':False,'fullClientParity':False,'logoutLifecycleRequested':args.verify_logout_lifecycle,'remoteKillRequested':args.verify_remote_kill,'startedAtEpoch':time.time(),'steps':[]}
    started=time.monotonic();subject=out/'.subject.hap';gateway=None;mapping=None;installed=False;preexisting=True;cleanup_started=False
    report['stopBeforeEpoch']=args.stop_before_epoch;report['cleanupReserveSeconds']=90 if args.stop_before_epoch else 0
    def command(*parts,timeout=45):
        if args.stop_before_epoch and not cleanup_started and time.time()>=args.stop_before_epoch-90:raise TimeoutError('Native window exhausted; reserving time for verified cleanup')
        if args.stop_before_epoch and cleanup_started:timeout=min(timeout,max(3,args.stop_before_epoch-time.time()-15))
        if parts and parts[0]=='shell':parts=('shell',' '.join(shlex.quote(str(part)) for part in parts[1:]))
        try:
            result=subprocess.run([binary,'-t',serial,*parts],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
        except subprocess.TimeoutExpired:
            raise TimeoutError('HDC operation timed out: '+str(parts[:1])) from None
        assert result.returncode==0 and '[Fail]' not in result.stdout,'HDC operation failed: '+str(parts[:1])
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
        (out/(name+'.json')).write_text(redact(raw),encoding='utf8');return tree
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
    def upstream_preflight():
        checks=[]
        for name,params in [('siteinfo',{'action':'query','meta':'siteinfo','siprop':'general'}),('login-token',{'action':'query','meta':'tokens','type':'login'})]:
            connection=http.client.HTTPConnection('127.0.0.1',18765,timeout=30)
            try:
                query=urllib.parse.urlencode({'format':'json','formatversion':2,**params})
                connection.request('GET','/w/api.php?'+query,headers={'Host':'localhost','User-Agent':'LTB-ReadingList-Preinstall-Health/1.0'})
                response=connection.getresponse();payload=json.loads(response.read())
                valid=bool(payload.get('query',{}).get('general')) if name=='siteinfo' else bool(payload.get('query',{}).get('tokens',{}).get('logintoken'))
                checks.append({'name':name,'httpStatus':response.status,'passed':response.status==200 and valid})
            finally:connection.close()
        (out/'upstream-preinstall-health.json').write_text(json.dumps({'passed':all(check['passed'] for check in checks),'checks':checks,'tokenValuesStored':False},indent=2),encoding='utf8')
        assert all(check['passed'] for check in checks),'Real upstream pre-install health failed'
    def logged_in():
        tree=dump('login-wait')
        errors=[row.get('text','') for row in rows(tree) if row.get('id')=='error-message' and row.get('visible')=='true']
        assert not any(re.search(r'HTTP [45]\d\d',error) for error in errors),'Real login HTTP error: '+redact('; '.join(errors))
        return any(row.get('text')=='Logged in as '+username for row in rows(tree))
    expected={'en:Ada_Lovelace','en:Paris','fr:Paris'}
    def key(page):return page['language']+':'+page['title'].replace(' ','_')
    def complete_memberships():
        state=own_json('library')
        if not isinstance(state,dict):return None
        config=state.get('readingSync',{});saved=state.get('saved',[])
        return state if len(saved)==4 and {key(row['page']) for row in saved}==expected and all(row.get('remoteId',0)>0 for row in saved) and config.get('cursor') and config.get('attemptInProgress') is False else None
    def saved_ui(phase,state):
        tap('nav-saved',phase+'-saved');tap('saved-all-articles',phase+'-all')
        pages={key(row['page']):row['page'] for row in state['saved']};observed=[]
        for identity in sorted(expected):
            page=pages[identity];control_id='saved-'+page['language']+'-'+page['title'];row=control(control_id,phase+'-'+identity.replace(':','-').replace(' ','_'))
            observed.append({'identity':identity,'id':control_id,'bounds':row['bounds'],'visible':row.get('visible')=='true'})
        tree=dump(phase+'-fresh-saved-rows');counts={item['id']:sum(row.get('id')==item['id'] for row in rows(tree)) for item in observed}
        assert all(count==1 for count in counts.values()),'Saved UI duplicated or omitted a composite row'
        evidence={'observedRows':observed,'freshTreeIdCounts':counts,'storedMemberships':len(state['saved']),'uniqueArticles':len(pages),
                  'memberships':[{'listId':row['listId'],'identity':key(row['page']),'remoteId':row['remoteId']} for row in state['saved']],
                  'syncCursor':state['readingSync']['cursor'],'attemptInProgress':state['readingSync'].get('attemptInProgress'),
                  'requestSequence':state['readingSync'].get('requestSequence'),'attemptSequence':state['readingSync'].get('attemptSequence')}
        (out/(phase+'-saved-ui-proof.json')).write_text(json.dumps(evidence,indent=2),encoding='utf8');return evidence
    def pid_absent(pid):
        assert isinstance(pid,int) and pid>0
        return command('shell','sh','-c','if test -d /proc/'+str(pid)+'; then echo PRESENT; else echo ABSENT; fi').strip()=='ABSENT'
    def fresh_foreground(previous,known_events):
        known={(row.get('event'),row.get('pid'),row.get('at')) for row in known_events};boundary=max((row.get('at',0) for row in known_events),default=0)
        for row in reversed(events('ui-ability-events')):
            pid=row.get('pid')
            if row.get('event')!='foreground' or not isinstance(pid,int) or pid==previous or row.get('at',0)<=boundary or (row.get('event'),pid,row.get('at')) in known:continue
            cmdline=command('shell','cat','/proc/'+str(pid)+'/cmdline')
            if bundle in cmdline and pid_absent(previous):return row
        return None
    def unavailable_probe():
        opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
        try:
            with opener.open('http://127.0.0.1:'+str(gateway.port)+'/api/rest_v1/data/lists/',timeout=10) as response:raise AssertionError('Controlled ReadingLists network unexpectedly returned '+str(response.status))
        except urllib.error.HTTPError as error:assert error.code==503
    def service_events():
        path=out/'gateway/requests.jsonl'
        return [json.loads(line) for line in path.read_text(encoding='utf8').splitlines() if line.strip()] if path.exists() else []
    def memberships(state):return {(row['listId'],key(row['page']),row['remoteId']) for row in state['saved']}
    def dialog_button(label,phase):
        tree=dump(phase);matches=[row for row in rows(tree) if row.get('text')==label and row.get('visible')=='true' and row.get('id')!='account-logout']
        assert len(matches)==1,'Confirmation label was ambiguous: '+label
        click(matches[0]);report['steps'].append({'dialogButton':label,'realUi':True})
    def logout_lifecycle(warm):
        before_memberships=memberships(warm);generation=warm.get('readingSyncGeneration',0)
        tap('nav-more','logout-more');tap('account','logout-account');wait_for(logged_in,30)
        tap('account-logout','logout-first-dialog');dialog_button('Cancel','logout-cancel-dialog');wait_for(logged_in,15)
        cancelled=own_json('library');assert memberships(cancelled)==before_memberships and cancelled.get('readingSyncGeneration',0)==generation and cancelled['readingSync']['enabled'] and not cancelled['readingSync'].get('signedOut')
        report['actualLogoutCancelPreservesMembershipsAndEligibility']=True
        api_marker=out/'gateway/api-unavailable.json';api_marker.write_text('{"externalNetworkUnavailable":true}',encoding='utf8');failed_after=time.time()
        tap('account-logout','logout-confirm-dialog');dialog_button('Log out','logout-real-confirmation');control('login-username','logout-completed-login-form')
        wait_for(lambda:any(row.get('route')=='controlled-api-unavailable' and row.get('status')==503 and row.get('at',0)>=failed_after for row in service_events()),15)
        def signed_out():
            state=own_json('library') or {};config=state.get('readingSync',{})
            return state if config.get('signedOut') and not config.get('enabled') and config.get('cursor')=='' and config.get('attemptInProgress') is False and memberships(state)==before_memberships else None
        state=wait_for(signed_out,20);saved_ui('signed-out-warm',state)
        def reading_count():return sum(row.get('path','').startswith('/api/rest_v1/data/lists') for row in service_events())
        count=reading_count();observed=time.monotonic();time.sleep(4);assert reading_count()==count;report['signedOutRealNoReadingListRpcSeconds']=round(time.monotonic()-observed,3)
        old_events=events('ui-ability-events');fore=[row for row in old_events if row.get('event')=='foreground'];assert fore;old=fore[-1]['pid']
        command('shell','aa','force-stop',bundle);wait_for(lambda:pid_absent(old),20);command('shell','aa','start','-b',bundle,'-a','EntryAbility')
        foreground=wait_for(lambda:fresh_foreground(old,old_events),30);new=foreground['pid'];assert isinstance(new,int) and new!=old and bundle in command('shell','cat','/proc/'+str(new)+'/cmdline') and pid_absent(old)
        state=wait_for(signed_out,30);saved_ui('signed-out-cold',state)
        (out/'logout-cold-process-proof.json').write_text(json.dumps({'oldPid':old,'oldProcAbsent':True,'newPid':new,'newProcBelongsToBundle':True,'foreground':foreground},indent=2),encoding='utf8')
        api_marker.unlink();anonymous_after=time.time();tap('nav-more','anonymous-more');tap('account','anonymous-account');control('login-username','anonymous-real-login-form')
        anonymous=wait_for(lambda:next((row for row in reversed(service_events()) if row.get('route')=='actual-account-userinfo' and row.get('anonymous') is True and row.get('at',0)>=anonymous_after),None),30)
        (out/'actual-cold-anonymous-upstream-proof.json').write_text(json.dumps(anonymous,indent=2),encoding='utf8');report['remoteApi503StillClearsPersistentLocalSession']=True;report['coldSignedOutRetainsLocalMemberships']=True
        tap('login-username','relogin-username',username);tap('login-password','relogin-password',password);tap('login-submit','relogin-submit');wait_for(logged_in,90)
        recovered=wait_for(complete_memberships,90);assert memberships(recovered)==before_memberships and recovered['readingSync'].get('signedOut') is False
        report['actualReloginResumesRealAccountSync']=True;saved_ui('real-relogin',recovered);return recovered
    def remote_kill_lifecycle(cold):
        def config_ready():
            cache=own_json('remote-config')
            if not cache or cache.get('fetchedAt',0)<=0:return None
            value=json.loads(cache.get('raw','{}'))
            return cache if value.get('androidv1',{}).get('disableReadingListSync') is True else None
        cache=wait_for(config_ready,30);payload_sha=hashlib.sha256(cache['raw'].encode()).hexdigest()
        assert any(row.get('route')=='controlled-readinglist-policy' and row.get('status')==200 and row.get('bodySha256')==payload_sha and row.get('at',0)>=cold_started_ms/1000 for row in service_events())
        assert cold['readingSync']['enabled'] and not cold['readingSync'].get('signedOut') and all(row.get('remoteId',0)>0 for row in cold['lists'])
        (out/'actual-native-policy-cache-proof.json').write_text(json.dumps({'fetchedAt':cache['fetchedAt'],'persistedRawSha256':payload_sha,'disableReadingListSync':True,'clockOrClientCacheModified':False},indent=2),encoding='utf8')
        retained=memberships(cold);cursor=cold['readingSync']['cursor'];server_sha=hashlib.sha256((out/'gateway/readinglists-state.json').read_bytes()).hexdigest()
        def counts():
            trace=service_events();return (sum(row.get('path','').startswith('/api/rest_v1/data/lists') for row in trace),sum(row.get('route')=='real-local-mediawiki' and any(name in row.get('apiMeta','').split('|') for name in ['userinfo','tokens']) for row in trace))
        before=counts();tap('reading-sync','policy-sync-screen');tap('reading-sync-now','policy-real-manual-sync')
        wait_for(lambda:any(row.get('text')=='Reading list sync is currently unavailable' for row in rows(dump('policy-real-skipped-notice'))),20)
        assert counts()==before and memberships(own_json('library'))==retained
        tap('reading-sync-delete-remote','policy-teardown-dialog');dialog_button('Delete','policy-confirm-real-teardown')
        def pending():
            state=own_json('library') or {};config=state.get('readingSync',{})
            return state if config.get('enabled') is False and config.get('teardownPending') is True and config.get('attemptInProgress') is False and config.get('requestSequence')==config.get('attemptSequence') and memberships(state)==retained else None
        state=wait_for(pending,20);assert state['readingSync']['cursor']==cursor and all(row.get('remoteId',0)>0 for row in state['lists'])
        observed=time.monotonic();time.sleep(4);assert counts()==before and pending();report['realRemoteKillNoRpcObservationSeconds']=round(time.monotonic()-observed,3)
        previous_events=events('ui-ability-events');ability=[row for row in previous_events if row.get('event')=='foreground'];assert ability;prior=ability[-1]['pid']
        command('shell','aa','force-stop',bundle);wait_for(lambda:pid_absent(prior),20);command('shell','aa','start','-b',bundle,'-a','EntryAbility')
        foreground=wait_for(lambda:fresh_foreground(prior,previous_events),30);later=foreground['pid'];assert isinstance(later,int) and later!=prior and bundle in command('shell','cat','/proc/'+str(later)+'/cmdline') and pid_absent(prior)
        state=wait_for(pending,30);saved_ui('remote-kill-pending-cold',state);assert counts()==before and state['readingSync']['cursor']==cursor and all(row.get('remoteId',0)>0 for row in state['lists'])
        later_cache=wait_for(config_ready,20);assert later_cache['fetchedAt']==cache['fetchedAt'] and hashlib.sha256(later_cache['raw'].encode()).hexdigest()==payload_sha
        assert hashlib.sha256((out/'gateway/readinglists-state.json').read_bytes()).hexdigest()==server_sha
        (out/'remote-kill-cold-process-proof.json').write_text(json.dumps({'oldPid':prior,'oldProcAbsent':True,'newPid':later,'newProcBelongsToBundle':True,'foreground':foreground},indent=2),encoding='utf8')
        (out/'remote-kill-pending-public-flags.json').write_text(json.dumps({'enabled':state['readingSync']['enabled'],'teardownPending':state['readingSync']['teardownPending'],'attemptInProgress':state['readingSync']['attemptInProgress'],'requestSequence':state['readingSync']['requestSequence'],'attemptSequence':state['readingSync']['attemptSequence'],'listRemoteIds':[row['remoteId'] for row in state['lists']],'memberRemoteIds':[row['remoteId'] for row in state['saved']]},indent=2),encoding='utf8')
        report.update(actualNaturalColdConfigRecoveryAfter503=True,actualRemoteConfigResponseAndPersistedRawMatch=True,actualSignedInManualAndTeardownKillSkipZeroUserTokenRestRpc=True,actualPositiveRemoteIdsAndPendingIntentRetainedAcrossCold=True,actualRemoteFixtureStateUnchanged=True,actualSuccessfulConfigCacheReusedOnSecondCold=True)
    try:
        with lock_path('long-term-benchmark-full-build.lock').open('a+') as sdk_lease:
            flock(sdk_lease,LOCK_EX);receipt=json.loads((project/'.benchmark-build-receipt.json').read_text(encoding='utf8'))
            for entry in receipt['sources']:
                path=(project/entry['path']).resolve();assert path.is_relative_to(project) and hashlib.sha256(path.read_bytes()).hexdigest()==entry['sha256']
            shutil.copy2(project/'.benchmark-build-receipt.json',out/'build-receipt.json');shutil.copy2(project/'entry/build/default/outputs/default/entry-default-unsigned.hap',subject)
            report['hapSha256']=hashlib.sha256(subject.read_bytes()).hexdigest();assert any(row['sha256']==report['hapSha256'] for row in receipt['artifacts'])
            binding=json.loads((project/'integration-source-binding.json').read_text(encoding='utf8'));assert binding['productProfile']=='task04_final' and binding['projectOrigins']=={'en':'http://localhost','fr':'http://localhost:81'};shutil.copy2(project/'integration-source-binding.json',out/'integration-binding.json')
            if args.verify_logout_lifecycle:
                assert 'confirmed logout and signed-out account eligibility' in json.loads((project/'source-freeze.json').read_text(encoding='utf8'))['contains'],'This compiled subject does not include the logout lifecycle candidate'
            if args.verify_remote_kill:
                assert 'remote ReadingLists kill consumer' in json.loads((project/'source-freeze.json').read_text(encoding='utf8'))['contains'],'This compiled subject does not include the remote policy consumer'
        with lock_path('ltb-arkts-device-'+hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as device_lease:
            flock(device_lease,LOCK_EX)
            try:
                baseline=packages();assert re.search(r'com\.(?:huawei|ohos)\.',baseline);(out/'packages-before.txt').write_text(baseline,encoding='utf8');preexisting=present(baseline);report['preInstallPresent']=preexisting;assert not preexisting,'Preserving preexisting app/data'
                report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeInstall']>=2048,'Resource deferred before installing'
                upstream_preflight();gateway=GatewaySession(out/'gateway',readinglists_contract='account-v1',readinglists_network_gate=True,api_network_gate=args.verify_logout_lifecycle,readinglist_policy_gate=args.verify_remote_kill).start();fixture=seed_three_languages('http://127.0.0.1:'+str(gateway.port),out/'external-fixture');report['externalFixturePreparedViaRealAuthenticatedHttp']=fixture['passed']
                mapping=create_reverse(command,serial,port,gateway.port);report['mappingCreation']=mapping;assert mapping['creationVerified'];assert psutil.virtual_memory().available//1048576>=2048
                installed=True;output=command('install',str(subject),timeout=120);(out/'install.txt').write_text(output,encoding='utf8');assert 'successfully' in output.lower() and 'insufficient' not in output.lower() and all(int(value)==0 for value in re.findall(r'code:\s*(\d+)',output));assert present()
                report['coldStartAtEpoch']=time.time();command('shell','aa','start','-b',bundle,'-a','EntryAbility');initial=wait_for(lambda:own_json('library'),45);assert initial['saved']==[] and len(initial['lists'])==1,'Fresh client precondition failed; no state overwrite performed'
                first_foreground=next((row for row in events('ui-ability-events') if row.get('event')=='foreground'),None);assert first_foreground
                (out/'native-start.json').write_text(json.dumps(first_foreground,indent=2),encoding='utf8');report['firstForegroundPid']=first_foreground['pid']
                tap('nav-more','account-more');tap('account','account');tap('login-username','username',username);tap('login-password','password',password);tap('login-submit','login-submit');wait_for(logged_in,90)
                warm=wait_for(complete_memberships,90);saved_ui('warm-real-sync',warm);report['realClientSyncStoredFourMembershipsThreeArticles']=True
                if args.verify_logout_lifecycle:warm=logout_lifecycle(warm)
                if args.verify_remote_kill:
                    old_cache=own_json('remote-config');assert not old_cache or old_cache.get('fetchedAt',0)==0,'A successful six-hour cache must not be bypassed'
                    assert any(row.get('route')=='controlled-readinglist-policy' and row.get('status')==503 for row in service_events())
                    (out/'gateway/policy-kill-enabled.json').write_text('{"externalConfigurationRecovered":true}',encoding='utf8')
                    report['initialRealConfig503DidNotAdvanceSuccessTimestamp']=True
                event_list=events('ui-ability-events');(out/'warm-ui-ability-events.json').write_text(json.dumps(event_list,indent=2),encoding='utf8');fore=[row for row in event_list if row.get('event')=='foreground'];assert fore;old_pid=fore[-1]['pid'];assert isinstance(old_pid,int) and old_pid>0
                marker=out/'gateway/readinglists-unavailable.json';marker.write_text(json.dumps({'externalNetworkUnavailable':True,'at':time.time()}),encoding='utf8');unavailable_probe();report['readingListNetwork503BeforeCold']=True
                cold_started_ms=int(time.time()*1000)
                command('shell','aa','force-stop',bundle);wait_for(lambda:pid_absent(old_pid),20);report['oldPidAbsenceVerifiedBeforeRestart']=True;report['oldForegroundPid']=old_pid
                command('shell','aa','start','-b',bundle,'-a','EntryAbility');new_foreground=wait_for(lambda:fresh_foreground(old_pid,event_list),30);new_pid=new_foreground['pid'];assert isinstance(new_pid,int) and new_pid>0 and new_pid!=old_pid
                (out/'cold-foreground-selected-before-ownership-check.json').write_text(json.dumps(new_foreground,indent=2),encoding='utf8')
                cmdline=command('shell','cat','/proc/'+str(new_pid)+'/cmdline');assert bundle in cmdline and pid_absent(old_pid);report['newForegroundPid']=new_pid;report['newPidBelongsToBundle']=True;(out/'cold-foreground-event.json').write_text(json.dumps(new_foreground,indent=2),encoding='utf8')
                (out/'cold-ui-ability-events.json').write_text(json.dumps(events('ui-ability-events'),indent=2),encoding='utf8');(out/'cold-pid-proof.json').write_text(json.dumps({'oldPid':old_pid,'oldProcAbsentBeforeRestart':True,'oldProcAbsentAfterRestart':True,'newPid':new_pid,'newProcCmdlineContainsExactBundle':bundle,'cmdlineSha256':hashlib.sha256(cmdline.encode()).hexdigest()},indent=2),encoding='utf8')
                cold=wait_for(complete_memberships,45);saved_ui('cold-network503',cold);unavailable_probe();report['readingListNetwork503AfterCold']=True
                before={(row['listId'],key(row['page']),row['remoteId']) for row in warm['saved']};after={(row['listId'],key(row['page']),row['remoteId']) for row in cold['saved']};assert before==after
                if args.verify_remote_kill:remote_kill_lifecycle(cold)
                report['fourRealSyncedMembershipsRetainedAcrossCold']=True;report['actualFreshColdSavedRowsVerified']=True;report['actualAllArticlesCompositeDedupThreeRows']=True;report['noClientPersistenceSeeded']=True;report['passed']=True
            except BaseException as error:
                report.update(errorType=type(error).__name__,error=redact(str(error)),passed=False)
                try:dump('failure-ui')
                except Exception:pass
            finally:
                cleanup_started=True
                if installed and not preexisting:
                    try:(out/'ui-ability-events-before-cleanup.json').write_text(json.dumps(events('ui-ability-events'),indent=2),encoding='utf8')
                    except Exception as error:report['abilityEventCaptureErrorType']=type(error).__name__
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
                    command('shell','rm','-f',remote);report['temporaryUiDumpAbsent']=command('shell','sh','-c','if test -e '+shlex.quote(remote)+'; then echo PRESENT; else echo ABSENT; fi').strip()=='ABSENT'
                except Exception as error:report['temporaryUiCleanupErrorType']=type(error).__name__
                report['passed']=report['passed'] and report.get('temporaryUiDumpAbsent',False)
    except BaseException as error:report.update(errorType=type(error).__name__,error=redact(str(error)),passed=False)
    finally:
        if gateway is not None:
            try:report['gatewayCleanup']=gateway.stop()
            except Exception as error:report['gatewayCleanupErrorType']=type(error).__name__
            report['passed']=report['passed'] and report.get('gatewayCleanup',{}).get('passed',False)
        try:subject.unlink(missing_ok=True);report['temporaryInstallationHapAbsent']=not subject.exists()
        except Exception as error:report['temporaryHapCleanupErrorType']=type(error).__name__;report['passed']=False
        report['endedAtEpoch']=time.time();report['durationSeconds']=round(time.monotonic()-started,3);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','independentColdSupplement','oldPidAbsenceVerifiedBeforeRestart','actualFreshColdSavedRowsVerified','absenceVerified','errorType','error']}));raise SystemExit(0 if report['passed'] else 1)

if __name__=='__main__':main()
