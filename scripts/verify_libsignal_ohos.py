"""Verify the complete pinned libsignal FFI on the actual OHOS runtime."""
from pathlib import Path
import argparse,hashlib,json,re,subprocess,sys,shutil,os
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'scripts'))
from ltb_paths import hdc_bin
from ltb_filelock import lock_path,flock,LOCK_EX
p=argparse.ArgumentParser();p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--serial',default='127.0.0.1:10178');a=p.parse_args()
out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
build=json.loads(a.build_report.read_text());assert build['passed'];artifact=Path(build['artifact']['path']);assert hashlib.sha256(artifact.read_bytes()).hexdigest()==build['artifact']['sha256']
sdk=Path(os.environ.get('OHOS_NATIVE_SDK') or 'D:/Envs/Huawei/Sdk/default/openharmony/native')
source_names={'v0.69.1':'libsignal-v0691','v0.102.2':'libsignal-v01022','v0.103.0':'libsignal-v01030'}
source=ROOT/'_sources'/source_names[build['sourceTag']]
assert subprocess.check_output(['git','-C',str(source),'rev-parse',build['sourceTag']+'^{commit}'],text=True).strip()==build['sourceCommit']
header=source/'swift/Sources/SignalFfi/signal_ffi.h';shutil.copy2(header,out/header.name)
def run(values,timeout=180):
 r=subprocess.run([str(v) for v in values],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
 if r.returncode:raise RuntimeError(r.stdout+r.stderr)
 return r.stdout+r.stderr
report={'passed':False,'agentResult':False,'fullClientParity':False,'kind':'libsignal-native-ffi','buildArtifact':build['artifact'],'sourceCommit':build['sourceCommit'],'headerSha256':hashlib.sha256(header.read_bytes()).hexdigest(),'vectorSource':'https://www.rfc-editor.org/rfc/rfc7748.html#section-6.1'}
try:
 exports=run([sdk/'llvm/bin/llvm-nm.exe','-D','--defined-only',artifact]);(out/'exports.txt').write_text(exports);symbols=set(re.findall(r'^.*\b(signal_\w+)\(',header.read_text(),re.M));actual={line.split()[-1] for line in exports.splitlines() if line.split()};report['symbols']=len(symbols);report['missingSymbols']=sorted(symbols-actual);assert not report['missingSymbols'],report['missingSymbols']
 (out/'dynamic.txt').write_text(run([sdk/'llvm/bin/llvm-readelf.exe','-d',artifact]))
 source=out/'libsignal-check.c';source.write_text(r'''#include <stdio.h>
#include <string.h>
#include <dlfcn.h>
#include "signal_ffi.h"
#define LOAD(n) __typeof__(&n) f_##n=(__typeof__(&n))dlsym(lib,#n);if(!f_##n){fprintf(stderr,"missing %s\n",#n);return 2;}
#define OK(call) do{SignalFfiError *error=(call);if(error){const char *message=NULL;f_signal_error_get_message(error,&message);fprintf(stderr,"%s\n",message?message:"ffi error");if(message)f_signal_free_string(message);f_signal_error_free(error);return 3;}}while(0)
#define CHECK(value) do{if(!(value)){fprintf(stderr,"check failed at %d\n",__LINE__);return 4;}}while(0)
static size_t hex(const char *text,unsigned char *out){size_t n=strlen(text)/2;for(size_t i=0;i<n;i++){unsigned value;sscanf(text+2*i,"%2x",&value);out[i]=(unsigned char)value;}return n;}
int main(int argc,char **argv){CHECK(argc==2);void *lib=dlopen(argv[1],RTLD_NOW|RTLD_LOCAL);if(!lib){fprintf(stderr,"%s\n",dlerror());return 1;}
LOAD(signal_error_get_message);LOAD(signal_error_free);LOAD(signal_free_string);LOAD(signal_free_buffer);
LOAD(signal_privatekey_deserialize);LOAD(signal_privatekey_generate);LOAD(signal_privatekey_get_public_key);LOAD(signal_privatekey_destroy);LOAD(signal_privatekey_sign);LOAD(signal_privatekey_agree);
LOAD(signal_publickey_serialize);LOAD(signal_publickey_deserialize);LOAD(signal_publickey_verify);LOAD(signal_publickey_destroy);
unsigned char alice[32],expected[33],bob[33],secret[32];hex("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a",alice);
expected[0]=5;hex("8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a",expected+1);bob[0]=5;hex("de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f",bob+1);hex("4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742",secret);
SignalMutPointerPrivateKey private_key={0};SignalMutPointerPublicKey public_key={0},bob_key={0};SignalOwnedBuffer serialized={0},shared={0};
OK(f_signal_privatekey_deserialize(&private_key,(SignalBorrowedBuffer){alice,32}));OK(f_signal_privatekey_get_public_key(&public_key,(SignalConstPointerPrivateKey){private_key.raw}));OK(f_signal_publickey_serialize(&serialized,(SignalConstPointerPublicKey){public_key.raw}));CHECK(serialized.length==33 && memcmp(serialized.base,expected,33)==0);f_signal_free_buffer(serialized.base,serialized.length);
OK(f_signal_publickey_deserialize(&bob_key,(SignalBorrowedBuffer){bob,33}));OK(f_signal_privatekey_agree(&shared,(SignalConstPointerPrivateKey){private_key.raw},(SignalConstPointerPublicKey){bob_key.raw}));CHECK(shared.length==32 && memcmp(shared.base,secret,32)==0);f_signal_free_buffer(shared.base,shared.length);
unsigned char message[]={1,2,3,4};SignalOwnedBuffer signature={0};bool valid=false;
OK(f_signal_privatekey_sign(&signature,(SignalConstPointerPrivateKey){private_key.raw},(SignalBorrowedBuffer){message,4}));CHECK(signature.length==64);OK(f_signal_publickey_verify(&valid,(SignalConstPointerPublicKey){public_key.raw},(SignalBorrowedBuffer){message,4},(SignalBorrowedBuffer){signature.base,signature.length}));CHECK(valid);message[0]^=1;OK(f_signal_publickey_verify(&valid,(SignalConstPointerPublicKey){public_key.raw},(SignalBorrowedBuffer){message,4},(SignalBorrowedBuffer){signature.base,signature.length}));CHECK(!valid);f_signal_free_buffer(signature.base,signature.length);
OK(f_signal_publickey_destroy(public_key));OK(f_signal_publickey_destroy(bob_key));OK(f_signal_privatekey_destroy(private_key));
SignalFfiError *invalid=f_signal_privatekey_deserialize(&private_key,(SignalBorrowedBuffer){alice,1});CHECK(invalid!=NULL);f_signal_error_free(invalid);
unsigned char previous[33]={0};for(int i=0;i<100;i++){OK(f_signal_privatekey_generate(&private_key));OK(f_signal_privatekey_get_public_key(&public_key,(SignalConstPointerPrivateKey){private_key.raw}));OK(f_signal_publickey_serialize(&serialized,(SignalConstPointerPublicKey){public_key.raw}));CHECK(serialized.length==33 && memcmp(previous,serialized.base,33)!=0);memcpy(previous,serialized.base,33);f_signal_free_buffer(serialized.base,serialized.length);OK(f_signal_publickey_destroy(public_key));OK(f_signal_privatekey_destroy(private_key));}
puts("libsignal-native: PASS RFC7748 public-key shared-secret signature tamper-rejection invalid-input 100-random-key-lifecycles");dlclose(lib);return 0;}
''',encoding='utf8')
 if build['sourceTag'] != 'v0.69.1':
  text=source.read_text()
  marker='const char *message=NULL;f_signal_error_get_message(error,&message);'
  assert marker in text
  text=text.replace(marker,'SignalCStringPtr message=NULL;f_signal_error_get_message(&message,error);')
  text=text.replace('message?message:"ffi error"','message?(const char*)message:"ffi error"')
  source.write_text(text,encoding='utf8')
 binary=out/'libsignal-check';(out/'compile.log').write_text(run([sdk/'llvm/bin/clang.exe','--target='+build['target'].replace('-unknown',''),'--sysroot='+str(sdk/'sysroot'),source,'-ldl','-pthread','-o',binary]))
 def device(*args):return run([hdc_bin(),'-t',a.serial,*args])
 with lock_path('ltb-arkts-device-'+hashlib.sha256(a.serial.encode()).hexdigest()[:16]).open('a+') as lock:
  flock(lock,LOCK_EX);assert device('shell','uname','-m').strip()==build['target'].split('-')[0];remote='/data/local/tmp/ltb-libsignal-'+hashlib.sha256(str(out).encode()).hexdigest()[:12]
  try:
   device('file','send',artifact,remote+'.so');device('file','send',binary,remote);device('shell','chmod','700',remote)
   result=device('shell',remote,remote+'.so');(out/'execution.txt').write_text(result);assert 'libsignal-native: PASS' in result,result;report['execution']=result;report['passed']=True
  finally:
   # These two exact paths belong to this probe, not an installed app.
   device('shell','rm','-f',remote,remote+'.so');report['deviceFixturesCleaned']=True
except Exception as error:report['error']=str(error);raise
finally:(out/'report.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
