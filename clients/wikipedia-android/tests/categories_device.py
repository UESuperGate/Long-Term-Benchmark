"""Public Wikipedia category navigation through actual native Harmony UI."""
import argparse,hashlib,json,pathlib,re,shlex,shutil,subprocess,sys,time
ROOT=pathlib.Path(__file__).resolve().parents[3];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import LOCK_EX,flock,lock_path
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);project=ROOT/'clients/wikipedia-android/harmony';bundle='org.wikipedia.harmony.baseline';binary=str(hdc_bin())
report={'passed':False,'agentResult':False,'platform':'harmony','readOnly':True,'steps':[]}
def command(*values):
    args=[binary,'-t',a.serial,*values] if values[0]!='shell' else [binary,'-t',a.serial,'shell',shlex.join(values[1:])]
    r=subprocess.run(args,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=60)
    if r.returncode or '[Fail]' in r.stdout:raise RuntimeError(r.stdout+r.stderr)
    return r.stdout
def rows(node):
    yield node.get('attributes',{})
    for child in node.get('children',[]):yield from rows(child)
def dump(name):
    for _ in range(5):
        result=command('shell','uitest','dumpLayout');remote=re.search(r'/data/\S+\.json',result)
        if remote:break
        time.sleep(1)
    assert remote,'No UI hierarchy'
    raw=command('shell','cat',remote.group());(out/(name+'.json')).write_text(raw,encoding='utf8');return list(rows(json.loads(raw)))
def wait(value,name,timeout=90):
    deadline=time.monotonic()+timeout
    while time.monotonic()<deadline:
        tree=dump(name);found=[r for r in tree if (r.get('id')==value or r.get('text')==value) and r.get('visible')=='true']
        if found:return found
        error=next((r.get('text') for r in tree if r.get('id')=='error-message' and r.get('text')),None)
        if error:raise AssertionError(error)
        target=next((r for r in tree if r.get('id')==value or r.get('text')==value),None);scroll=next((r for r in tree if r.get('type')=='Scroll' and r.get('visible')=='true'),None)
        if target and scroll:
            bounds=list(map(int,re.findall(r'-?\d+',scroll.get('bounds',''))));original=list(map(int,re.findall(r'-?\d+',target.get('origBounds',''))))
            if len(bounds)==4 and len(original)==4:
                x1,y1,x2,y2=bounds;up=original[1]>=y1;command('shell','uitest','uiInput','swipe',str(x1+12),str(y2-120 if up else y1+120),str(x1+12),str(y1+120 if up else y2-120),'600')
        time.sleep(.7)
    raise AssertionError('Timed out: '+value)
def tap(value,name):
    found=wait(value,name+'-before');assert len(found)==1,(value,len(found));r=found[0];x1,y1,x2,y2=map(int,re.findall(r'-?\d+',r['bounds']));assert x2>x1 and y2>y1
    command('shell','uitest','uiInput','click',str((x1+x2)//2),str((y1+y2)//2));report['steps'].append({'name':name,'id':value,'bounds':r['bounds'],'realUi':True});time.sleep(.5)
def capture(name):
    command('shell','uitest','screenCap','-p','/data/local/tmp/wiki-categories.png');command('file','recv','/data/local/tmp/wiki-categories.png',str(out/(name+'.png')))
def launch(title):
    command('shell','aa','force-stop',bundle);command('shell','aa','start','-b',bundle,'-a','EntryAbility','-U','https://en.wikipedia.org/wiki/'+title.replace(' ','_'))
(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
with lock_path('long-term-benchmark-full-build.lock').open('a+') as lock:
    flock(lock,LOCK_EX);shutil.copyfile(project/'entry/build/default/outputs/default/entry-default-unsigned.hap',out/'subject.hap');shutil.copyfile(project/'.benchmark-build-receipt.json',out/'build-receipt.json')
    digest=hashlib.sha256((out/'subject.hap').read_bytes()).hexdigest();assert any(x['sha256']==digest for x in json.loads((out/'build-receipt.json').read_text())['artifacts']);report['artifactSha256']=digest
with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
    flock(lock,LOCK_EX)
    try:
        report['install']=command('install','-r',str(out/'subject.hap'));launch('Ada Lovelace');wait('article-web','reader')
        tap('reader-more','reader-more');tap('reader-categories','reader-categories');wait('category-Category:British computer scientists','article-categories');capture('parents')
        tap('category-Category:British computer scientists','category-open');wait('category-title','category');tap('category-pages','pages')
        deadline=time.monotonic()+90
        while time.monotonic()<deadline:
            tree=dump('members');members=[r for r in tree if r.get('id','').startswith('category-member-')]
            if members:break
            time.sleep(1)
        assert members,'No category members';report['members']=[r['id'] for r in members];capture('pages');tap(members[0]['id'],'member-preview');wait('link-preview-extract','preview');capture('preview');tap('link-preview-back','preview-back');wait('category-title','preview-return')
        tap('category-parents','category-parents');wait('categories-back','parent-list');capture('category-parents');tap('categories-back','parent-back')
        tap('category-back','reader-back');wait('article-web','reader-return');report['readerCategoryReturn']=True
        launch('Category:Computer scientists');wait('category-title','deep-category');tap('category-subcategories','subcategories')
        deadline=time.monotonic()+90
        while time.monotonic()<deadline:
            tree=dump('subcategories');sub=[r for r in tree if r.get('id','').startswith('category-member-Category:')]
            if sub:break
            time.sleep(1)
        assert sub,'No subcategories';capture('subcategories');chosen=sub[0]['id'];tap(chosen,'subcategory-open');assert wait('category-title','child-title')[0]['text']==chosen.removeprefix('category-member-');capture('child');tap('category-back','child-back');assert wait('category-title','parent-return')[0]['text']=='Category:Computer scientists'
        report.update(passed=True,subcategoryNavigation=True,deepLink=True,articlePreview=True)
    except Exception as error:
        report['error']=str(error)
        try:dump('failure');capture('failure')
        except Exception:pass
        raise
    finally:command('shell','aa','force-stop',bundle);(out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
