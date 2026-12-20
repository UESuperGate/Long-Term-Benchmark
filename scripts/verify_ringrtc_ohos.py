"""Run the actual RingRTC/OHAudio factory on OHOS, separately from call parity."""
from pathlib import Path
import argparse, hashlib, json, os, shlex, shutil, subprocess
from ltb_paths import hdc_bin
from ltb_filelock import lock_path, flock, LOCK_EX
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');a=p.parse_args()
out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
build=json.loads(a.build_report.read_text());assert build['passed'];artifact=Path(build['artifact']['path']);assert hashlib.sha256(artifact.read_bytes()).hexdigest()==build['artifact']['sha256']
sdk=Path(os.environ.get('OHOS_NATIVE_SDK') or 'D:/Envs/Huawei/Sdk/default/openharmony/native')
def run(args):
 r=subprocess.run([str(v) for v in args],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=120)
 if r.returncode or '[Fail]' in r.stdout:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout+r.stderr
report={'passed':False,'agentResult':False,'fullClientParity':False,'kind':'ringrtc-native-factory','buildArtifact':build['artifact'],'sourceCommit':build['sourceCommit'],'scope':'shell-process factory, native devices, ownership lifecycle; no call, microphone capture or application permission claim'}
try:
 shutil.copyfile(ROOT/'ports/ringrtc-ohos/factory.h',out/'factory.h')
 source=out/'factory-check.c';source.write_text(r'''#include <stdio.h>
#include <dlfcn.h>
#include <string.h>
#include "factory.h"
#define LOAD(n) __typeof__(&n) f_##n=(__typeof__(&n))dlsym(lib,#n);if(!f_##n){fprintf(stderr,"missing %s\n",#n);return 2;}
int main(int argc,char **argv){if(argc!=2)return 1;void *lib=dlopen(argv[1],RTLD_NOW|RTLD_LOCAL);if(!lib){fprintf(stderr,"%s\n",dlerror());return 2;}
LOAD(ringrtc_ohos_factory_create);LOAD(ringrtc_ohos_factory_devices);LOAD(ringrtc_ohos_factory_destroy);LOAD(ringrtc_ohos_string_free);
for(int i=0;i<3;i++){char *text=NULL;RingRtcOhosFactory *f=f_ringrtc_ohos_factory_create(&text);if(!f){fprintf(stderr,"create: %s\n",text?text:"unknown");f_ringrtc_ohos_string_free(text);return 3;}
int code=f_ringrtc_ohos_factory_devices(f,&text);if(code||!text||!strstr(text,"ohaudio")){fprintf(stderr,"devices: %s\n",text?text:"unknown");f_ringrtc_ohos_string_free(text);f_ringrtc_ohos_factory_destroy(f);return 4;}
printf("devices: %s\n",text);f_ringrtc_ohos_string_free(text);f_ringrtc_ohos_factory_destroy(f);}
puts("ringrtc-native-factory: PASS");return 0;}
''',encoding='utf8')
 binary=out/'factory-check';(out/'compile.log').write_text(run([sdk/'llvm/bin/clang.exe','--target='+build['target'].replace('-unknown',''),'--sysroot='+str(sdk/'sysroot'),source,'-ldl','-pthread','-o',binary]))
 (out/'dynamic.txt').write_text(run([sdk/'llvm/bin/llvm-readelf.exe','-d',artifact]))
 def device(*args):
  values=['shell',' '.join(shlex.quote(str(v)) for v in args[1:])] if args[0]=='shell' else args
  return run([hdc_bin(),'-t',a.serial,*values])
 with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
  flock(lock,LOCK_EX);assert device('shell','uname','-m').strip()==build['target'].split('-')[0]
  remote='/data/local/tmp/ltb-ringrtc-'+hashlib.sha256(str(out).encode()).hexdigest()[:12]
  assert device('shell','sh','-c',f'test ! -e {remote} && test ! -e {remote}.so && echo unused').strip()=='unused'
  try:
   device('file','send',artifact,remote+'.so');device('file','send',binary,remote);device('shell','chmod','700',remote)
   result=device('shell',remote,remote+'.so');(out/'execution.txt').write_text(result);assert 'ringrtc-native-factory: PASS' in result,result
   report.update(passed=True,execution=result)
  finally:
   errors=[]
   for path in [remote,remote+'.so']:
    try:device('shell','rm','-f',path)
    except Exception as error:errors.append(str(error))
   try:
    report['remoteArtifactsAbsent']=device('shell','sh','-c',f'test ! -e {remote} && test ! -e {remote}.so && echo absent').strip()=='absent'
   except Exception as error:errors.append(str(error));report['remoteArtifactsAbsent']=False
   report['cleanupErrors']=errors
   if errors or not report['remoteArtifactsAbsent']:
    report['passed']=False
    raise RuntimeError('Owned native probe cleanup failed')
except Exception as error:report['error']=str(error);raise
finally:(out/'report.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
