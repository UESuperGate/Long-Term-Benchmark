"""Bounded javac type/link check against exact existing original dependencies.

This is not a JVM runtime comparison or Android/TeaVM/product UI acceptance.
No Gradle, device, SDK build, network or shared cache mutation is performed.
"""
import argparse, hashlib, json, os, shutil, subprocess, sys, time
from pathlib import Path
import psutil

ROOT=Path(__file__).resolve().parents[4]
BASE=Path(__file__).parent
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence',type=Path,required=True)
args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
(out/'check_wrapper.py').write_bytes(Path(__file__).read_bytes())
report={'passed':False,'compiled':False,'runtimeCompared':False,'androidNativePassed':False,
        'teavmConverted':False,'canonicalRuntimeChanged':False,'resources':[],
        'boundary':'Compile only against common original cached Wasabi bytecode; no Vanilla role inference.'}
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
try:
    process=psutil.Process();process.cpu_affinity([15]);process.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
    report['availableMiBBeforeLaunch']=int(psutil.virtual_memory().available/1048576)
    assert report['availableMiBBeforeLaunch']>=2048,'Host memory below unchanged 2048MiB gate'
    build=ROOT/'_sources/wordpress-cloud-fixture-237-20261216/WordPress/build'
    cache=ROOT.parent/'.tools/gradle-cache/caches/modules-2/files-2.1'
    classpath=[build/'intermediates/javac/jetpackWasabiDebug/classes',
               build/'tmp/kotlin-classes/jetpackWasabiDebug',
               build/'intermediates/compile_and_runtime_not_namespaced_r_class_jar/jetpackWasabiDebug/R.jar',
               ROOT/'_sources/wordpress-utils-3.10.0/classes.jar',
               ROOT.parent/'.tools/android-sdk-wikipedia/platforms/android-36/android.jar',
               next((cache/'org.jsoup/jsoup/1.16.2').glob('*/*.jar'))]
    # These annotation declarations affect compilation only, never media policy.
    classpath+=list((cache/'androidx.annotation/annotation').glob('*/*/*.jar'))
    classpath+=list((cache/'androidx.annotation/annotation-jvm').glob('*/*/*.jar'))
    classpath+=list((cache/'org.jetbrains.kotlin/kotlin-stdlib/1.9.10').glob('*/*.jar'))
    inputs=[Path(__file__),BASE/'WordPressReaderMedia.java',BASE/'wrapper-boundary.json']
    inputs+=sorted((BASE/'original-methods').glob('*.java.txt'))
    for item in classpath:
        assert item.exists(),str(item)
        inputs+=sorted(item.rglob('*.class')) if item.is_dir() else [item]
    report['inputHashes']={str(p):digest(p) for p in inputs}
    shutil.copyfile(BASE/'WordPressReaderMedia.java',out/'WordPressReaderMedia.java')
    with lock_path('long-term-benchmark-wordpress-reader-host-build.lock').open('a+') as lease:
        flock(lease,LOCK_EX)
        assert psutil.virtual_memory().available>=2048*1048576,'Memory changed before javac'
        classes=out/'classes';classes.mkdir()
        command=[ROOT.parent/'.tools/temurin17/jdk-17.0.21.1+2/bin/javac.exe',
                 '-J-Xmx128m','-J-XX:ActiveProcessorCount=1','-encoding','UTF-8','-proc:none',
                 '-cp',os.pathsep.join(map(str,classpath)),'-d',classes,BASE/'WordPressReaderMedia.java']
        report['command']=list(map(str,command))
        started=time.monotonic()
        with (out/'javac.log').open('w',encoding='utf8') as log:
            child=subprocess.Popen(report['command'],stdout=log,stderr=subprocess.STDOUT)
            while child.poll() is None:
                try:
                    observed=psutil.Process(child.pid)
                    report['resources'].append({'rssMiB':round(observed.memory_info().rss/1048576,2),
                        'affinity':observed.cpu_affinity(),'argv':observed.cmdline()})
                except psutil.Error:pass
                if time.monotonic()-started>60:
                    child.kill();child.wait();raise RuntimeError('Bounded javac exceeded60seconds')
                time.sleep(.02)
        report['durationSeconds']=round(time.monotonic()-started,3)
        assert child.returncode==0,'javac failed; exact compiler log retained'
        report['compiled']=True
        report['outputs']={str(p.relative_to(out)):digest(p) for p in classes.rglob('*.class')}
        assert report['resources'] and all(len(row['affinity'])==1 for row in report['resources'])
        report['peakChildMiB']=max(row['rssMiB'] for row in report['resources'])
        report['passed']=True
except BaseException as error:report['error']=str(error)
finally:
    report['inputsUnchanged']=all(Path(name).is_file() and digest(Path(name))==value
                                  for name,value in report.get('inputHashes',{}).items())
    if not report['inputsUnchanged']:report['passed']=False
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps({k:report.get(k) for k in ('passed','compiled','peakChildMiB','durationSeconds','error')}))
raise SystemExit(0 if report['passed'] else 1)
