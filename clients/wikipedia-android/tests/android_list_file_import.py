"""Import an actual Harmony export through Android DocumentsUI and verify its visible article."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import sqlite3
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts'))
from ltb_paths import android_sdk
from ltb_filelock import LOCK_EX, flock, lock_path


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--evidence', type=Path, required=True)
    p.add_argument('--file', type=Path, required=True)
    p.add_argument('--serial', default='emulator-5554')
    p.add_argument('--expect-invalid', action='store_true')
    p.add_argument('--isolated-user', action='store_true', help='Use a disposable Android user with the same installed APK')
    args = p.parse_args()
    out = args.evidence.resolve(); out.mkdir(parents=True, exist_ok=True)
    (out / 'test-source.py').write_bytes(Path(__file__).read_bytes())
    package = 'org.wikipedia'
    report = dict(passed=False, agentResult=False, platform='android', steps=[])
    adb = str(android_sdk() / 'platform-tools/adb.exe')
    def cmd(*items, binary=False, data=None):
        provider_call = items[0] in ('shell','exec-out') and items[1] == 'content'
        if items[0] == 'shell':
            items = ('shell', shlex.join(items[1:]))
        result = subprocess.run([adb, '-s', args.serial, *items], input=data, capture_output=True, timeout=180)
        if result.returncode or (provider_call and result.stderr):
            message = (result.stdout + result.stderr).decode(errors='replace').strip()
            raise RuntimeError(message or f'Android command {items[0]} exited with status {result.returncode}')
        return result.stdout if binary else result.stdout.decode('utf8', errors='replace')
    def dump(name):
        remote = '/data/local/tmp/list-import-' + str(os.getpid()) + '.xml'
        for attempt in range(5):
            try:
                cmd('shell', 'rm', '-f', remote)
                cmd('shell', 'uiautomator', 'dump', remote)
                content = cmd('shell', 'cat', remote)
                tree = ET.fromstring(content)
                (out / (name + '.xml')).write_text(content, encoding='utf8')
                return tree
            except Exception:
                if attempt == 4: raise
                time.sleep(2)
    def database_snapshot(label):
        cmd('shell','am','force-stop',*user_args,package)
        base=out/(label+'.db')
        for suffix in ['', '-wal']:
            try:
                data=cmd('exec-out','run-as',package,*user_args,'cat','databases/wikipedia.db'+suffix,binary=True)
                Path(str(base)+suffix).write_bytes(data)
            except RuntimeError:
                if not suffix: raise
        with sqlite3.connect(str(base)) as db:
            db.row_factory=sqlite3.Row
            values={table:[dict(row) for row in db.execute('SELECT * FROM '+table+' ORDER BY id')] for table in ['ReadingList','ReadingListPage']}
        (out/(label+'-lists.json')).write_text(json.dumps(values,indent=2),encoding='utf8')
        return values
    def tap(value, field='resource-id'):
        deadline = time.monotonic() + 45
        while time.monotonic() < deadline:
            tree = dump('ui-' + str(len(report['steps'])))
            dismiss = next((n for n in tree.iter('node') if (n.get('text') in ('No thanks', 'Got it') or n.get('resource-id')==package+':id/closeButton') and n.get('enabled') == 'true'), None)
            if dismiss is not None:
                x1,y1,x2,y2 = map(int,re.findall(r'\d+',dismiss.get('bounds')))
                cmd('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2))
                report['steps'].append({'value':dismiss.get('text'),'realUi':True}); time.sleep(1); continue
            found = [n for n in tree.iter('node') if n.get(field) == value and n.get('enabled') == 'true']
            if value == 'Saved' and field == 'text':
                found = [n for n in found if n.get('resource-id') == package+':id/item_title']
            if found:
                node = found[0]; x1,y1,x2,y2 = map(int,re.findall(r'\d+',node.get('bounds')))
                cmd('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2))
                report['steps'].append({'value':value,'field':field,'realUi':True}); time.sleep(1); return
            time.sleep(1)
        raise AssertionError('Missing native control: ' + value)
    with lock_path('ltb-android-device-' + hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock, LOCK_EX)
        installed = False
        staged = ''
        staged_input = ''
        test_user = None
        user_args = []
        original_user = None
        try:
            apk = ROOT / '_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
            report['apkSha256'] = hashlib.sha256(apk.read_bytes()).hexdigest()
            report['inputSha256'] = hashlib.sha256(args.file.read_bytes()).hexdigest()
            name = 'ltb-reading-lists-' + str(os.getpid()) + '-' + str(time.time_ns()) + '.json'
            if args.isolated_user:
                installed_path = cmd('shell','pm','path',package).strip().splitlines()
                assert len(installed_path)==1 and installed_path[0].startswith('package:')
                installed_hash = cmd('shell','sha256sum',installed_path[0][len('package:'):]).split()[0]
                assert installed_hash==report['apkSha256'], 'The installed APK differs from the pinned reference'
                original_user = cmd('shell','am','get-current-user').strip()
                create = cmd('shell','pm','create-user','LTB-Wikipedia-'+str(os.getpid()))
                test_user = re.search(r'created user id (\d+)',create)[1]
                user_args = ['--user',test_user]
                cmd('shell','am','start-user','-w',test_user)
                cmd('shell','settings',*user_args,'put','secure','user_setup_complete','1')
                assert 'installed' in cmd('shell','cmd','package','install-existing',*user_args,package)
                cmd('shell','am','switch-user',test_user)
                deadline=time.monotonic()+45
                while cmd('shell','am','get-current-user').strip()!=test_user:
                    assert time.monotonic()<deadline, 'The isolated Android user did not become active'
                    time.sleep(.8)
                collection = 'content://media/external/downloads'
                cmd('shell','content','insert','--uri',collection,*user_args,
                    '--bind','_display_name:s:'+name,'--bind','mime_type:s:application/json',
                    '--bind','relative_path:s:Download/')
                listing = cmd('shell','content','query','--uri',collection,*user_args,'--projection','_id',
                              '--where',f"_display_name='{name}'")
                ids = re.findall(r'_id=(\d+)',listing)
                assert len(ids)==1, 'Could not independently find the isolated Downloads fixture: ' + listing.strip()
                content_uri = collection + '/' + ids[0]
                staged_input = '/data/local/tmp/' + name
                cmd('push',str(args.file.resolve()),staged_input)
                writer = shlex.join(['content','write','--uri',content_uri,*user_args])
                cmd('shell','sh','-c',writer+' < '+shlex.quote(staged_input))
                reader=shlex.join(['content','read','--uri',content_uri,*user_args])
                readback=cmd('shell','sh','-c',reader+' | sha256sum').split()
                assert readback and readback[0]==report['inputSha256'], 'Isolated Download differed from the input'
                report['isolatedInputSha256']=readback[0]
                report['isolatedAndroidUser'] = True
            else:
                assert 'package:'+package not in cmd('shell','pm','list','packages',package).splitlines(), 'Choose a device without an existing Wikipedia installation'
                assert 'Success' in cmd('install',str(apk))
                installed = True
                staged = '/sdcard/Download/' + name
                cmd('push', str(args.file.resolve()), staged)
            cmd('shell','am','start','-W',*user_args,'-n',package+'/.main.MainActivity')
            if args.isolated_user:
                cmd('shell','input','keyevent','KEYCODE_WAKEUP')
                cmd('shell','wm','dismiss-keyguard')
                state=cmd('shell','dumpsys','activity','activities')
                resumed=[line.strip() for line in state.splitlines() if 'ResumedActivity' in line and package in line]
                report['isolatedResumedActivity']=bool(resumed)
            time.sleep(2)
            tree = dump('initial')
            if any(n.get('resource-id') == package+':id/fragment_onboarding_skip_button' for n in tree.iter('node')):
                tap(package+':id/fragment_onboarding_skip_button')
            tap(package+':id/nav_tab_reading_lists')
            if args.expect_invalid:
                before=database_snapshot('before-invalid')
                cmd('shell','am','start','-W',*user_args,'-n',package+'/.main.MainActivity')
                tap(package+':id/nav_tab_reading_lists')
            tap(package+':id/menu_overflow_button')
            tap(package+':id/reading_lists_overflow_import_list')
            tree = dump('picker')
            if not any(n.get('text') == name for n in tree.iter('node')):
                tap('Show roots', 'content-desc')
                tap('Downloads', 'text')
            tap(name, 'text')
            if args.expect_invalid:
                tree=dump('invalid-error')
                assert any(n.get('text')=='Reading lists import failed' for n in tree.iter('node')), 'Native import failure was not observed'
                after=database_snapshot('after-invalid')
                assert before==after, 'Invalid file changed reading-list tables'
                report['invalidFileRejected']=True;report['readingListTablesUnchanged']=True;report['passed']=True
                return
            time.sleep(3)
            dump('import-result')
            source=json.loads(args.file.read_text(encoding='utf8'))
            exported_list=next(row for row in source['readingListsV1'] if row.get('pages'))
            tap(exported_list['name'], 'text')
            # Android Namespace enum names may display in upper case after import.
            # Validate actual identities in Room as well as the native list row.
            title=exported_list['pages'][0]['title'].replace('_',' ')
            deadline=time.monotonic()+45
            while True:
                tree=dump('imported-list')
                if any(n.get('text','').casefold()==title.casefold() for n in tree.iter('node')): break
                if any(n.get('resource-id')==package+':id/item_title' and n.get('text')==exported_list['name'] for n in tree.iter('node')):
                    tap(exported_list['name'],'text')
                dismiss=next((n for n in tree.iter('node') if n.get('text') in ('Got it','No thanks')),None)
                if dismiss is not None:
                    x1,y1,x2,y2=map(int,re.findall(r'\d+',dismiss.get('bounds')))
                    cmd('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2))
                    report['steps'].append({'value':dismiss.get('text'),'realUi':True})
                if time.monotonic()>deadline: raise AssertionError('Imported article row missing: '+title)
                time.sleep(1)
            state=database_snapshot('imported')
            actual_list=next(row for row in state['ReadingList'] if (row['listTitle'] or 'Saved')==exported_list['name'])
            def identity(lang,ns,title):
                value=title.replace('_',' ')
                return (lang,ns,value.split(':',1)[-1] if ns else value)
            actual=[identity(row['lang'],row['namespace'],row['apiTitle']) for row in state['ReadingListPage'] if row['listId']==actual_list['id']]
            expected={identity(row['lang'],row.get('ns',0),row['title']) for row in exported_list['pages']}
            assert set(actual)==expected and len(actual)==len(expected), 'Imported language/namespace/title identities differ'
            report['databaseIdentitiesVerified']=True
            report['verifiedPageCount']=len(actual)
            report['importedArticleVisible'] = True
            report['passed'] = True
        except Exception as error:
            report['error'] = str(error)
            try: dump('failure')
            except Exception: pass
            raise
        finally:
            try:
                if staged:
                    cmd('shell','rm','-f',staged)
                    report['removedTestFile'] = True
                if staged_input:
                    cmd('shell','rm','-f',staged_input)
                if installed:
                    cmd('shell','am','force-stop',package)
                    report['uninstalled'] = 'Success' in cmd('uninstall',package)
                if test_user is not None:
                    cmd('shell','am','switch-user',original_user)
                    deadline=time.monotonic()+45
                    while cmd('shell','am','get-current-user').strip()!=original_user:
                        assert time.monotonic()<deadline, 'The original Android user was not restored'
                        time.sleep(.8)
                    report['restoredOriginalUser'] = True
                    removing=f'UserInfo{{{test_user}:'
                    if removing in cmd('shell','pm','list','users'):
                        cmd('shell','am','stop-user','-f',test_user)
                        cmd('shell','pm','remove-user','--set-ephemeral-if-in-use',test_user)
                    deadline=time.monotonic()+45
                    while removing in cmd('shell','pm','list','users'):
                        assert time.monotonic()<deadline, 'The isolated test user was not removed'
                        time.sleep(.8)
                    report['removedIsolatedUser'] = True
            except Exception:
                report['passed'] = False
                raise
            finally:
                (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report))


if __name__ == '__main__': main()
