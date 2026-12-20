"""Full pinned Android role UI smoke; no legacy action-prefix adapter or state injection."""
import argparse
import contextlib
import sqlite3
import tempfile
import hashlib
import json
import re
import shutil
import subprocess
import sys
import time
import psutil
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import android_sdk
from ltb_filelock import flock,lock_path,LOCK_EX
from cleanup_owned_anr import close_owned_anr
from task04_apk_identity import apk_identity


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--build-report',type=Path,required=True)
    parser.add_argument('--role',choices=['base','final'],required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--serial',default='emulator-5554')
    parser.add_argument('--article-fixture',type=Path,required=True)
    parser.add_argument('--verify-delete-undo',action='store_true')
    parser.add_argument('--subscription-probe-build-report',type=Path)
    args=parser.parse_args()
    assert args.role=='final','This full article flow requires final Saved UI'
    title=json.loads(args.article_fixture.read_text(encoding='utf8'))['title']
    out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    receipt=json.loads(args.build_report.read_text(encoding='utf8'))
    expected={'base':'8b7427f178b619aeb585fbcbb8a02e5ea0f0b68c','final':'12d1dd2bffea3db7ead5a69b2025bcbf287fe64d'}[args.role]
    assert receipt['passed'] and receipt['androidCommit']==expected
    apk=Path(receipt['artifact']['path'])
    with apk.open('rb') as stream:assert hashlib.file_digest(stream,'sha256').hexdigest()==receipt['artifact']['sha256']
    shutil.copy2(args.build_report,out/'build-receipt.json')
    shutil.copy2(Path(__file__),out/'test-source.py')
    shutil.copy2(Path(__file__).with_name('cleanup_owned_anr.py'),out/'anr-cleanup-source.py')
    package='org.wikipedia.integration'
    production_manifest=apk_identity(apk,android_sdk())
    assert production_manifest['package']==package
    shutil.copy2(Path(__file__).with_name('task04_apk_identity.py'),out/'apk-identity-source.py')
    assert any(row.get('file')=='app/build.gradle' and row.get('new')=="applicationId '"+package+"'" for row in receipt['integrationBindings']), 'Unexpected package binding'
    adb=str(android_sdk()/'platform-tools/adb.exe')
    report={'kind':'complete-pinned-product-native-ui-smoke','passed':False,'role':args.role,
            'androidCommit':expected,'artifact':receipt['artifact'],'behaviors':{},'steps':[],
            'fullClientParity':False,'taskBindingsChanged':False,'agentResultStarted':False,
            'testSourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
    report['productionManifest']=production_manifest
    preexisting=True;attempted=False;reverse_added=False
    probe_package=package+'.test';probe_attempted=False;probe_preexisting=True;probe=None
    if args.subscription_probe_build_report:
        probe=json.loads(args.subscription_probe_build_report.read_text(encoding='utf8'))
        assert probe['passed'] and probe['androidCommit']==expected
        assert probe['productionApk']['sha256']==receipt['artifact']['sha256']
        with Path(probe['artifact']['path']).open('rb') as stream:assert hashlib.file_digest(stream,'sha256').hexdigest()==probe['artifact']['sha256']
        report['probeManifest']=apk_identity(probe['artifact']['path'],android_sdk())
        probe_package=report['probeManifest']['package']
        assert report['probeManifest']['targetPackage']==package
        assert report['probeManifest']['runner']=='androidx.test.runner.AndroidJUnitRunner'
        assert probe_package!=package and probe_package.startswith('org.wikipedia.')
        shutil.copy2(args.subscription_probe_build_report,out/'subscription-probe-build-reference.json')
    remote_xml='/sdcard/ltb-wikipedia-'+hashlib.sha256(str(out).encode()).hexdigest()[:16]+'.xml'

    def command(*parts,timeout=40):
        result=subprocess.run([adb,'-s',args.serial,*parts],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
        assert result.returncode==0,result.stdout+result.stderr
        return result.stdout

    def present():
        return 'package:'+package in command('shell','pm','list','packages',package).splitlines()

    def dump(name):
        attempts=[]
        for _ in range(4):
            command('shell','rm','-f',remote_xml)
            result=subprocess.run([adb,'-s',args.serial,'shell','uiautomator','dump',remote_xml],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=45)
            readback=subprocess.run([adb,'-s',args.serial,'shell','cat',remote_xml],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=20)
            attempt={'exitCode':result.returncode,'stdout':result.stdout,'stderr':result.stderr,'freshReadExitCode':readback.returncode}
            attempts.append(attempt)
            if readback.returncode==0 and readback.stdout.strip():
                try:
                    tree=ET.fromstring(readback.stdout)
                    (out/(name+'.xml')).write_text(readback.stdout,encoding='utf8')
                    attempt['freshXmlParsed']=True
                    (out/(name+'-dump.json')).write_text(json.dumps(attempts,indent=2),encoding='utf8')
                    return tree
                except ET.ParseError as error:attempt['xmlParseError']=str(error)
            time.sleep(.7)
        (out/(name+'-dump.json')).write_text(json.dumps(attempts,indent=2),encoding='utf8')
        raise AssertionError('Fresh UI XML unavailable; dump stdout/stderr preserved')

    def find(tree,value):
        enabled=[n for n in tree.iter('node') if n.get('enabled')=='true']
        exact=[n for n in enabled if value in (n.get('resource-id'),n.get('text'),n.get('content-desc'))]
        if exact:return exact
        # Compose can merge a row title and its secondary text into one node.
        return [n for n in enabled if any('\n' in label and label.split('\n',1)[0]==value for label in [n.get('text',''),n.get('content-desc','')])]

    def tap_node(node,name,text=None):
        bounds=list(map(int,re.findall(r'\d+',node.get('bounds',''))));assert len(bounds)==4
        command('shell','input','tap',str((bounds[0]+bounds[2])//2),str((bounds[1]+bounds[3])//2))
        if text is not None:
            existing=node.get('text','')
            if existing:
                command('shell','input','keyevent','KEYCODE_MOVE_END')
                command('shell','input','keyevent',*['KEYCODE_DEL']*len(existing))
            command('shell','input','text',text.replace(' ','%s'))
        report['steps'].append({'name':name,'bounds':node.get('bounds'),'realUi':True,'input':text is not None})
        time.sleep(.6)

    def tap(value,name,timeout=60,click=True):
        deadline=time.monotonic()+timeout
        attempt=0
        while time.monotonic()<deadline:
            try:tree=dump(name+'-before-'+str(attempt))
            except AssertionError as error:
                if 'Fresh UI XML unavailable' not in str(error):raise
                report.setdefault('transientUiReadRetries',[]).append({'step':name,'attempt':attempt,'error':'Fresh UI XML unavailable; per-attempt stdout/stderr retained'})
                attempt+=1;time.sleep(1);continue
            attempt+=1
            if find(tree,'android:id/aerr_close') and any('Wikipedia' in n.get('text','') and "isn't responding" in n.get('text','') for n in tree.iter('node')):
                raise RuntimeError('Wikipedia ANR appeared during native startup; preserving diagnostic evidence')
            if find(tree,'A Faster way to Search') and find(tree,'Close'):
                tap_node(find(tree,'Close')[0],'dismiss-wikipedia-search-widget-prompt')
                continue
            for overlay in ['com.android.permissioncontroller:id/permission_allow_button','Got it','No thanks','Not now',package+':id/fragment_onboarding_skip_button','Skip','Forward','Get started']:
                matches=find(tree,overlay)
                if matches and overlay!=value and (overlay not in ['Skip','Forward','Get started'] or not find(tree,value)):tap_node(matches[0],'dismiss-overlay');break
            else:
                matches=find(tree,value)
                if matches:
                    if click:tap_node(matches[0],name)
                    return
            time.sleep(.5)
        raise AssertionError('Control unavailable: '+value)

    def capture_owned_anr():
        windows=command('shell','dumpsys','window','windows')
        owner=bool(re.search(r'Application Not Responding: '+re.escape(package)+r'(?:[}\s#])',windows))
        if not owner:return
        state=command('shell','dumpsys','activity','lastanr')
        safe=re.sub(r'(?i)(token|password|cookie|authorization)[^\r\n]*','[REDACTED]',state)
        (out/'owned-lastanr-redacted.txt').write_text(safe,encoding='utf8')
        report['ownedAnrDetected']=True
        try:
            traces=command('shell','dumpsys','activity','lastanr-traces',timeout=60)
            sections=re.split(r'(?=----- pid \d+ at )',traces)
            owned=[section for section in sections if re.search(r'Cmd line:\s*'+re.escape(package)+r'(?:\s|$)',section)]
            safe=re.sub(r'(?i)(token|password|cookie|authorization)[^\r\n]*','[REDACTED]','\n'.join(owned))
            (out/'owned-anr-traces-redacted.txt').write_text(safe,encoding='utf8')
            report['ownedAnrTraceSections']=len(owned)
        except Exception as error:report['anrTraceWarning']=str(error)

    def database_snapshot(name):
        # Copy only this round's package; do not write app DB or retain raw data.
        for attempt in range(5):
            with tempfile.TemporaryDirectory(prefix='wiki-room-readonly-') as folder:
                target=Path(folder)/'wikipedia.db'
                def read(suffix):
                    return subprocess.run([adb,'-s',args.serial,'exec-out','run-as',package,'cat','databases/wikipedia.db'+suffix],capture_output=True,timeout=30)
                first=read('');assert first.returncode==0,'Own Room database unavailable'
                target.write_bytes(first.stdout)
                wal=read('-wal')
                if wal.returncode==0:target.with_name('wikipedia.db-wal').write_bytes(wal.stdout)
                second=read('')
                if first.stdout!=second.stdout:continue
                try:
                    with contextlib.closing(sqlite3.connect(target.as_uri()+'?mode=ro',uri=True)) as database:
                        assert database.execute('PRAGMA quick_check').fetchone()[0]=='ok'
                        lists=database.execute('SELECT id,listTitle FROM ReadingList').fetchall()
                        rows=database.execute('SELECT id,listId,wiki,apiTitle,lang,status,offline,mtime,atime FROM ReadingListPage WHERE apiTitle=?',(title,)).fetchall()
                    data={'readOnly':True,'fixtureTitle':title,'collections':[{'id':r[0],'title':r[1]} for r in lists],
                          'memberships':[dict(zip(['id','listId','wikiAuthority','apiTitle','lang','status','offline','mtime','atime'],r)) for r in rows]}
                    (out/(name+'-room.json')).write_text(json.dumps(data,indent=2),encoding='utf8')
                    return data
                except (sqlite3.DatabaseError,AssertionError):time.sleep(.3)
        raise AssertionError('Own Room snapshot failed consistency check')

    def memberships(name,count):
        deadline=time.monotonic()+45
        while True:
            data=database_snapshot(name)
            live=[r for r in data['memberships'] if r['status']!=2]
            if len(live)==count:return data,live
            assert time.monotonic()<deadline,'Expected live membership count '+str(count)
            time.sleep(.4)

    def long_press(value,name):
        deadline=time.monotonic()+90
        while True:
            tree=dump(name+'-before')
            nodes=[node for node in find(tree,value) if node.get('resource-id')==package+':id/page_list_item_title' or (node.get('class')=='android.widget.TextView' and node.get('resource-id')!=package+':id/search_src_text')]
            if nodes:break
            assert time.monotonic()<deadline,'Actual search-result title unavailable: '+value
            time.sleep(.4)
        assert len(nodes)==1,'Actual search-result title is ambiguous'
        bounds=list(map(int,re.findall(r'\d+',nodes[0].get('bounds',''))));x=(bounds[0]+bounds[2])//2;y=(bounds[1]+bounds[3])//2
        command('shell','input','swipe',str(x),str(y),str(x),str(y),'800')
        report['steps'].append({'name':name,'realUi':True,'longPress':True});time.sleep(.5)

    def return_main():
        for attempt in range(7):
            tree=dump('return-main-'+str(attempt))
            if find(tree,'Sync collections') and find(tree,'No thanks'):
                tap_node(find(tree,'No thanks')[0],'decline-collections-sync-onboarding')
                continue
            if find(tree,package+':id/nav_tab_reading_lists'):return
            command('shell','input','keyevent','KEYCODE_BACK');time.sleep(.5)
        raise AssertionError('Main navigation unavailable')

    with lock_path('ltb-android-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease,LOCK_EX)
        try:
            inventory=command('shell','pm','list','packages')
            (out/'pre-install-packages.txt').write_text(inventory,encoding='utf8')
            preexisting=present();report['preInstallPresent']=preexisting
            assert not preexisting,'Preserving existing package and data'
            if probe:
                probe_preexisting='package:'+probe_package in command('shell','pm','list','packages',probe_package).splitlines()
                report['probePreInstallPresent']=probe_preexisting
                assert not probe_preexisting,'Preserving an existing instrumentation package'
            report['requiredAvailableMiB']=2048
            report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576
            report['resourceDeferred']=report['availableMiBBeforeInstall']<2048
            assert not report['resourceDeferred'],'Insufficient host memory; deferred before installing'
            before_anr=out/'preflight-owned-anr';before_anr.mkdir()
            report['preflightAnrCleanup']=close_owned_anr(command,before_anr,package)
            assert report['preflightAnrCleanup']['dialogAbsenceVerified']
            mappings=command('reverse','--list').splitlines()
            relevant=[line for line in mappings if len(line.split())>=3 and line.split()[-2]=='tcp:80']
            assert not relevant or all(line.split()[-1]=='tcp:18765' for line in relevant),'Preserving an unrelated reverse mapping'
            if not relevant:
                # Track a possibly-created mapping even if adb loses its acknowledgement.
                reverse_added=True
                command('reverse','tcp:80','tcp:18765')
            report['wikiReverseVerified']=any(line.split()[-2:]==['tcp:80','tcp:18765'] for line in command('reverse','--list').splitlines())
            assert report['wikiReverseVerified']
            attempted=True
            report['installOutput']=command('install',str(apk),timeout=180)
            assert 'Success' in report['installOutput']
            report['installed']=present();assert report['installed']
            launchers=command('shell','cmd','package','query-activities','--brief','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-p',package)
            report['launcherQuery']=launchers
            candidates=[line.strip() for line in launchers.splitlines() if line.strip().startswith(package+'/') and line.strip().endswith('.DefaultIcon')]
            assert len(candidates)==1,'Frozen product DefaultIcon launcher alias is unavailable or ambiguous'
            component=candidates[0]
            report['launcherComponent']=component
            report['launchOutput']=command('shell','am','start','-W','-n',component,'-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER',timeout=90)
            assert 'Status: ok' in report['launchOutput'] or ('Status: timeout' in report['launchOutput'] and 'Activity: '+package+'/' in report['launchOutput']),'Pinned product launcher did not start'
            report['initialLaunchWaitTimedOut']='Status: timeout' in report['launchOutput']
            tap(package+':id/nav_tab_reading_lists','open-saved',timeout=180)
            tree=dump('saved-initial')
            if args.role=='final':
                assert find(tree,'All articles') and find(tree,'Collections')
                report['behaviors']['finalSavedTabs']=True
                tap('Collections','collections')
                tap('Create a new collection','create-collection')
            else:
                assert not find(tree,'All articles') and not find(tree,'Collections')
                report['behaviors']['basePreservesLegacySaved']=True
                tree=dump('base-menu')
                menu=package+':id/menu_overflow_button' if find(tree,package+':id/menu_overflow_button') else 'More options'
                tap(menu,'base-overflow')
                tap(package+':id/reading_lists_overflow_create_new_list','base-create-list')
            tree=dump('collection-form')
            fields=[n for n in tree.iter('node') if n.get('class')=='android.widget.EditText' and n.get('enabled')=='true']
            assert fields,'No collection name field'
            tap_node(fields[0],'collection-name','SavedSmoke')
            tree=dump('collection-save')
            label=next(value for value in ['OK','Create','Save'] if find(tree,value))
            tap(label,'save-collection')
            assert find(dump('collection-created'),'SavedSmoke')
            report['behaviors']['createCollectionThroughUi']=True
            command('shell','am','force-stop',package)
            report['coldLaunchOutput']=command('shell','am','start','-W','-n',component,'-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER',timeout=90)
            assert 'Status: ok' in report['coldLaunchOutput'] or ('Status: timeout' in report['coldLaunchOutput'] and 'Activity: '+package+'/' in report['coldLaunchOutput'])
            report['coldLaunchWaitTimedOut']='Status: timeout' in report['coldLaunchOutput']
            tap(package+':id/nav_tab_reading_lists','cold-saved')
            if args.role=='final':tap('Collections','cold-collections')
            tap('SavedSmoke','cold-collection-row',timeout=90,click=False)
            assert find(dump('cold-collection'),'SavedSmoke')
            report['behaviors']['collectionSurvivesColdStart']=True
            initial=database_snapshot('before-article')
            assert not initial['memberships']
            custom=next(r['id'] for r in initial['collections'] if r['title']=='SavedSmoke')
            return_main()
            tap(package+':id/nav_tab_search','article-open-search')
            tree=dump('search-input')
            fields=find(tree,package+':id/search_src_text')
            if not fields:
                # This exact final tab is HistoryFragment; its real search card
                # opens SearchActivity (a second selected Search-tab tap does too).
                tap(package+':id/nav_tab_search','history-open-search')
                tree=dump('search-activity-input')
                fields=find(tree,package+':id/search_src_text')
            assert fields,'Search EditText unavailable'
            tap_node(fields[0],'article-query',title)
            ime=command('shell','dumpsys','input_method')
            report['searchKeyboardDismissed']='mInputShown=true' in ime or 'mIsInputViewShown=true' in ime
            if report['searchKeyboardDismissed']:command('shell','input','keyevent','KEYCODE_BACK')
            long_press(title,'search-result-save-menu')
            tap('Save','search-result-save')
            memberships('default-only-initial-save',1)
            tap('Saved','default-only-unsave')
            report['loopbackRoomWikiIdentityConfirmedBySavedHeader']=True
            memberships('default-only-removed',0)
            after_default_remove=dump('default-only-sheet-dismissed')
            assert find(after_default_remove,package+':id/search_src_text') and not find(after_default_remove,'SavedSmoke')
            report['behaviors']['defaultOnlyUnsaveDismissesSheet']=True
            long_press(title,'default-empty-result-menu');tap('Save','default-empty-save-sheet')
            memberships('default-only-restored',1)
            report['behaviors']['reopeningSaveSheetRestoresDefaultMembership']=True
            tap('SavedSmoke','sheet-custom-membership')
            data,live=memberships('search-saved-two-memberships',2)
            assert custom in {row['listId'] for row in live}
            report['behaviors']['searchDirectSaveDefaultAndNamedCollection']=True
            # Frozen dialog dismisses after adding/removing a named membership.
            long_press(title,'reopen-saved-result-menu')
            tap('Saved','reopen-saved-sheet')
            tap('SavedSmoke','reopened-sheet-custom-row',click=False)
            tap('Saved','sheet-unsave-request')
            confirmation=dump('named-unsave-confirmation')
            assert find(confirmation,'Unsave') and find(confirmation,'Cancel')
            tap('Cancel','cancel-named-unsave')
            _,still_live=memberships('cancel-preserves-memberships',2)
            assert {r['id'] for r in still_live}=={r['id'] for r in live}
            report['behaviors']['namedUnsaveCancelPreservesMemberships']=True
            command('shell','input','keyevent','KEYCODE_BACK')
            return_main();tap(package+':id/nav_tab_reading_lists','saved-articles')
            tap('All articles','all-articles-tab')
            tree=dump('all-articles-deduplicated')
            assert len(find(tree,title))==1
            report['behaviors']['allMembershipsDeduplicateArticle']=True
            tap('Filter saved articles','filter-articles')
            tap('Not in a collection','default-only-filter')
            tree=dump('default-only-excludes-named')
            assert not find(tree,title) and find(tree,'All saved articles are in collections.')
            report['behaviors']['defaultOnlyFilterExcludesNamedMembership']=True
            tap('Filter saved articles','filter-reset');tap('All articles','filter-all')
            tap(title,'restored-all-article',click=False)
            command('shell','am','force-stop',package)
            command('shell','am','start','-W','-n',component,'-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER',timeout=90)
            tap(package+':id/nav_tab_reading_lists','article-cold-saved');tap('All articles','article-cold-tab')
            tap(title,'article-cold-row',click=False)
            _,cold_live=memberships('cold-memberships',2)
            assert {r['id'] for r in cold_live}=={r['id'] for r in live}
            report['behaviors']['savedMembershipsSurviveColdStart']=True
            if args.verify_delete_undo:
                long_press(title,'select-deduplicated-article')
                # Frozen row long-press opens ReadingListItemActionsDialog;
                # its real Select action enters multi-select mode.
                tap('Select','select-visible-article-action')
                selected=dump('deduplicated-article-selected')
                assert find(selected,'1 selected'),'Deduplicated selection must contain one visible article'
                report['behaviors']['deduplicatedArticleSelection']=True
                tap(package+':id/menu_delete_selected','delete-selected-article')
                confirmation=dump('delete-memberships-confirmation')
                assert find(confirmation,'Unsave article?') and find(confirmation,'Unsave')
                undo_started=time.monotonic()
                confirm_buttons=find(confirmation,'Unsave')
                assert len(confirm_buttons)==1
                tap_node(confirm_buttons[0],'confirm-delete-memberships')
                memberships('all-memberships-deleted',0)
                undo_tree=dump('delete-undo-snackbar')
                undo_nodes=find(undo_tree,'Undo') or find(undo_tree,'UNDO')
                assert len(undo_nodes)==1,'Real source snackbar Undo is unavailable'
                report['undoTapAfterConfirmationDispatchSeconds']=round(time.monotonic()-undo_started,3)
                tap_node(undo_nodes[0],'undo-article-deletion')
                _,restored=memberships('all-memberships-restored',2)
                assert {row['listId'] for row in restored}=={row['listId'] for row in cold_live}
                report['deleteUndoFlowRealElapsedSeconds']=round(time.monotonic()-undo_started,3)
                report['behaviors']['deleteDeduplicatedArticleUndoRestoresAllMemberships']=True
                command('shell','am','force-stop',package)
                command('shell','am','start','-W','-n',component,'-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER',timeout=90)
                tap(package+':id/nav_tab_reading_lists','undo-cold-saved');tap('All articles','undo-cold-tab')
                tap(title,'undo-cold-article-row',click=False)
                _,undo_cold=memberships('undo-cold-memberships',2)
                assert {row['listId'] for row in undo_cold}=={row['listId'] for row in restored}
                report['behaviors']['deleteUndoMembershipsSurviveColdStart']=True
            if probe:
                probe_attempted=True
                report['probeInstallOutput']=command('install',probe['artifact']['path'],timeout=180)
                inventory=command('shell','pm','list','instrumentation')
                (out/'installed-instrumentation.txt').write_text(inventory,encoding='utf8')
                assert 'instrumentation:'+probe_package+'/androidx.test.runner.AndroidJUnitRunner (target='+package+')' in inventory
                command('shell','run-as',package,'rm','-f','files/task04-subscription-observation.json')
                result=subprocess.run([adb,'-s',args.serial,'shell','am','instrument','-w','-e','class',
                                       'org.wikipedia.readinglist.Task04SubscriptionProbe',probe_package+'/androidx.test.runner.AndroidJUnitRunner'],
                                      capture_output=True,text=True,encoding='utf8',errors='replace',timeout=240)
                output=result.stdout+result.stderr
                safe=re.sub(r'(?im)^.*(?:token|password|cookie|authorization|session).*$','[REDACTED]',output)
                (out/'subscription-instrumentation-redacted.log').write_text(safe,encoding='utf8')
                measurement=None
                try:
                    raw=command('exec-out','run-as',package,'cat','files/task04-subscription-observation.json')
                    measurement=json.loads(raw)
                    (out/'actual-subscription-observation.json').write_text(json.dumps(measurement,indent=2),encoding='utf8')
                except Exception as warning:report['probeMeasurementReadErrorType']=type(warning).__name__
                assert result.returncode==0 and re.search(r'OK\s*\(\s*1\s+tests?\s*\)',output) and 'FAILURES' not in output,'Actual subscription instrumentation did not pass'
                assert measurement is not None,'Actual subscription measurement was unavailable'
                assert measurement['passed'] and measurement['canonicalCaseVerdict'] is False
                assert measurement['clockOrDispatcherSubstituted'] is False and measurement['databaseSeededByThisProbe'] is False
                report['subscriptionProbe']={'passed':True,'canonicalCaseVerdict':False,'productionApkSha256':receipt['artifact']['sha256'],
                                             'warmUi':measurement['warmSample'],'coldFirstSubscription':measurement['coldSample']}
            report['passed']=all(report['behaviors'].values())
        except Exception as error:
            report['error']=str(error)
            try:
                exit_info=command('shell','dumpsys','activity','exit-info',package)
                safe=re.sub(r'(?im)^.*(?:token|password|cookie|authorization|session).*$','[REDACTED]',exit_info)
                (out/'owned-exit-info-redacted.txt').write_text(safe,encoding='utf8')
            except Exception as warning:report['exitInfoCaptureWarning']=type(warning).__name__
            try:capture_owned_anr()
            except Exception as warning:report['anrCaptureWarning']=str(warning)
            if attempted and not preexisting:
                try:dump('failure')
                except Exception:pass
            try:
                lines=command('logcat','-d','-b','crash','-v','threadtime').splitlines();chunks=[]
                for index,line in enumerate(lines):
                    if 'Process: '+package+',' in line:
                        end=next((n for n in range(index+1,len(lines)) if 'FATAL EXCEPTION:' in lines[n]),min(len(lines),index+70))
                        chunks.append('\n'.join(lines[max(0,index-1):end]))
                safe=re.sub(r'(?i)(token|password|cookie|authorization)[^\r\n]*','[REDACTED]','\n'.join(chunks))
                (out/'crash-redacted.log').write_text(safe,encoding='utf8')
            except Exception as warning:report['crashCaptureWarning']=str(warning)
            raise
        finally:
            if reverse_added:
                try:
                    lines=command('reverse','--list').splitlines()
                    assert all(line.split()[-1]=='tcp:18765' for line in lines if len(line.split())>=3 and line.split()[-2]=='tcp:80')
                    if any(line.split()[-2:-1]==['tcp:80'] for line in lines):
                        command('reverse','--remove','tcp:80')
                except Exception as error:report['reverseCleanupWarning']=str(error)
                try:
                    report['createdReverseAbsenceVerified']=not any(line.split()[-2:-1]==['tcp:80'] for line in command('reverse','--list').splitlines())
                except Exception as error:
                    report['createdReverseAbsenceVerified']=False
                    report['reverseCleanupVerificationError']=str(error)
                report['passed']=report['passed'] and report['createdReverseAbsenceVerified']
            try:command('shell','rm','-f',remote_xml)
            except Exception as error:report['uiXmlCleanupWarning']=str(error)
            if attempted and not preexisting:
                try:
                    if present():
                        try:command('shell','am','force-stop',package)
                        except Exception as error:report['forceStopWarning']=str(error)
                        report['uninstallOutput']=command('uninstall',package)
                except Exception as error:report['cleanupWarning']=str(error)
                try:
                    report['absenceVerified']=not present();report['uninstalled']=report['absenceVerified']
                except Exception as error:
                    report['absenceVerified']=False;report['cleanupVerificationError']=str(error)
                report['passed']=report['passed'] and report['absenceVerified']
                try:
                    anr_out=out/'owned-anr';anr_out.mkdir(exist_ok=True)
                    report['anrCleanup']=close_owned_anr(command,anr_out,package)
                    report['passed']=report['passed'] and report['anrCleanup']['dialogAbsenceVerified']
                except Exception as error:
                    report['anrCleanupError']=str(error);report['passed']=False
            if probe_attempted and not probe_preexisting:
                try:report['probeUninstallOutput']=command('uninstall',probe_package)
                except Exception as error:report['probeCleanupWarning']=str(error)
                try:
                    report['probeAbsenceVerified']='package:'+probe_package not in command('shell','pm','list','packages',probe_package).splitlines()
                    report['probeUninstalled']=report['probeAbsenceVerified']
                except Exception as error:
                    report['probeAbsenceVerified']=False;report['probeCleanupVerificationError']=str(error)
                report['passed']=report['passed'] and report['probeAbsenceVerified']
            (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({'passed':report['passed'],'behaviors':report['behaviors']}))
    if not report['passed']:raise SystemExit(1)


if __name__=='__main__':main()
