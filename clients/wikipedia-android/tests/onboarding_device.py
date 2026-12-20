"""Real native introduction navigation; separate packages and device leases."""
import argparse,hashlib,json,pathlib,re,shlex,shutil,subprocess,sys,time,xml.etree.ElementTree as ET
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin,android_sdk
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--platform',choices=['android','harmony'],required=True);p.add_argument('--project',type=pathlib.Path);p.add_argument('--bundle');p.add_argument('--build-report',type=pathlib.Path);p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);harmony=a.platform=='harmony';serial='127.0.0.1:10178' if harmony else 'emulator-5554';package=a.bundle or 'org.wikipedia.integration'
binary=str(hdc_bin()) if harmony else str(android_sdk()/'platform-tools/adb.exe');report={'passed':False,'platform':a.platform,'agentResult':False,'steps':[],'externalPolicyNavigation':'not yet verified','loginCompletion':'covered separately; this scenario checks cancellation'}
def command(*parts):
    args=[binary,'-t' if harmony else '-s',serial,*parts]
    if parts[0]=='shell':args=[binary,'-t' if harmony else '-s',serial,'shell',shlex.join(parts[1:])]
    r=subprocess.run(args,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=180)
    if r.returncode or '[Fail]' in r.stdout:raise RuntimeError(r.stdout+r.stderr)
    return r.stdout
def dump(name):
    if harmony:
        raw=command('shell','uitest','dumpLayout');match=re.search(r'/data/\S+\.json',raw);assert match,raw
        raw=command('shell','cat',match.group());(out/(name+'.json')).write_text(raw,encoding='utf8')
        def walk(n):
            yield n.get('attributes',{})
            for child in n.get('children',[]):yield from walk(child)
        return [{'id':r.get('id'),'text':r.get('text'),'type':r.get('type'),'visible':r.get('visible')=='true','bounds':r.get('bounds','')} for r in walk(json.loads(raw))]
    remote='/data/local/tmp/wiki-onboarding-'+str(__import__('os').getpid())+'.xml'
    for attempt in range(5):
        try:
            command('shell','uiautomator','dump',remote);raw=command('shell','cat',remote);ET.fromstring(raw);break
        except Exception:
            if attempt==4:raise
            time.sleep(2)
    (out/(name+'.xml')).write_text(raw,encoding='utf8')
    return [{'id':n.get('resource-id'),'text':n.get('text'),'visible':n.get('enabled')=='true','bounds':n.get('bounds','')} for n in ET.fromstring(raw).iter('node')]
def wait(value,name):
    deadline=time.monotonic()+60;attempt=0
    while time.monotonic()<deadline:
        tree=dump(name);result=[r for r in tree if value in [r['id'],r['text']] and r['visible']]
        if result:return result[0]
        if harmony and value.startswith('onboarding-'):
            scroll=next((r for r in tree if r.get('type')=='Scroll' and r['visible']),None)
            if scroll:
                x1,y1,x2,y2=map(int,re.findall(r'-?\d+',scroll['bounds']));down=(attempt//3)%2==0
                command('shell','uitest','uiInput','swipe',str(x1+24),str(y2-100 if down else y1+100),str(x1+24),str(y1+100 if down else y2-100),'600');attempt+=1
        time.sleep(1)
    raise AssertionError('Missing native control: '+value)
def tap(value,name,text=None):
    r=wait(value,name+'-before');x1,y1,x2,y2=map(int,re.findall(r'-?\d+',r['bounds']));assert x2>x1 and y2>y1
    if harmony:
        command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2))
        if text is not None:
            command('shell','uitest','uiInput','keyEvent','2072','2017');command('shell','uitest','uiInput','keyEvent','2055');command('shell','uitest','uiInput','text',text);time.sleep(1)
            if any(r['id']=='KeyboardCanvas' and r['visible'] for r in dump(name+'-keyboard')):command('shell','uitest','uiInput','keyEvent','2')
    else:command('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2))
    report['steps'].append({'control':value,'realUi':True});time.sleep(.7)
def capture(name):
    remote='/data/local/tmp/wiki-onboarding.png'
    if harmony:command('shell','uitest','screenCap','-p',remote);command('file','recv',remote,str(out/(name+'.png')))
    else:command('shell','screencap','-p',remote);command('pull',remote,str(out/(name+'.png')))
def start(introduction=False):
    if harmony:command('shell','aa','force-stop',package);command('shell','aa','start','-b',package,'-a','EntryAbility')
    else:
        command('shell','am','force-stop',package)
        if introduction:
            result=command('shell','run-as',package,'am','start','-n',package+'/org.wikipedia.onboarding.InitialOnboardingActivity')
            assert 'Error' not in result and 'Exception' not in result,result
        else:command('shell','am','start','-W','-n',package+'/org.wikipedia.main.MainActivity')
    time.sleep(2)
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
if harmony:
    assert a.project and package.startswith('org.wikipedia.harmony.integration.onboarding')
    with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
        flock(lock,LOCK_EX);shutil.copyfile(a.project/'entry/build/default/outputs/default/entry-default-unsigned.hap',out/'subject.hap');shutil.copyfile(a.project/'.benchmark-build-receipt.json',out/'build-receipt.json');shutil.copyfile(a.project/'integration-source-binding.json',out/'integration-source-binding.json')
        artifact=out/'subject.hap';digest=hashlib.sha256(artifact.read_bytes()).hexdigest();assert any(x['sha256']==digest for x in json.loads((out/'build-receipt.json').read_text())['artifacts']);report['artifactSha256']=digest
else:
    receipt=json.loads(a.build_report.read_text());artifact=pathlib.Path(receipt['artifact']['path']);assert hashlib.sha256(artifact.read_bytes()).hexdigest()==receipt['artifact']['sha256'];report['artifact']=receipt['artifact'];shutil.copyfile(a.build_report,out/'build-receipt.json')
with lock_path(('ltb-arkts-device-' if harmony else 'ltb-android-device-')+hashlib.sha256(serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock,LOCK_EX)
    try:
        command('install','-r',str(artifact));start()
        if harmony:
            wait('onboarding-title-0','welcome');capture('welcome');start();wait('onboarding-title-0','interrupted-cold');report['incompleteColdRestart']=True
            tap('onboarding-languages','languages');tap('onboarding-language-search','language-search','German');tap('onboarding-add-de','add-german');wait('onboarding-selected-de','german-selected');tap('onboarding-up-de','german-up');tap('onboarding-down-de','german-down');tap('onboarding-languages-done','languages-done');start();wait('onboarding-language-de','languages-cold');report['languageSelectionPersistence']=True
            tap('onboarding-next','explore');wait('onboarding-title-1','explore-page');capture('explore');tap('onboarding-back','back');wait('onboarding-title-0','back-welcome');tap('onboarding-next','next-explore');tap('onboarding-next','reading-lists');wait('onboarding-title-2','reading-page');capture('reading');tap('onboarding-login','login');wait('login-submit','login-page');command('shell','uitest','uiInput','keyEvent','2');wait('onboarding-title-2','login-cancel');tap('onboarding-next','privacy');wait('onboarding-title-3','privacy-page');wait('onboarding-privacy','privacy-link');wait('onboarding-terms','terms-link');capture('privacy');tap('onboarding-done','finish');wait('home-search','home');start();wait('home-search','completed-cold');report['completionColdRestart']=True
        else:
            prefix=package+':id/';wait(prefix+'fragment_onboarding_forward_button','welcome');capture('welcome');start();wait(prefix+'fragment_onboarding_forward_button','interrupted-cold');report['incompleteColdRestart']=True;tap(prefix+'fragment_onboarding_forward_button','explore');wait('New ways to explore','explore-page');capture('explore');command('shell','input','keyevent','4');wait(prefix+'nav_tab_more','back-exits-introduction');capture('back-exits-introduction');report['systemBack']='exits introduction to MainActivity in pinned Android build';start();wait(prefix+'fragment_onboarding_forward_button','restart-incomplete');tap(prefix+'fragment_onboarding_forward_button','next-explore');tap(prefix+'fragment_onboarding_forward_button','reading');wait('Reading lists with sync','reading-page');capture('reading');tap(prefix+'fragment_onboarding_forward_button','privacy');wait('Data & Privacy','privacy-page');capture('privacy');tap(prefix+'fragment_onboarding_done_button','finish');start();wait(prefix+'nav_tab_more','completed-cold');report['completionColdRestart']=True;report['entry']='normal launcher of new isolated package, unmodified pinned application logic'
        report['passed']=True
    except Exception as error:
        report['error']=str(error)
        try:dump('failure');capture('failure')
        except Exception:pass
        raise
    finally:
        if harmony:command('shell','aa','force-stop',package)
        else:command('shell','am','force-stop',package)
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
