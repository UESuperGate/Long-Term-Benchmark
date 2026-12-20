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
            pager=wait(package+':id/pager','gallery-pager')[0]; x1,y1,x2,y2=map(int,re.findall(r'\d+',pager.get('bounds')))
            command('shell','input','swipe',str(x2-70),str((y1+y2)//2),str(x1+70),str((y1+y2)//2),'500')
            wait(package+':id/imageView','gallery-next'); dump('gallery-next-attribution'); capture('gallery-next')
            command('shell','input','keyevent','4'); wait(package+':id/page_save','gallery-return')
            references=[]
            for attempt in range(12):
                tree=dump('reference-search-'+str(attempt))
                toolbar=matches(tree,package+':id/page_save')
                bottom=int(re.findall(r'\d+',toolbar[0].get('bounds'))[1]) if toolbar else 2200
                references=[]
                for node in tree.iter('node'):
                    if not (node.get('resource-id','').startswith('cite_ref-') or re.fullmatch(r'\[[0-9]+\]',node.get('text') or node.get('content-desc') or '')): continue
                    xx1,yy1,xx2,yy2=map(int,re.findall(r'\d+',node.get('bounds')))
                    if xx2>xx1 and yy2>yy1 and yy1>250 and yy2<bottom-20: references.append(node)
                if references: break
                web=next(n for n in tree.iter('node') if n.get('class')=='android.webkit.WebView')
                x1,y1,x2,y2=map(int,re.findall(r'\d+',web.get('bounds')))
                command('shell','input','swipe',str((x1+x2)//2),str(min(y2,bottom)-120),str((x1+x2)//2),str(max(y1+130,450)),'600')
            assert references,'No visible inline reference'; tap_node(references[0],'reference-open')
            wait(package+':id/reference_title_text','reference-dialog'); capture('reference')
            command('shell','input','keyevent','4'); tree=dump('reference-return'); assert not matches(tree,package+':id/reference_title_text')
            if args.discussion:
                tap(package+':id/page_toolbar_button_show_overflow_menu','reader-overflow')
                tap(package+':id/page_view_talk_page','discussion-open')
                topics=wait(package+':id/topicTitleText','discussion-topics')
                report['discussionTitles']=[node.get('text') for node in topics]; capture('discussion-topics')
                tap_node(topics[-1],'discussion-topic'); wait(package+':id/talkRecyclerView','discussion-thread')
                time.sleep(2); dump('discussion-thread-rendered'); capture('discussion-thread')
                if args.contributions:
                    authors=wait(package+':id/userNameTapTarget','discussion-authors');author=authors[0].get('content-desc');assert author
                    tap_node(authors[0],'contribution-author');tap('View user contributions','contribution-menu','text')
                    wait(package+':id/user_contrib_recycler','contribution-list');titles=wait(package+':id/articleTitle','contribution-rows');assert titles
                    capture('contributions');report['contributions']={'user':author,'visibleTitles':[n.get('text') for n in titles],'nativeList':True}
                    command('shell','input','keyevent','4');wait(package+':id/talkRecyclerView','contribution-return-thread')
                command('shell','input','keyevent','4'); wait(package+':id/topicTitleText','discussion-return-topics')
                if args.discussion_compose:
                    tap(package+':id/talkNewTopicButton','discussion-new-topic');time.sleep(2)
                    tree=dump('discussion-compose-initial')
                    if matches(tree,'Got it','text'): tap('Got it','discussion-temp-account-notice','text')
                    tap(package+':id/replySubjectText','discussion-subject');command('shell','input','text','Local%smigration%spreview')
                    tap(package+':id/inputEditText','discussion-message');command('shell','input','text','This%sis%sa%slocal%sregression%sdraft.%sDo%snot%spublish.')
                    command('shell','input','keyevent','4');tap(package+':id/replyNextButton','discussion-preview-next')
                    wait('Preview','discussion-preview','text');wait('This is a local regression draft. Do not publish.','discussion-preview-body','text');capture('discussion-preview');dump('discussion-preview-rendered')
                    command('shell','input','keyevent','4');wait(package+':id/inputEditText','discussion-preview-return')
                    assert wait(package+':id/inputEditText','discussion-text-retained')[0].get('text')=='This is a local regression draft. Do not publish.'
                    command('shell','input','keyevent','4');tap('android:id/button1','discussion-discard-local-draft');wait(package+':id/topicTitleText','discussion-discard-return')
                    report['discussionCompose']={'livePreview':True,'textRetained':True,'discardedLocalDraft':True,'published':False}
                command('shell','input','keyevent','4'); wait(package+':id/page_save','discussion-return-reader')
                report['discussion']={'topics':True,'thread':True,'published':False}
            report['scenarios']=['lead-image','gallery-attribution','gallery-swipe','inline-reference-dialog','reference-native-back']; report['passed']=True
        except Exception as error:
            report['error']=str(error)
            try: dump('failure'); capture('failure')
            except Exception: pass
            raise
        finally:
            command('shell','am','force-stop',package); (out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding='utf8')
    print(json.dumps(report,ensure_ascii=False))
if __name__=='__main__': main()
