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
            entry='https://en.wikipedia.org/wiki/'+quote(args.article.replace(' ','_'),safe='')
            launch=command('shell','am','start','-W','-a','android.intent.action.VIEW','-d',entry,'-p',package)
            (out/'launch.txt').write_text(launch,encoding='utf8')
            if 'Error:' in launch: raise RuntimeError(launch)
            report['entry']={'kind':'public-article-deep-link','url':entry}
            wait(package+':id/page_save','reader')
            header=[]
            for attempt in range(8):
                tree=dump('lead-search-'+str(attempt)); header=matches(tree,package+':id/view_page_header_image')
                if header: break
                web=next(n for n in tree.iter('node') if n.get('class')=='android.webkit.WebView')
                x1,y1,x2,y2=map(int,re.findall(r'\d+',web.get('bounds')))
                command('shell','input','swipe',str((x1+x2)//2),str(y1+120),str((x1+x2)//2),str(y2-80),'500')
            assert header,'Native lead image not visible'; tap_node(header[0],'gallery-open')
            wait(package+':id/imageView','gallery-image'); credit=wait(package+':id/credit_text','gallery-attribution')
            report['attribution']=credit[0].get('text'); capture('gallery')
            expected='Ada_Lovelace_daguerreotype_by_Antoine_Claudet_1843_-_cropped.png'
            saved_name=expected.replace('_',' ');remote='/sdcard/Pictures/Wikipedia/'+saved_name
            existing=command('shell','find','/sdcard','-path','*/Pictures/*','-name',saved_name)
            assert not existing.strip(),'Keep the previous saved media evidence; choose a fresh article for another run'
            tap('More options','gallery-menu','content-desc');tap('Download','save-media','text');deadline=time.monotonic()+120
            while time.monotonic()<deadline:
                paths=command('shell','find','/sdcard/Pictures','-name',saved_name).splitlines()
                if paths:
                    remote=paths[0];local=out/'saved-original.png';command('pull',remote,str(local))
                    if local.stat().st_size>0:break
                time.sleep(2)
            assert paths,'Downloaded original was not found'
            from PIL import Image
            with Image.open(local) as picture:assert picture.format=='PNG' and picture.size==(957,1239)
            import urllib.request,urllib.parse
            api='https://en.wikipedia.org/w/api.php?'+urllib.parse.urlencode({'action':'query','format':'json','formatversion':'2','prop':'imageinfo','iiprop':'sha1|url','titles':'File:'+expected})
            with urllib.request.urlopen(urllib.request.Request(api,headers={'User-Agent':'WikipediaHarmonyMigrationRegression/1.0'}),timeout=60) as response:info=json.load(response)['query']['pages'][0]['imageinfo'][0]
            assert int(hashlib.sha1(local.read_bytes()).hexdigest(),16)==int(info['sha1'],16)
            report['savedOriginal']={'sha256':hashlib.sha256(local.read_bytes()).hexdigest(),'bytes':local.stat().st_size,'serverSha1':info['sha1'],'remoteFile':remote,'format':'PNG','exactServerBytes':True};capture('saved');report['passed']=True
        except Exception as error:
            report['error']=str(error)
            try: dump('failure'); capture('failure')
            except Exception: pass
            raise
        finally:
            command('shell','am','force-stop',package); (out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__': main()
