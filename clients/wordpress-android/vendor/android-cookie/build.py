"""Prepare or compile unchanged complete Android CookieJar dependencies.

No SDK/device operation. --build explicitly invokes bounded javac; --convert
additionally tries the full dependency conversion without changing algorithms.
Neither phase implies CookieJar parity or product integration.
"""
import argparse,hashlib,json,os,shutil,subprocess,sys,time
from pathlib import Path
import psutil
ROOT=Path(__file__).resolve().parents[4];BASE=Path(__file__).parent
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True)
parser.add_argument('--build',action='store_true');parser.add_argument('--convert',action='store_true')
parser.add_argument('--android-reference',type=Path,help='Retained actual original Android cookie/store outputs')
parser.add_argument('--cookie-cases',type=Path,help='Exact unchanged primitive inputs used by that Android component')
args=parser.parse_args()
assert not args.convert or args.build
assert bool(args.android_reference)==bool(args.cookie_cases)
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
report={'passed':False,'prepared':False,'buildStarted':False,'conversionStarted':False,'originalCookieJarParityPassed':False,'nativePassed':False,'productChanged':False,'deviceOperationsStarted':False,'resources':[]}
def run(command,phase):
    report.setdefault('commands',{})[phase]=list(map(str,command))
    with (out/(phase+'.log')).open('w',encoding='utf8') as log:
        child=subprocess.Popen(list(map(str,command)),cwd=ROOT,stdout=log,stderr=subprocess.STDOUT);deadline=time.monotonic()+180
        while child.poll() is None:
            try:
                p=psutil.Process(child.pid);report['resources'].append({'phase':phase,'rssMiB':round(p.memory_info().rss/1048576,2),'affinity':p.cpu_affinity(),'argv':p.cmdline()})
            except psutil.Error:pass
            if time.monotonic()>deadline:child.kill();child.wait();raise RuntimeError(phase+' exceeded 180seconds')
            time.sleep(.1)
        assert child.returncode==0,phase+' failed; exact source/log retained'
try:
    boundary=json.loads((BASE/'source-boundary.json').read_text(encoding='utf8'))
    for entry in boundary['originalSources']:
        assert hashlib.sha256((BASE/entry['target']).read_bytes()).hexdigest()==entry['sha256'],'Original source modified'
    sources=[*BASE.rglob('*.java'),*BASE.rglob('*.json'),*BASE.rglob('*.patch'),*BASE.glob('*.mjs'),Path(__file__)]
    report['sourceHashes']={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in sources}
    for p in sources:
        dest=out/'inputs'/p.relative_to(BASE);dest.parent.mkdir(exist_ok=True,parents=True);shutil.copyfile(p,dest)
    if args.android_reference:
        references=[args.android_reference,args.cookie_cases]
        report['referenceInputHashes']={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in references}
        shutil.copyfile(args.android_reference,out/'actual-android-reference.json');shutil.copyfile(args.cookie_cases,out/'cookie-cases.json')
        native=json.loads((out/'actual-android-reference.json').read_text(encoding='utf8'));cases=json.loads((out/'cookie-cases.json').read_text(encoding='utf8'))
        assert native['completed'] is True
        assert [(r['case'],r['url']) for r in native['cookieVectors']]==[(case[0],url) for case in cases for url in case[3]],'Actual Android query identity/order mismatch'
        assert [r['case'] for r in native['cookieStages']]==[case[0] for case in cases],'Actual Android store stages mismatch'
    jars=sorted((ROOT/'work/wordpress-parallel-reader-transpiler-20261217-v1/maven-0.14.1').rglob('*.jar'))
    jars+=sorted((ROOT/'work/wordpress-parallel-cookie-reader-slug-android-237-20261217-v8/libs').glob('*.jar'))
    assert jars;report['dependencyHashes']={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in jars}
    report['prepared']=True
    if args.build:
        psutil.Process().nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);psutil.Process().cpu_affinity([15])
        with lock_path('long-term-benchmark-wordpress-reader-host-build.lock').open('a+b') as lease:
            flock(lease,LOCK_EX);report['availableMiBBeforeLaunch']=int(psutil.virtual_memory().available/1048576)
            if report['availableMiBBeforeLaunch']<2048:report['resourceDeferred']=True
            else:
                report['buildStarted']=True;java=ROOT.parent/'.tools/temurin17/jdk-17.0.21.1+2/bin'
                android=out/'android-classes';android.mkdir();classes=out/'classes';classes.mkdir();cp=os.pathsep.join(map(str,jars))
                adapters=BASE/'platform-adapters'
                roots=[BASE/'android-source/ojluni/src/main/java',BASE/'android-source/luni/src/main/java',adapters]
                base_sources=[*BASE.glob('android-source/**/*.java'),adapters/'dalvik/system/VMRuntime.java',adapters/'android/compat/annotation/UnsupportedAppUsage.java']
                run([java/'javac.exe','-J-Xmx128m','-J-XX:ActiveProcessorCount=1','-encoding','UTF-8','--patch-module','java.base='+os.pathsep.join(map(str,roots)),'-d',android,*base_sources],'android-javac')
                client_sources=[*BASE.glob('src/**/*.java'),adapters/'androidx/annotation/NonNull.java',BASE/'WordPressCookieJar.java',BASE/'CompileWordPressCookie.java',*BASE.glob('classlib-patches/*.java')]
                run([java/'javac.exe','-J-Xmx128m','-J-XX:ActiveProcessorCount=1','-encoding','UTF-8','--patch-module','java.base='+str(android),'-cp',cp,'-d',classes,*client_sources],'client-javac')
                report['originalFullSourceJavacPassed']=True
                if args.convert:
                    report['conversionStarted']=True;generated=out/'generated';generated.mkdir()
                    run([java/'java.exe','-Xmx256m','-XX:ActiveProcessorCount=1','-cp',str(classes)+os.pathsep+cp,'CompileWordPressCookie',generated,android,classes,*jars],'teavm')
                    artifact=generated/'WordPressCookieJar.js';report['artifact']={'path':str(artifact),'bytes':artifact.stat().st_size,'sha256':hashlib.sha256(artifact.read_bytes()).hexdigest()}
                    report['conversionPassed']=True
                    if args.android_reference:
                        run(['node','--max-old-space-size=128',BASE/'cookie-parity.mjs',artifact,out/'cookie-cases.json',out/'actual-android-reference.json',out/'android-parity.json'],'actual-android-parity')
                        parity=json.loads((out/'android-parity.json').read_text(encoding='utf8'));assert parity['passed']
                        report['originalCookieJarReferenceVectorsPassed']=True
                        report['actualAndroidQueries']=parity['queries'];report['actualAndroidStoreStages']=parity['storeStages']
                report['singleCpuObserved']=bool(report['resources']) and all(len(p['affinity'])==1 for p in report['resources']);assert report['singleCpuObserved']
                report['peakObservedChildMiB']=max(p['rssMiB'] for p in report['resources']);report['passed']=True
except BaseException as error:report['error']=repr(error)
finally:
    report['sourcesUnchanged']=bool(report.get('sourceHashes')) and all(hashlib.sha256(Path(p).read_bytes()).hexdigest()==digest for p,digest in report.get('sourceHashes',{}).items())
    if not report['sourcesUnchanged']:report['passed']=False
    report['referenceInputsUnchanged']=all(hashlib.sha256(Path(p).read_bytes()).hexdigest()==digest for p,digest in report.get('referenceInputHashes',{}).items())
    if not report['referenceInputsUnchanged']:report['passed']=False
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ('passed','prepared','buildStarted','resourceDeferred','originalFullSourceJavacPassed','conversionPassed','error')}))
sys.exit(0 if report['passed'] or (report['prepared'] and not args.build) else 1)
