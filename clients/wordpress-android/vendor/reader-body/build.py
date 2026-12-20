"""Convert unchanged Reader body shell methods, independent bounded host JVM."""
import argparse
import base64
import ctypes
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time
import psutil

ROOT=Path(__file__).resolve().parents[4]
sys.path.insert(0,str(ROOT/'scripts'))
sys.path.insert(0,str(ROOT/'clients/wordpress-android/tests'))
from ltb_filelock import LOCK_EX,flock,lock_path
from build_resource_limited_hap import available_mib
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence',required=True,type=Path)
args=parser.parse_args()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
base=Path(__file__).parent
java=ROOT.parent/'.tools/temurin17/jdk-17.0.21.1+2/bin'
tooling=ROOT/'work/wordpress-parallel-reader-transpiler-20261217-v1/maven-0.14.1'
jars=sorted(tooling.rglob('*.jar'))
cache=ROOT.parent/'.tools/gradle-cache/caches/modules-2/files-2.1'
jars += [ROOT/'_sources/wordpress-utils-3.10.0/classes.jar',next((cache/'org.jsoup/jsoup/1.16.2').glob('*/*.jar'))]
jars += [next((cache/module).glob('*/*.jar')) for module in ('org.apache.commons/commons-text/1.10.0','org.apache.commons/commons-lang3/3.12.0')]
native=ROOT/'audits/wordpress_parallel_20261216/cookie-reader-extended-native-v6/native-reference.json'
report={'passed':False,'agentResult':False,'nativeHarmonyPassed':False,'fullReaderUiPassed':False,
 'buildStarted':False,'maxJvmHeapMiB':256,'maxWorkers':1,'resources':[],
 'boundary':'Unchanged original Utils3.10 binary excerpt method + original renderer HTML/CSS shell conversion. RTL/theme/CSS URL/display/script inputs remain explicit platform adapters; original Jsoup body preparation and media rewriting are not replaced or claimed complete.'}
def save():
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
def run(command,phase):
 with (out/(phase+'.log')).open('w',encoding='utf-8') as log:
  child=subprocess.Popen(list(map(str,command)),stdout=log,stderr=subprocess.STDOUT)
  while child.poll() is None:
   try:
    observed=psutil.Process(child.pid)
    report['resources'].append({'phase':phase,'pid':observed.pid,'rssMiB':round(observed.memory_info().rss/1048576,2),'affinity':observed.cpu_affinity(),'heapArg':[v for v in observed.cmdline() if 'Xmx' in v]})
   except (psutil.NoSuchProcess,psutil.AccessDenied):pass
   try:child.wait(timeout=.25)
   except subprocess.TimeoutExpired:pass
 assert child.returncode==0,phase+' failed; logs retained'
try:
 report['availableMiBBeforeLaunch']=available_mib()
 if report['availableMiBBeforeLaunch']<2048:
  report['resourceDeferred']=True
 else:
  process=psutil.Process();allowed=process.cpu_affinity();process.cpu_affinity([allowed[-1]]);process.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
  report['cpuAffinity']=process.cpu_affinity()
  sources=[Path(__file__),base/'CompileReaderBody.java',base/'WordPressReaderBody.java',base/'original-format-method.java.txt',base/'source-boundary.json',base/'ReaderBodyReference.java',base/'body-parity.mjs',base/'TextUtils.java',native,base/'TInvalidParameterException.java',base/'ReaderBodyPrepareReference.java',base/'body-prepare-parity.mjs',*jars]
  report['sourceHashes']={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in sources}
  for p in sources[:12]:shutil.copyfile(p,out/p.name)
  assert (base/'original-format-method.java.txt').read_text(encoding='utf-8').strip() in (base/'WordPressReaderBody.java').read_text(encoding='utf-8')
  with lock_path('long-term-benchmark-wordpress-reader-host-build.lock').open('a+') as lease:
   flock(lease,LOCK_EX)
   assert available_mib()>=2048,'Host memory changed before compile'
   classes=out/'classes';classes.mkdir()
   cp=os.pathsep.join(map(str,jars))
   report['buildStarted']=True;save()
   run([java/'javac.exe','-J-Xmx128m','-encoding','UTF-8','-cp',cp,'-d',classes,base/'WordPressReaderBody.java',base/'CompileReaderBody.java',base/'ReaderBodyReference.java',base/'TextUtils.java',base/'TInvalidParameterException.java',base/'ReaderBodyPrepareReference.java'],'javac')
   generated=out/'generated';generated.mkdir()
   run([java/'java.exe','-Xmx256m','-XX:ActiveProcessorCount=1','-cp',str(classes)+os.pathsep+cp,'CompileReaderBody',generated,classes,*jars],'teavm')
   artifact=generated/'WordPressReaderBody.js'
   run([java/'java.exe','-Xmx128m','-XX:ActiveProcessorCount=1','-cp',str(classes)+os.pathsep+cp,'ReaderBodyReference'],'jvm-reference')
   run(['node','--max-old-space-size=128',base/'body-parity.mjs',artifact,out/'jvm-reference.log',out/'body-parity.json',native],'js-parity')
   parity=json.loads((out/'body-parity.json').read_text(encoding='utf-8'))
   assert parity['passed']
   report['parityCases']=parity['cases'];report['differences']=len(parity['differences'])
   report['actualAndroidExcerptCases']=parity['actualAndroidExcerptCases']
   body_cases=[row['input'] for row in json.loads(native.read_text(encoding='utf-8'))['readerTitleVectors']]
   body_cases += [
    "<p style=\"color:red\">Hello <b style='font-size:99px'>x</b></p>",
    '<script>window.embed=1;</script><iframe src="//video.example/a" style="width:1px"></iframe>',
    '<style>.test{color:red}</style><input style="display:none"><div>body</div>',
    '<svg><g style="fill:red"><image href="//media.example/a"></image></g></svg>',
    '<table><td style="border:1px">x</td>text</table>',
    '<!--comment--><div data-x="style=keep">body</div>',
    '<img src="//cdn.example/full.jpg" srcset="//cdn.example/full@2x.jpg 2x">',
    '<textarea><b>literal</b></textarea><p>after</p>',
    'a\ud800b']
   inputs=out/'body-prepare-inputs.txt'
   inputs.write_text(''.join(base64.b64encode(value.encode('utf-16le',errors='surrogatepass')).decode()+'\n' for value in body_cases),encoding='ascii')
   run([java/'java.exe','-Xmx128m','-XX:ActiveProcessorCount=1','-cp',str(classes)+os.pathsep+cp,'ReaderBodyPrepareReference',inputs],'jvm-body-prepare')
   run(['node','--max-old-space-size=128',base/'body-prepare-parity.mjs',generated/'WordPressReaderBody.mjs',inputs,out/'jvm-body-prepare.log',out/'body-prepare-parity.json'],'js-body-prepare')
   prepared=json.loads((out/'body-prepare-parity.json').read_text(encoding='utf-8'))
   assert prepared['passed'];report['originalJavaPreparedBodyCases']=prepared['cases']
   run([java/'java.exe','-Xmx128m','-XX:ActiveProcessorCount=1','-cp',str(classes)+os.pathsep+cp,'ReaderBodyPrepareReference',inputs,'decode'],'jvm-html4-decode')
   run(['node','--max-old-space-size=128',base/'body-prepare-parity.mjs',generated/'WordPressReaderBody.mjs',inputs,out/'jvm-html4-decode.log',out/'html4-decode-parity.json','decode'],'js-html4-decode')
   decoded=json.loads((out/'html4-decode-parity.json').read_text(encoding='utf-8'))
   assert decoded['passed'];report['originalJavaHtml4DecodeCases']=decoded['cases']
   report['runtimeBytes']=artifact.stat().st_size
   report['runtimeSha256']=hashlib.sha256(artifact.read_bytes()).hexdigest()
   report['sourcesUnchanged']=all(hashlib.sha256(Path(p).read_bytes()).hexdigest()==digest for p,digest in report['sourceHashes'].items())
   assert report['sourcesUnchanged'] and report['resources']
   report['singleCpuObserved']=all(len(r['affinity'])==1 for r in report['resources'])
   report['peakObservedChildMiB']=max(r['rssMiB'] for r in report['resources'])
   assert report['singleCpuObserved']
   report['passed']=True
except BaseException as error:
 report['error']=str(error)
 raise
finally:
 save()
 print(json.dumps({key:report.get(key) for key in ('passed','buildStarted','resourceDeferred','runtimeBytes','peakObservedChildMiB','error')}))
