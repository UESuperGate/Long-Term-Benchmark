"""Native, read-only reader feature checks against the full pinned Android app."""
from __future__ import annotations
import argparse, hashlib, json, os, re, subprocess, sys, time, xml.etree.ElementTree as ET
from urllib.parse import quote
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]; sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

def main():
    p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='emulator-5554');p.add_argument('--probe',action='store_true');args=p.parse_args()
    out=args.evidence.resolve(); out.mkdir(parents=True,exist_ok=True)
    adb=str(android_sdk()/'platform-tools/adb.exe'); package='org.wikipedia'; report={'passed':False,'agentResult':False,'platform':'android','steps':[]}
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
            report['artifact']={'sha256':hashlib.sha256(apk.read_bytes()).hexdigest(),'bytes':apk.stat().st_size};(out/'test-source.py').write_bytes(Path(__file__).read_bytes())
            command('shell','am','force-stop',package)
            url='https://en.wikipedia.org/wiki/Ada_Lovelace'
            result=command('shell','am','start','-W','-a','android.intent.action.VIEW','-d',url,'-p',package);assert 'Error:' not in result
            wait(package+':id/page_save','reader')
            for attempt in range(12):
                tree=dump('reader-toolbar-'+str(attempt))
                if matches(tree,package+':id/page_toolbar_button_show_overflow_menu'):break
                web=next(n for n in tree.iter('node') if n.get('class')=='android.webkit.WebView');x1,y1,x2,y2=map(int,re.findall(r'\d+',web.get('bounds')));command('shell','input','swipe',str((x1+x2)//2),str(y1+120),str((x1+x2)//2),str(y2-120),'500');time.sleep(.5)
            tap(package+':id/page_toolbar_button_show_overflow_menu','reader-menu');tap('Categories','reader-categories','text');wait('British computer scientists','categories','text');capture('parents');tap('British computer scientists','category-open','text');wait(package+':id/category_tab_layout','category');time.sleep(2);capture('category');tree=dump('category-loaded')
            if args.probe:report['probeOnly']=True;return
            tap('Subcategories','subcategories','text');wait(package+':id/page_list_item_title','subcategories-loaded');capture('subcategories')
            items=matches(dump('subcategories-members'),package+':id/page_list_item_title');assert items;chosen=items[0].get('text');tap_node(items[0],'child-open');wait(chosen if chosen.startswith('Category:') else 'Category:'+chosen,'child-title','text');capture('child')
            command('shell','input','keyevent','4');wait('Category:British computer scientists','parent-return','text')
            tap('Articles','articles','text');items=wait(package+':id/page_list_item_title','members');tap_node(items[0],'preview-open');wait(package+':id/link_preview_title','preview-loaded');capture('preview');command('shell','input','keyevent','4');wait(package+':id/category_tab_layout','preview-return')
            report['passed']=True;report['subcategory']=chosen;report['articlePreview']=True
        except Exception as error:
            report['error']=str(error)
            try:dump('failure');capture('failure')
            except Exception:pass
            raise
        finally:
            command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
if __name__=='__main__':main()
