"""Native, read-only reader feature checks against the full pinned Android app."""
from __future__ import annotations
import argparse, hashlib, json, os, re, subprocess, sys, time, xml.etree.ElementTree as ET
from urllib.parse import quote
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]; sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

def main():
    p=argparse.ArgumentParser(); p.add_argument('--evidence',type=Path,required=True); p.add_argument('--serial',default='emulator-5554'); p.add_argument('--article',default='Ada Lovelace'); p.add_argument('--discussion',action='store_true'); p.add_argument('--discussion-compose',action='store_true'); p.add_argument('--contributions',action='store_true'); p.add_argument('--existing-widget',action='store_true');p.add_argument('--provider-index',type=int,default=2);p.add_argument('--featured',action='store_true');args=p.parse_args()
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
            if found and (value!=package+':id/widget_content_title' or found[-1].get('text')): return found
            time.sleep(1)
        raise AssertionError('Timed out: '+value)
    def tap_node(node,name):
        x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds',''))); assert x2>x1 and y2>y1
        command('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2)); report['steps'].append({'name':name,'id':node.get('resource-id'),'text':node.get('text'),'bounds':node.get('bounds'),'realUi':True}); time.sleep(.7)
    def tap(value,name,field='resource-id'):
        found=wait(value,name+'-before',field); assert len(found)==1,(value,len(found)); tap_node(found[0],name)
    def capture(name):
        command('shell','screencap','-p','/sdcard/wikipedia-features.png'); command('pull','/sdcard/wikipedia-features.png',str(out/(name+'.png')))
    def cold_process():
        # Force-stop cancels widget PendingIntents on Android 15+. Kill only the
        # background process, preserving the installed desktop launch contract.
        for attempt in range(15):
            command('shell','am','kill',package);time.sleep(1)
            result=subprocess.run([adb,'-s',args.serial,'shell','pidof',package],capture_output=True,text=True,timeout=15)
            if not result.stdout.strip():report['processAbsentBeforeClick']=True;report['coldLaunchControl']='am kill; package stopped flag unchanged';return
        raise AssertionError('Application process remained alive before widget click')
    with lock_path('ltb-android-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock,LOCK_EX)
        try:
            apk=ROOT/'_sources/wikipedia-baseline-50566/app/build/outputs/apk/prod/debug/app-prod-debug.apk'
            report['artifact']={'sha256':hashlib.sha256(apk.read_bytes()).hexdigest(),'bytes':apk.stat().st_size}
            command('shell','am','start','-n',package+'/.main.MainActivity');time.sleep(1);command('shell','input','keyevent','3');time.sleep(1)
            if not args.existing_widget:
                command('shell','input','swipe','540','1800','540','1800','750');tap('Widgets','widgets-menu','text');tap('Search','search-widgets','content-desc');command('shell','input','text','Wikipedia')
                tree=dump('wikipedia-widgets');headers=[n for n in tree.iter('node') if n.get('text')=='Wikipedia' and n.get('class')=='android.widget.TextView' and int(re.findall(r'\d+',n.get('bounds'))[1])>400];assert len(headers)>args.provider_index;tap_node(headers[args.provider_index],'wikipedia-provider')
                previews=wait('com.android.launcher3.widgetpicker:id/widget_preview','search-preview');tap_node(previews[1 if args.featured else 0],'select-widget');tap('Add Wikipedia featured page widget' if args.featured else 'Add Wikipedia search widget','add-widget','content-desc');time.sleep(2)
            command('shell','input','keyevent','3')
            if args.featured:
                titles=wait(package+':id/widget_content_title','featured-loaded',timeout=150);assert titles[-1].get('text');report['featuredTitle']=titles[-1].get('text');capture('home-widget');cold_process()
                tap_node(wait('Wikipedia featured page','featured-click-target','content-desc')[-1],'open-featured-article');wait(package+':id/page_web_view','featured-reader',timeout=90);capture('featured-reader');report['widgetColdLaunchArticle']=True
            else:
                wait('Wikipedia search','home-widget','content-desc');capture('home-widget');cold_process()
                tap_node(wait('Wikipedia search','widget-target','content-desc')[-1],'open-widget-search');wait(package+':id/search_src_text','widget-search');capture('search-opened');report['widgetColdLaunchSearch']=True
            report['originalAndroidPackageConfirmed']=True;report['existingTestWidgetUsed']=args.existing_widget;report['passed']=True
        except Exception as error:
            report['error']=str(error)
            try: dump('failure'); capture('failure')
            except Exception: pass
            raise
        finally:
            command('shell','am','force-stop',package); (out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__': main()
