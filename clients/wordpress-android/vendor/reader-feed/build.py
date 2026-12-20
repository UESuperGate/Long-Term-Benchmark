"""Bounded original ReaderUtils slug conversion; JVM reference is not Android."""
import argparse,base64,hashlib,json,os,shutil,subprocess,sys,time
from pathlib import Path
import psutil
ROOT=Path(__file__).resolve().parents[4]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path
parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--android-reference',type=Path,help='Retained actual Android original-function output; mandatory for Android regex profile validation');args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False);base=Path(__file__).parent
java=ROOT.parent/'.tools/temurin17/jdk-17.0.21.1+2/bin'
jars=sorted((ROOT/'work/wordpress-parallel-reader-transpiler-20261217-v1/maven-0.14.1').rglob('*.jar'))
report={'passed':False,'nativeAndroidParityPassed':False,'nativeHarmonyPassed':False,'maxJvmHeapMiB':256,'resources':[]}
def run(command,name,required=True):
    with (out/(name+'.log')).open('w',encoding='utf8') as log:
        child=subprocess.Popen(list(map(str,command)),stdout=log,stderr=subprocess.STDOUT,cwd=ROOT)
        deadline=time.monotonic()+180
        while child.poll() is None:
            try:
                p=psutil.Process(child.pid);report['resources'].append({'phase':name,'rssMiB':round(p.memory_info().rss/1048576,2),'cpuAffinity':p.cpu_affinity(),'argv':p.cmdline()})
            except psutil.Error:pass
            if time.monotonic()>deadline:child.kill();child.wait();raise RuntimeError(name+' exceeded 180 seconds')
            time.sleep(.1)
        if required:assert child.returncode==0,name+' failed; log retained'
        return child.returncode
try:
    sources=[*base.rglob('*.java'),*base.rglob('*.txt'),*base.glob('*.mjs'),*base.rglob('*.patch'),*base.rglob('*.json'),Path(__file__),*jars]
    report['sourceHashes']={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in sources}
    for p in sources:
        if p.is_relative_to(base):
            destination=out/p.relative_to(base);destination.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(p,destination)
    text=(base/'WordPressReaderSlug.java').read_text(encoding='utf8')
    assert all(p.read_text(encoding='utf8') in text for p in base.glob('original-method-*.java.txt'))
    psutil.Process().nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);psutil.Process().cpu_affinity([15])
    with lock_path('long-term-benchmark-wordpress-reader-host-build.lock').open('a+b') as lease:
        flock(lease,LOCK_EX);report['availableMiBBeforeLaunch']=int(psutil.virtual_memory().available/1048576)
        if report['availableMiBBeforeLaunch']<2048:report['resourceDeferred']=True
        else:
            classes=out/'classes';classes.mkdir();generated=out/'generated';generated.mkdir();cp=os.pathsep.join(map(str,jars))
            run([java/'javac.exe','-J-Xmx128m','-J-XX:ActiveProcessorCount=1','-encoding','UTF-8','-cp',cp,'-d',classes,*base.rglob('*.java')],'javac')
            run([java/'java.exe','-Xmx256m','-XX:ActiveProcessorCount=1','-cp',str(classes)+os.pathsep+cp,'CompileReaderSlug',generated,classes,*jars],'teavm')
            vectors=['',' ', 'a b','a.b','a-- b','a----b','&amp;','x &amp; y','a%20b','%broken','a:b','http://','https://例え.テスト/','中文 标题','العربية عنوان','😀 title','𐐀 letter','١٢ digits','a\u00a0b','x\ty','x\ny','<title>','a[0]','name|test','one+two','one#two','A_B','A/B','a?b=c','a@b','a{b}','a\\b','1:topic','a\u0000b','a\ud800b']
            native=ROOT/'audits/wordpress_parallel_20261216/cookie-reader-extended-native-v6/native-reference.json'
            vectors += [row['input'] for row in json.loads(native.read_text(encoding='utf8'))['readerTitleVectors']]
            inputs=out/'inputs.txt';inputs.write_text(''.join(base64.b64encode(s.encode('utf-16le',errors='surrogatepass')).decode()+'\n' for s in vectors),encoding='ascii')
            report['inputCount']=len(vectors)
            run([java/'java.exe','-Xmx64m','-XX:ActiveProcessorCount=1','-cp',str(classes)+os.pathsep+cp,'ReaderSlugReference',inputs],'jvm-reference')
            # The JS runner writes every difference before failing.
            run(['node','--max-old-space-size=128',base/'slug-parity.mjs',generated/'WordPressReaderSlug.js',inputs,out/'jvm-reference.log',out/'parity.json'],'js-parity',required=not bool(args.android_reference))
            parity=json.loads((out/'parity.json').read_text(encoding='utf8'));report['ordinaryJvmComparison']=parity
            if args.android_reference:
                reference_bytes=args.android_reference.read_bytes();reference=json.loads(reference_bytes);assert reference['completed'] is True
                assert [base64.b64decode(row['inputBase64']) for row in reference['readerSlugVectors']]==[s.encode('utf-16le',errors='surrogatepass') for s in vectors]
                (out/'actual-android-reference.json').write_bytes(reference_bytes)
                report['actualAndroidReferenceSha256']=hashlib.sha256(reference_bytes).hexdigest()
                compare=ROOT/'clients/wordpress-android/tests/reader_slug_native_compare.mjs';shutil.copyfile(compare,out/compare.name)
                run(['node','--max-old-space-size=128',compare,generated/'WordPressReaderSlug.js',out/'actual-android-reference.json',out/'android-parity.json'],'android-parity')
                android=json.loads((out/'android-parity.json').read_text(encoding='utf8'));assert android['passed'];report['nativeAndroidParityPassed']=True
            else:assert parity['passed']
            artifact=generated/'WordPressReaderSlug.js';report['artifact']={'path':str(artifact),'bytes':artifact.stat().st_size,'sha256':hashlib.sha256(artifact.read_bytes()).hexdigest()}
            report['singleCpuObserved']=bool(report['resources']) and all(len(p['cpuAffinity'])==1 for p in report['resources'])
            report['peakObservedChildMiB']=max(p['rssMiB'] for p in report['resources']);assert report['singleCpuObserved']
            report['sourceUnchanged']=all(hashlib.sha256(Path(p).read_bytes()).hexdigest()==v for p,v in report['sourceHashes'].items());assert report['sourceUnchanged'];report['passed']=True
except BaseException as error:report['error']=repr(error)
finally:
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
    print(json.dumps({key:report.get(key) for key in ('passed','inputCount','resourceDeferred','peakObservedChildMiB','error')}))
sys.exit(0 if report['passed'] else 1)
