"""Native, read-only reader feature checks against the full pinned Android app."""
from __future__ import annotations
import argparse, hashlib, json, os, re, subprocess, sys, time, xml.etree.ElementTree as ET
from urllib.parse import quote
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]; sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import android_sdk

def main():
    p=argparse.ArgumentParser(); p.add_argument('--evidence',type=Path,required=True); p.add_argument('--serial',default='emulator-5554'); p.add_argument('--article',default='Worcestershire'); p.add_argument('--probe',action='store_true'); p.add_argument('--discussion',action='store_true'); p.add_argument('--discussion-compose',action='store_true'); p.add_argument('--contributions',action='store_true'); args=p.parse_args()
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
            for attempt in range(3):
                tree=dump('speaker-search-'+str(attempt));speakers=[n for n in tree.iter('node') if n.get('resource-id')=='pcs-edit-section-title-pronunciation']
                if speakers:break
                web=next(n for n in tree.iter('node') if n.get('class')=='android.webkit.WebView');x1,y1,x2,y2=map(int,re.findall(r'\d+',web.get('bounds')));command('shell','input','swipe',str(x1+30),str(y1+150),str(x1+30),str(y2-100),'500')
            capture('speaker-entry');report['speakerFound']=bool(speakers)
            if args.probe:report['probeOnly']=True;return
            if speakers:tap_node(speakers[0],'pronunciation')
            else:
                from PIL import Image
                assert Image.open(out/'speaker-entry.png').size==(1080,2400)
                # Actual speaker observed beside Worcestershire in probe-v1.
                command('shell','input','tap','587','1112');report['steps'].append({'name':'pronunciation','realUi':True,'x':587,'y':1112,'observedScreenshot':'android-pronunciation-current-probe-v1/speaker-entry.png'})
            samples=[]
            pid=command('shell','pidof',package).strip()
            for index in range(60):
                sample=command('shell','dumpsys','media.player');(out/('player-'+str(index)+'.txt')).write_text(sample,encoding='utf8');samples.append(sample.split('Decoder infos')[0]);time.sleep(.15)
                if 'state(8), atEOS(1)' in samples[-1]:break
            owned=[s for s in samples if 'pid: '+pid+',' in s and 'packageName: org.wikipedia,' in s]
            playing=[s for s in owned if 'state(5), atEOS(0)' in s and 'renderer(paused(0)' in s and 'decoder(c2.android.mp3.decoder)' in s]
            progress=[int(re.search(r'NPDecoder: (\d+) messages',s).group(1)) for s in playing if re.search(r'NPDecoder: (\d+) messages',s)]
            assert len(progress)>1 and max(progress)>min(progress),'Native MP3 decoding did not advance during playback'
            assert any('state(8), atEOS(1)' in s for s in owned),'Native player did not reach completion'
            capture('after-playback');report.update(passed=True,nativePlayback=True,decoderProgress=True,completed=True,decoderMessages=progress,playerPid=pid)
        except Exception as error:
            report['error']=str(error)
            try: dump('failure'); capture('failure')
            except Exception: pass
            raise
        finally:
            command('shell','am','force-stop',package); (out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__': main()
