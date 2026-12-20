"""Native, read-only reader feature checks against the full pinned Android app."""
from __future__ import annotations
import argparse, hashlib, json, os, re, subprocess, sys, time, xml.etree.ElementTree as ET
from urllib.parse import quote
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]; sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

def main():
    p=argparse.ArgumentParser(); p.add_argument('--evidence',type=Path,required=True); p.add_argument('--serial',default='emulator-5554'); p.add_argument('--article',default='Ada Lovelace'); p.add_argument('--discussion',action='store_true'); p.add_argument('--discussion-compose',action='store_true'); p.add_argument('--contributions',action='store_true'); args=p.parse_args()
    if args.discussion_compose and not args.discussion: p.error('--discussion-compose requires --discussion')
    if args.contributions and not args.discussion: p.error('--contributions requires --discussion')
    out=args.evidence.resolve(); out.mkdir(parents=True,exist_ok=True)
    adb=str(android_sdk()/'platform-tools/adb.exe'); package='org.wikipedia'; report={'passed':False,'agentResult':False,'platform':'android','steps':[]};(out/'test-source.py').write_bytes(Path(__file__).read_bytes());report['testSourceSha256']=hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    def command(*values):
        r=subprocess.run([adb,'-s',args.serial,*values],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
        if r.returncode: raise RuntimeError(r.stdout+r.stderr)
        return r.stdout
    def dump(name):
        remote='/data/local/tmp/wikipedia-features-'+str(os.getpid())+'.xml'
        for attempt in range(3):
            try:
                command('shell','rm','-f',remote)
                try:
                    command('shell','uiautomator','dump',remote)
                except RuntimeError as warning:
                    (out/(name+'-dump-warning.txt')).write_text(str(warning),encoding='utf8')
                # Accept only the fresh file, including when the tool reports a nonzero exit.
                text=command('shell','cat',remote); tree=ET.fromstring(text)
                (out/(name+'.xml')).write_text(text,encoding='utf8'); return tree
            except Exception:
                if attempt == 2: raise
                time.sleep(2)
    def matches(tree,value,field='resource-id'):
        return [n for n in tree.iter('node') if n.get(field)==value and n.get('enabled')=='true']
    def wait(value,name,field='resource-id',timeout=60):
        deadline=time.monotonic()+timeout
        while time.monotonic()<deadline:
            tree=dump(name); found=matches(tree,value,field)
            if found: return found
            time.sleep(1)
        raise AssertionError('Timed out: '+value)
    def tap_node(node,name):
        x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds',''))); assert x2>x1 and y2>y1
        command('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2)); report['steps'].append({'name':name,'id':node.get('resource-id'),'text':node.get('text'),'bounds':node.get('bounds'),'realUi':True}); time.sleep(.7)
    def tap(value,name,field='resource-id'):
        found=wait(value,name+'-before',field); assert len(found)==1,(value,len(found)); tap_node(found[0],name)
    def capture(name):
        command('shell','screencap','-p','/sdcard/wikipedia-features.png'); command('pull','/sdcard/wikipedia-features.png',str(out/(name+'.png')))
    with lock_path('ltb-android-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock,LOCK_EX)
        try:
            apk=ROOT/'_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
            report['artifact']={'sha256':hashlib.sha256(apk.read_bytes()).hexdigest(),'bytes':apk.stat().st_size}
            command('shell','am','force-stop',package)
            launch=command('shell','am','start','-W','-f','0x10008000','-a','ACTION_APP_SHORTCUT','-n',package+'/org.wikipedia.main.MainActivity','--ez','appShortcutPlaces','true')
            (out/'launch.txt').write_text(launch,'utf8');time.sleep(2);tree=dump('places-permission');
            if matches(tree,'com.android.permissioncontroller:id/permission_deny_button'):tap('com.android.permissioncontroller:id/permission_deny_button','deny-location')
            elif matches(tree,'com.android.permissioncontroller:id/permission_deny_and_dont_ask_again_button'):tap('com.android.permissioncontroller:id/permission_deny_and_dont_ask_again_button','deny-location-again')
            time.sleep(4);dump('places-launched');capture('places-launched');tap(package+':id/searchTextView','places-search');tap(package+':id/search_src_text','query-field');command('shell','input','text','Big%sBen');time.sleep(4);tree=dump('search-results');capture('search-results');items=[n for n in tree.iter('node') if n.get('text')=='Big Ben' and n.get('resource-id')!=package+':id/search_src_text'];assert len(items)==1;tap_node(items[0],'select-Big-Ben');wait(package+':id/link_preview_title','place-preview');capture('place-preview');command('shell','input','keyevent','4');wait(package+':id/mapView','map-focused');capture('map-focused');tap(package+':id/listViewButton','nearby-list');time.sleep(2);items=wait(package+':id/listItemTitle','nearby-list-ready');report['nearbyVisibleTitles']=[n.get('text') for n in items];capture('nearby-list')
            def menu(name):
                node=wait(package+':id/listItemTitle',name+'-list')[0];x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds','')));x=str((x1+x2)//2);y=str((y1+y2)//2);command('shell','input','swipe',x,y,x,y,'1000');time.sleep(1);tree=dump(name);capture(name);return tree
            tree=menu('context-menu');texts=[n.get('text') for n in tree.iter('node') if n.get('text')];report['menuTexts']=texts
            for value in ['Share','Open in new tab','Copy link address','Get directions']:assert value in texts,value
            tap('Copy link address','copy-link','text');wait(package+':id/listViewButton','copy-return');report['copyMenuDismissed']=True
            menu('new-tab-menu');tap('Open in new tab','new-background-tab','text');tree=dump('background-tab-result');capture('background-tab-result');assert matches(tree,package+':id/listViewButton');report['backgroundTabKeepsPlaces']=True
            report['tabControls']=[{k:n.get(k) for k in ['resource-id','text','content-desc']} for n in tree.iter('node') if 'tab' in n.get('resource-id','').lower()];report['passed']=True

        except Exception as error:
            report['error']=str(error)
            try: dump('failure'); capture('failure')
            except Exception: pass
            raise
        finally:
            command('shell','am','force-stop',package); (out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__': main()
