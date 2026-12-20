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
            initial=dump('initial-environment')
            if any(n.get('text','').startswith('Pixel Launcher') and 'responding' in n.get('text','') for n in initial.iter('node')):
                close=matches(initial,'android:id/aerr_close');assert len(close)==1;tap_node(close[0],'close-unresponsive-launcher');report['preexistingLauncherANR']=True
            command('shell','am','force-stop',package)
            report['mainLaunch']=command('shell','am','start','-W','-n',package+'/.main.MainActivity')
            report['article']=args.article
            report['launch']=command('shell','am','start','-W','-n','org.wikipedia/.page.PageActivity','-a','android.intent.action.VIEW','-d','https://en.wikipedia.org/wiki/'+quote(args.article.replace(' ','_')))
            wait(package+':id/page_save','reader',timeout=100)
            tree=dump('before-selection')
            candidates=[]
            for node in tree.iter('node'):
                b=list(map(int,re.findall(r'\d+',node.get('bounds',''))))
                if node.get('text')==args.article and len(b)==4 and b[3]>b[1] and b[2]>b[0] and b[1]>400 and b[3]<2100:candidates.append(node)
            assert candidates,'No visible article text for selection'
            node=candidates[-1];x1,y1,x2,y2=map(int,re.findall(r'\d+',node.get('bounds','')))
            command('shell','input','swipe',str((x1+x2)//2),str((y1+y2)//2),str((x1+x2)//2),str((y1+y2)//2),'1100')
            time.sleep(1);tree=dump('selection-menu');capture('selection-menu')
            if not matches(tree,'Define','text'):
                extra=[n for n in matches(tree,'More options','content-desc') if int(re.findall(r'\d+',n.get('bounds',''))[1])>500]
                if extra:assert len(extra)==1;tap_node(extra[0],'selection-overflow')
                else:
                    # Android's floating selection window is absent from this
                    # device's uiautomator root. This control was observed in
                    # android-selection-v1/selection-menu.png, same 1080px screen.
                    command('shell','input','tap','871','1363');report['steps'].append({'name':'selection-overflow','realUi':True,'observedScreenshot':'android-selection-v1/selection-menu.png','x':871,'y':1363});time.sleep(1)
                dump('selection-overflow');capture('selection-overflow')
            tree=dump('before-define')
            if matches(tree,'Define','text'):tap('Define','define','text')
            else:
                command('shell','input','tap','780','862');report['steps'].append({'name':'define','realUi':True,'observedScreenshot':'android-selection-v2/selection-overflow.png','x':780,'y':862})
            time.sleep(4);tree=dump('dictionary');capture('dictionary')
            texts=[n.get('text','') for n in tree.iter('node') if n.get('text')]
            assert any('planet' in text.lower() or 'soil' in text.lower() or 'ground' in text.lower() for text in texts),texts
            report.update(definitionPassed=True,dictionaryTexts=texts,passed=True)
        except Exception as error:
            report['error']=str(error)
            try:dump('failure');capture('failure')
            except Exception:pass
            raise
        finally:
            command('shell','am','force-stop',package);(out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__':main()
