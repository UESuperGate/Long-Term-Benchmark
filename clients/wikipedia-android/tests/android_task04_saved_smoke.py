"""Full pinned Android role UI smoke; no legacy action-prefix adapter or state injection."""
import argparse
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


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--build-report',type=Path,required=True)
    parser.add_argument('--role',choices=['base','final'],required=True)
    parser.add_argument('--evidence',type=Path,required=True)
    parser.add_argument('--serial',default='emulator-5554')
    args=parser.parse_args()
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
    assert any(row.get('file')=='app/build.gradle' and row.get('new')=="applicationId '"+package+"'" for row in receipt['integrationBindings']), 'Unexpected package binding'
    adb=str(android_sdk()/'platform-tools/adb.exe')
    report={'kind':'complete-pinned-product-native-ui-smoke','passed':False,'role':args.role,
            'androidCommit':expected,'artifact':receipt['artifact'],'behaviors':{},'steps':[],
            'fullClientParity':False,'taskBindingsChanged':False,'agentResultStarted':False,
            'testSourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
    preexisting=True;attempted=False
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
        return [n for n in tree.iter('node') if value in (n.get('resource-id'),n.get('text'),n.get('content-desc')) and n.get('enabled')=='true']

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

    with lock_path('ltb-android-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lease:
        flock(lease,LOCK_EX)
        try:
            preexisting=present();report['preInstallPresent']=preexisting
            assert not preexisting,'Preserving existing package and data'
            report['requiredAvailableMiB']=2048
            report['availableMiBBeforeInstall']=psutil.virtual_memory().available//1048576
            report['resourceDeferred']=report['availableMiBBeforeInstall']<2048
            assert not report['resourceDeferred'],'Insufficient host memory; deferred before installing'
            before_anr=out/'preflight-owned-anr';before_anr.mkdir()
            report['preflightAnrCleanup']=close_owned_anr(command,before_anr,package)
            assert report['preflightAnrCleanup']['dialogAbsenceVerified']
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
            assert 'Status: ok' in report['launchOutput'],'Pinned product launcher did not start'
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
            assert 'Status: ok' in report['coldLaunchOutput']
            tap(package+':id/nav_tab_reading_lists','cold-saved')
            if args.role=='final':tap('Collections','cold-collections')
            tap('SavedSmoke','cold-collection-row',timeout=90,click=False)
            assert find(dump('cold-collection'),'SavedSmoke')
            report['behaviors']['collectionSurvivesColdStart']=True
            report['passed']=all(report['behaviors'].values())
        except Exception as error:
            report['error']=str(error)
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
            (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps({'passed':report['passed'],'behaviors':report['behaviors']}))
    if not report['passed']:raise SystemExit(1)


if __name__=='__main__':main()
