"""Native, read-only reader feature checks against the full pinned Android app."""
from __future__ import annotations
import argparse, hashlib, json, os, re, subprocess, sys, time, xml.etree.ElementTree as ET
from urllib.parse import quote
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]; sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

def main():
    p=argparse.ArgumentParser(); p.add_argument('--evidence',type=Path,required=True); p.add_argument('--serial',default='emulator-5554'); p.add_argument('--article',default='Ada Lovelace'); p.add_argument('--discussion',action='store_true'); p.add_argument('--discussion-compose',action='store_true'); p.add_argument('--contributions',action='store_true'); p.add_argument('--open-list',action='store_true'); p.add_argument('--export',action='store_true'); p.add_argument('--search-sort',action='store_true'); args=p.parse_args()
    if args.discussion_compose and not args.discussion: p.error('--discussion-compose requires --discussion')
    if args.contributions and not args.discussion: p.error('--contributions requires --discussion')
    out=args.evidence.resolve(); out.mkdir(parents=True,exist_ok=True); (out/'test-source.py').write_bytes(Path(__file__).read_bytes())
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
        return [n for n in tree.iter('node') if (n.get(field,'').strip() if field=='text' else n.get(field))==value and n.get('enabled')=='true']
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
            report['coldStart']=command('shell','am','start','-W','-n','org.wikipedia/.page.PageActivity','-a','android.intent.action.VIEW','-d','https://en.m.wikipedia.org/wiki/Ada_Lovelace#Early_life')
            wait('Ada Lovelace','cold-title','text',timeout=100);tree=dump('cold-reader');capture('cold-reader');pid=command('shell','pidof',package).strip()
            report['coldTabs']=[n.get('text') for n in tree.iter('node') if n.get('resource-id')==package+':id/tabsCountText']
            report['hotStart']=command('shell','am','start','-W','-n','org.wikipedia/.page.PageActivity','-a','android.intent.action.VIEW','-d','https://en.wikipedia.org/wiki/Grace_Hopper')
            wait('Grace Hopper','hot-title','text',timeout=100);tree=dump('hot-reader');capture('hot-reader');assert command('shell','pidof',package).strip()==pid
            report['hotTabs']=[n.get('text') for n in tree.iter('node') if n.get('resource-id')==package+':id/tabsCountText']
            report.update(coldArticle=True,hotArticle=True,sameProcess=True,passed=True)
        except Exception as error:
            report['error']=str(error)
            try:dump('failure');capture('failure')
            except Exception:pass
            raise
        finally:
            command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__':main()
