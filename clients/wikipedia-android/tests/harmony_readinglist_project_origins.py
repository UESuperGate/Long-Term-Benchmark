"""Controlled WikiSite project origins through real UI and account-authenticated service.
Preparation only until explicitly scheduled. No Room/Library writes or fake authentication.
"""
import argparse,hashlib,json,re,shlex,shutil,subprocess,sys,time,http.client,urllib.parse
from pathlib import Path
import psutil
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
from ltb_paths import hdc_bin
from task04_hdc_mapping import create_reverse,remove_reverse
from task04_gateway_host import GatewaySession

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--project',type=Path,required=True);parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--controlled-setup-401-local-events',action='store_true');args=parser.parse_args()
    project=args.project.resolve();out=args.evidence.resolve()
    assert project.is_relative_to(ROOT/'_sources') and out.is_relative_to(ROOT/'audits');out.mkdir(exist_ok=False)
    for script,name in [(Path(__file__),'test-source.py'),(Path(__file__).with_name('task04_hdc_mapping.py'),'mapping-source.py')]:shutil.copy2(script,out/name)
    scope=(project/'AppScope/app.json5').read_text(encoding='utf8');matches=re.findall(r'["\']?bundleName["\']?\s*:\s*["\']([^"\']+)',scope)
    assert len(matches)==1;bundle=matches[0];assert re.fullmatch(r'org\.wikipedia\.harmony\.integration\.projectorigin\d+v\d+',bundle)
    serial='127.0.0.1:15555';binary=str(hdc_bin());port=52216
    files='/data/app/el2/100/base/'+bundle+'/haps/entry/files/'
    remote='/data/local/tmp/ltb-wiki-project-origin-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]+'.json'
    private=ROOT/'_sources/integration-services/private';username=(private/'mediawiki-batchb-username.txt').read_text(encoding='utf8').strip();password=(private/'mediawiki-batchb-password.txt').read_text(encoding='utf8').strip()
    def redact(value):
        for secret in [password,json.dumps(password)[1:-1]]:
            if secret:value=value.replace(secret,'[redacted]')
        return value
    started=time.monotonic();subject=out/'.subject.hap';gateway=None;mapping=None;installed=False;preexisting=True
    report={'passed':False,'startedAtEpoch':time.time(),'productionQueueUsed':True,'networkMockOnly':True,'accountAuthenticationReal':True,'projectPlatformRoutingChanged':False,'clientPersistenceSeeded':False,'canonicalCaseVerdict':False,'fullClientParity':False,'controlledSetup401LocalEvents':args.controlled_setup_401_local_events,'steps':[]}
    def command(*parts,timeout=45):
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
    def server_entries():
        path=out/'gateway/readinglists-state.json'
        if not path.exists():return []
        state=json.loads(path.read_text(encoding='utf8'))
        return [entry for owner in state['owners'].values() for entry in owner['entries'].values() if not entry.get('deleted')]
    def expected_entries():
        actual={(entry['project'],entry['title']) for entry in server_entries()}
        expected={('http://localhost','Ada_Lovelace'),('http://localhost','Paris'),('http://localhost:81','Paris')}
        return actual if expected.issubset(actual) else None
    def list_requests():
        path=out/'gateway/requests.jsonl'
        return [json.loads(line) for line in path.read_text(encoding='utf8').splitlines() if '/data/lists' in json.loads(line).get('path','')] if path.exists() else []
    def set_language(language,phase):
        tap('nav-more',phase+'-more');tap('settings',phase+'-settings');tap('settings-language',phase+'-language',language);tap('save-settings',phase+'-save')
        wait_for(lambda:own_json('library')['settings']['language']==language,30)
    def save_article(language,title,phase):
        set_language(language,phase)
        tap('nav-search',phase+'-search');tap('search-input',phase+'-query',title);tap('search-submit',phase+'-submit')
        prefix='search-save-'+language+'-'
        actual=wait_for(lambda:next((row['id'] for row in rows(dump(phase+'-search-results')) if row.get('id','').startswith(prefix) and row['id'][len(prefix):].replace(' ','_')==title and row.get('visible')=='true'),None),60)
        tap(actual,phase+'-save-article')
        wait_for(lambda:any(row['page']['language']==language and row['page']['title'].replace(' ','_')==title for row in own_json('library')['saved']),30)
    try:
        with lock_path('long-term-benchmark-full-build.lock').open('a+') as sdk_lease:
            flock(sdk_lease,LOCK_EX)
            receipt=json.loads((project/'.benchmark-build-receipt.json').read_text(encoding='utf8'));shutil.copy2(project/'.benchmark-build-receipt.json',out/'build-receipt.json')
            for entry in receipt['sources']:
                path=(project/entry['path']).resolve();assert path.is_relative_to(project) and hashlib.sha256(path.read_bytes()).hexdigest()==entry['sha256']
            shutil.copy2(project/'entry/build/default/outputs/default/entry-default-unsigned.hap',subject)
            report['hapSha256']=hashlib.sha256(subject.read_bytes()).hexdigest();assert any(row['sha256']==report['hapSha256'] for row in receipt['artifacts'])
            binding=json.loads((project/'integration-source-binding.json').read_text(encoding='utf8'))
            assert binding['projectOrigins']=={'en':'http://localhost','fr':'http://localhost:81'} and binding['controlledWikiSitesOnly'] and binding['networkMockOnly']
            assert not binding['serverPlatformRoutingChanged'] and not binding['serverProjectDataRewritten']
            shutil.copy2(project/'integration-source-binding.json',out/'integration-binding.json')
        with lock_path('ltb-arkts-device-'+hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as device_lease:
            flock(device_lease,LOCK_EX)
            try:
                baseline=packages();assert re.search(r'com\.(?:huawei|ohos)\.',baseline),'Full bundle inventory unavailable'
                (out/'packages-before.txt').write_text(baseline,encoding='utf8');preexisting=present(baseline);report['preInstallPresent']=preexisting
                assert not preexisting,'Preserving preexisting application and data'
                report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeInstall']>=2048,'Resource deferred before installation'
                upstream_preflight()
                gateway=GatewaySession(out/'gateway',readinglists_contract='account-v1',controlled_setup_401_once=args.controlled_setup_401_local_events).start()
                mapping=create_reverse(command,serial,port,gateway.port);report['mappingCreation']=mapping;assert mapping['creationVerified']
                assert psutil.virtual_memory().available//1048576>=2048,'Resource deferred before installation'
                installed=True;output=command('install',str(subject),timeout=120);(out/'install.txt').write_text(output,encoding='utf8')
                assert 'successfully' in output.lower() and 'insufficient' not in output.lower() and all(int(value)==0 for value in re.findall(r'code:\s*(\d+)',output));assert present()
                report['coldStartAtEpoch']=time.time();command('shell','aa','start','-b',bundle,'-a','EntryAbility');wait_for(lambda:own_json('library'),45)
                tap('nav-more','account-more');tap('account','account');tap('login-username','username',username);tap('login-password','password',password);tap('login-submit','login-submit')
                wait_for(logged_in,90);report['realLoginThroughUI']=True
                save_article('en','Ada_Lovelace','english-ada');save_article('en','Paris','english-paris');save_article('fr','Paris','french-paris')
                tap('nav-saved','saved');tap('reading-sync','sync-screen');tap('reading-sync-enable','enable-dialog')
                tree=dump('enable-confirmation');buttons=[row for row in rows(tree) if row.get('text')=='Enable' and row.get('visible')=='true'];assert len(buttons)==1;click(buttons[0])
                if args.controlled_setup_401_local_events:
                    def failed_setup_pending():
                        config=(own_json('library') or {}).get('readingSync',{})
                        failures=[row for row in list_requests() if row.get('method')=='POST' and row.get('path','').rstrip('/').endswith('/setup') and row.get('status')==401]
                        return config if len(failures)==1 and config.get('setupPending') and config.get('attemptInProgress') is False else None
                    config=wait_for(failed_setup_pending,45)
                    assert config.get('requestSequence')==config.get('attemptSequence')
                    (out/'completed401-pending-public-flags.json').write_text(json.dumps({key:config.get(key) for key in ['enabled','setupPending','requestSequence','attemptSequence','attemptInProgress']},indent=2),encoding='utf8')
                    report['authenticatedControlledSetup401Observed']=True
                    count=len(list_requests());set_language('en','post401-local-settings')
                    ada=next(row['page'] for row in own_json('library')['saved'] if row['page']['language']=='en' and row['page']['title'].replace(' ','_')=='Ada_Lovelace')
                    tap('nav-saved','post401-saved');tap('saved-all-articles','post401-all');tap('saved-en-'+ada['title'],'post401-read-real-article')
                    wait_for(lambda:any(row['page']['language']=='en' and row['page']['title'].replace(' ','_')=='Ada_Lovelace' for row in own_json('library')['history']),45)
                    observation=time.monotonic();time.sleep(4);assert len(list_requests())==count,'Local settings/history secretly retried completed 401'
                    config=own_json('library')['readingSync'];assert config['setupPending'] and config['attemptInProgress'] is False and config['requestSequence']==config['attemptSequence']
                    report['actualLocalSettingsAndHistoryLeave401Pending']=True;report['local401NegativeObservationSeconds']=round(time.monotonic()-observation,3);report['manualRefreshDuring401LocalObservation']=False
                    tap('nav-saved','post401-manual-saved');tap('reading-sync','post401-manual-sync');tap('reading-sync-now','post401-explicit-manual-refresh')
                    report['explicitManualRefreshInvokedAfterLocalNegative']=True
                actual=wait_for(expected_entries,120)
                state=own_json('library');assert state['readingSync']['enabled'] and not state['readingSync']['setupPending']
                snapshot={'serverProjectsAndTitles':[{'project':project,'title':title} for project,title in sorted(actual)],'localSaved':[{'language':row['page']['language'],'title':row['page']['title']} for row in state['saved']]}
                (out/'project-identity-readback.json').write_text(json.dumps(snapshot,indent=2),encoding='utf8')
                report['threeExactControlledProjectIdentities']=True;report['sameTitleLanguagesRemainDistinct']=True
                if args.controlled_setup_401_local_events:
                    report['manualRefreshCompletesAfterControlled401']=True
                    title='Explicit user change '+str(int(time.time()))
                    tap('nav-saved','post401-user-change-saved');tap('saved-collections','post401-user-change-collections');tap('new-list','post401-user-change-new');tap('list-name','post401-user-change-title',title)
                    save=control('save-list','post401-user-change-save');before=len(list_requests());clicked=time.time();click(save)
                    def remote_named_list():
                        path=out/'gateway/readinglists-state.json'
                        if not path.exists():return False
                        state=json.loads(path.read_text(encoding='utf8'))
                        return any(row.get('name')==title for owner in state['owners'].values() for row in owner['lists'].values())
                    wait_for(remote_named_list,60)
                    calls=[row for row in list_requests()[before:] if row.get('method')=='POST' and row.get('path','').rstrip('/')=='/api/rest_v1/data/lists' and row.get('status')==200];assert calls
                    report['actualUserListChangeAutomaticallySyncs']=True;report['userListCreateHttpSecondsAfterRealClickDispatch']=round(calls[0]['at']-clicked,3);report['manualRefreshForUserListChange']=False

                # Settings is a genuine local UI mutation, not a Library write from the test.
                stable_since=time.monotonic();last_count=len(list_requests());deadline=stable_since+45
                while time.monotonic()-stable_since<3:
                    assert time.monotonic()<deadline,'ReadingLists requests did not settle before local-only observation'
                    time.sleep(.3);count=len(list_requests())
                    if count!=last_count:stable_since=time.monotonic();last_count=count
                before=len(list_requests());set_language('en','local-language-change');observed=time.monotonic();time.sleep(4)
                after=len(list_requests());report['localSettingsObservationSeconds']=round(time.monotonic()-observed,3);report['listRequestsBeforeLocalSettings']=before;report['listRequestsAfterLocalSettings']=after
                assert after==before,'Local settings unexpectedly scheduled ReadingLists sync';report['localSettingsDoNotTriggerRemoteSync']=True
                command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility');wait_for(lambda:own_json('library'),45)
                state=own_json('library');keys={(row['page']['language'],row['page']['title'].replace(' ','_')) for row in state['saved']}
                assert {('en','Ada_Lovelace'),('en','Paris'),('fr','Paris')}.issubset(keys);assert expected_entries()
                report['coldRestoresDistinctLanguageMemberships']=True;report['passed']=True
            except BaseException as error:
                report.update(errorType=type(error).__name__,error=redact(str(error)),passed=False)
                try:dump('failure-ui')
                except Exception:pass
            finally:
                if installed and not preexisting:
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
                    command('shell','rm','-f',remote);command('shell','sh','-c','test ! -e '+shlex.quote(remote));report['temporaryUiDumpAbsent']=True
                except Exception as error:report['temporaryUiCleanupErrorType']=type(error).__name__
    except BaseException as error:report.update(errorType=type(error).__name__,error=redact(str(error)),passed=False)
    finally:
        if gateway is not None:
            try:report['gatewayCleanup']=gateway.stop()
            except Exception as error:report['gatewayCleanupErrorType']=type(error).__name__
            report['passed']=report['passed'] and report.get('gatewayCleanup',{}).get('passed',False)
        try:subject.unlink(missing_ok=True);report['temporaryInstallationHapAbsent']=not subject.exists()
        except Exception as error:report['temporaryHapCleanupErrorType']=type(error).__name__;report['passed']=False
        report['endedAtEpoch']=time.time();report['durationSeconds']=round(time.monotonic()-started,3);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ['passed','threeExactControlledProjectIdentities','localSettingsDoNotTriggerRemoteSync','absenceVerified','errorType','error']}))
    raise SystemExit(0 if report['passed'] else 1)

if __name__=='__main__':main()
