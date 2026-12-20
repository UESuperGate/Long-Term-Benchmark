"""Load the real pinned Matrix SDK on OHOS and check its Android binding ABI."""
from __future__ import annotations
import argparse, hashlib, json, re, subprocess, sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]; sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX, flock, lock_path
from ltb_paths import hdc_bin
p=argparse.ArgumentParser(); p.add_argument('--build-report',type=Path,required=True); p.add_argument('--evidence',type=Path,required=True); p.add_argument('--serial',default='127.0.0.1:10178'); p.add_argument('--client-storage',action='store_true'); p.add_argument('--network-discovery',action='store_true'); p.add_argument('--https-only',action='store_true'); args=p.parse_args()
assert not (args.network_discovery or args.https_only) or args.client_storage
assert not (args.network_discovery and args.https_only)
out=args.evidence.resolve(); out.mkdir(parents=True,exist_ok=True)
build=json.loads(args.build_report.read_text()); artifact=Path(build['artifact']['path'])
assert build['exitCode']==0 and hashlib.sha256(artifact.read_bytes()).hexdigest()==build['artifact']['sha256']
sdk=Path('C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/native')
sdk_version=build['mavenSdk'].rsplit(':',1)[-1]
expected_contracts={'0.2.34':(390,5),'0.2.40':(402,6),'0.2.42':(404,6),'0.2.46':(410,6),'0.2.47':(410,6)}
# UniFFI 0.31 generated bindings no longer embed individual expected checksum values.
# Keep export completeness, module contract versions and exact source identity checks.
expected_contracts.update({'26.05.6':(0,6), '26.08.19':(0,8)})
bindings=ROOT/f'_sources/matrix-components-{sdk_version}/sdk/sdk-android/src/main/kotlin'
checks={}; symbols=set(); contracts={}
for path in bindings.rglob('*.kt'):
    source=path.read_text(encoding='utf8')
    checks.update({name:int(value) for name,value in re.findall(r'lib\.(\w+_checksum_\w+)\(\) != (\d+)\.toShort\(\)',source)})
    symbols.update(re.findall(r'\bfun ((?:uniffi_|ffi_)\w+)\(',source))
    version=re.search(r'val bindings_contract_version = (\d+)',source)
    contract=re.search(r'lib\.(\w+_uniffi_contract_version)\(\)',source)
    if version and contract: contracts[contract.group(1)]=int(version.group(1))
assert (len(checks),len(contracts))==expected_contracts[sdk_version] and len(symbols)>600
def run(values,timeout=180):
    try: result=subprocess.run([str(x) for x in values],capture_output=True,text=True,encoding='utf8',errors='replace',timeout=timeout)
    except subprocess.TimeoutExpired as error:
        partial=(error.stdout or b'')+(error.stderr or b'')
        (out/'timeout-output.txt').write_bytes(partial if isinstance(partial,bytes) else partial.encode())
        raise
    if result.returncode: raise RuntimeError(result.stdout+result.stderr)
    return result.stdout+result.stderr
report={'passed':False,'agentResult':False,'productParityClaim':False,'kind':'matrix-sdk-native-binding-abi','sdk':build,'checksums':len(checks),'symbols':len(symbols),'contracts':contracts}
try:
    exported=run([sdk/'llvm/bin/llvm-nm.exe','-D','--defined-only',artifact]); (out/'exports.txt').write_text(exported)
    exports={line.split()[-1] for line in exported.splitlines() if line.split()}
    missing=sorted(symbols-exports); report['missingSymbols']=missing; assert not missing,missing
    (out/'dynamic.txt').write_text(run([sdk/'llvm/bin/llvm-readelf.exe','-d',artifact]))
    declarations='\n'.join('CHECKSUM('+json.dumps(name)+','+str(value)+');' for name,value in sorted(checks.items()))
    declarations+='\n'+'\n'.join('CONTRACT('+json.dumps(name)+','+str(value)+');' for name,value in sorted(contracts.items()))
    source=out/'matrix-abi.c'
    source.write_text(r'''#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <dlfcn.h>
#include <pthread.h>
#include <time.h>
#include <unistd.h>
typedef struct { uint64_t capacity,len; uint8_t *data; } RustBuffer;
typedef struct { int8_t code; RustBuffer error_buf; } Status;
typedef struct { int32_t len; const uint8_t *data; } Bytes;
static void *lib;
static void *symbol(const char *name) { void *p=dlsym(lib,name); if(!p){fprintf(stderr,"missing %s: %s\n",name,dlerror());exit(2);} return p; }
static void checked(Status s,int line){if(s.code){fprintf(stderr,"Rust status %d at probe line %d: ",s.code,line);for(uint64_t i=0;i<s.error_buf.len;i++)fputc(s.error_buf.data[i]>=32?s.error_buf.data[i]:' ',stderr);fputc('\n',stderr);exit(3);}}
#define ok(s) checked(s,__LINE__)
static pthread_mutex_t mutex=PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t condition=PTHREAD_COND_INITIALIZER;
static int notified=0;static int8_t future_code=1;
static void ready(uint64_t data,int8_t code){pthread_mutex_lock(&mutex);future_code=code;notified=1;pthread_cond_signal(&condition);pthread_mutex_unlock(&mutex);}
static void await_future(uint64_t handle,const char *kind){
 char name[160];snprintf(name,sizeof(name),"ffi_matrix_sdk_ffi_rust_future_poll_%s",kind);
 void (*poll)(uint64_t,void(*)(uint64_t,int8_t),uint64_t)=symbol(name);
 for(;;){pthread_mutex_lock(&mutex);notified=0;pthread_mutex_unlock(&mutex);poll(handle,ready,0);
  pthread_mutex_lock(&mutex);struct timespec deadline;clock_gettime(CLOCK_REALTIME,&deadline);deadline.tv_sec+=60;
  while(!notified)if(pthread_cond_timedwait(&condition,&mutex,&deadline)){fprintf(stderr,"future timeout\n");exit(12);}
  int8_t code=future_code;pthread_mutex_unlock(&mutex);if(code==0)return;
 }
}
#define CHECKSUM(name,value) do { uint16_t (*f)(void)=symbol(name); if(f()!=(uint16_t)value){fprintf(stderr,"checksum %s\n",name);return 4;} }while(0)
#define CONTRACT(name,value) do { uint32_t (*f)(void)=symbol(name); if(f()!=value){fprintf(stderr,"contract %s\n",name);return 5;} }while(0)
int main(int argc,char **argv){
 alarm(120);
 setbuf(stdout,NULL);setbuf(stderr,NULL);
 if(argc!=3 && argc!=5)return 1; lib=dlopen(argv[1],RTLD_NOW|RTLD_LOCAL);if(!lib){fprintf(stderr,"dlopen: %s\n",dlerror());return 6;}
''' + declarations + r'''
 Status status={0};
 RustBuffer (*version)(Status*)=symbol("uniffi_matrix_sdk_ffi_fn_func_sdk_git_sha");
 void (*free_buffer)(RustBuffer,Status*)=symbol("ffi_matrix_sdk_ffi_rustbuffer_free");
 RustBuffer sha=version(&status);ok(status);
 if(sha.len!=strlen(argv[2]) || memcmp(sha.data,argv[2],sha.len)){fprintf(stderr,"source identity mismatch: %.*s\n",(int)sha.len,sha.data);return 7;}
 free_buffer(sha,&status);ok(status);
 void *(*builder)(Status*)=symbol("uniffi_matrix_sdk_ffi_fn_constructor_clientbuilder_new");
 void (*free_builder)(void*,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_free_clientbuilder");
 for(int i=0;i<100;i++){void *value=builder(&status);ok(status);if(!value)return 8;free_builder(value,&status);ok(status);}
 RustBuffer (*from_bytes)(Bytes,Status*)=symbol("ffi_matrix_sdk_ffi_rustbuffer_from_bytes");
 void *(*media)(RustBuffer,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_constructor_mediasource_from_json");
 RustBuffer (*url)(void*,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_method_mediasource_url");
 void *(*clone_media)(void*,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_clone_mediasource");
 void (*free_media)(void*,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_free_mediasource");
 const char *json="{\"url\":\"mxc://example.org/real-sdk-abi\"}";
 RustBuffer input=from_bytes((Bytes){strlen(json),(const uint8_t*)json},&status);ok(status);
 void *object=media(input,&status);ok(status);if(!object)return 9;
 void *copy=clone_media(object,&status);ok(status);
 RustBuffer output=url(copy,&status);ok(status);
 const char *expected="mxc://example.org/real-sdk-abi";
 if(output.len!=strlen(expected) || memcmp(output.data,expected,output.len))return 10;
 free_buffer(output,&status);ok(status);free_media(object,&status);ok(status);
 const char *bad="invalid-json"; input=from_bytes((Bytes){strlen(bad),(const uint8_t*)bad},&status);ok(status);
 object=media(input,&status);if(status.code!=1 || object)return 11;
 RustBuffer error=status.error_buf; status=(Status){0};free_buffer(error,&status);ok(status);
 if(argc==5){
  void *(*with_url)(void*,RustBuffer,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_homeserver_url");
#if defined(LTB_MATRIX_SDK_0240)
  void *(*with_paths)(void*,RustBuffer,RustBuffer,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_session_paths");
#else
  void *(*with_path)(void*,RustBuffer,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_session_path");
#endif
  uint64_t (*build)(void*)=symbol("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_build");
  void *(*complete)(uint64_t,Status*)=symbol("ffi_matrix_sdk_ffi_rust_future_complete_pointer");
  void (*free_future)(uint64_t)=symbol("ffi_matrix_sdk_ffi_rust_future_free_pointer");
  void (*free_client)(void*,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_free_client");
  void *(*clone_client)(void*,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_clone_client");
  uint64_t (*login_details)(void*)=symbol("uniffi_matrix_sdk_ffi_fn_method_client_homeserver_login_details");
  void (*free_details)(void*,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_free_homeserverlogindetails");
  void *(*clone_details)(void*,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_clone_homeserverlogindetails");
  int8_t (*password_login)(void*,Status*)=symbol("uniffi_matrix_sdk_ffi_fn_method_homeserverlogindetails_supports_password_login");
  for(int i=0;i<2;i++){
   printf("client build %d: start\n",i);
   void *b=builder(&status);ok(status);const char *server="https://matrix.org";
   RustBuffer address=from_bytes((Bytes){strlen(server),(const uint8_t*)server},&status);ok(status);b=with_url(b,address,&status);ok(status);
   RustBuffer path=from_bytes((Bytes){strlen(argv[3]),(const uint8_t*)argv[3]},&status);ok(status);
#if defined(LTB_MATRIX_SDK_0240)
   RustBuffer cache=from_bytes((Bytes){strlen(argv[3]),(const uint8_t*)argv[3]},&status);ok(status);b=with_paths(b,path,cache,&status);ok(status);
#else
   b=with_path(b,path,&status);ok(status);
#endif
   uint64_t f=build(b);puts("client build future created");await_future(f,"pointer");puts("client build future ready");void *client=complete(f,&status);ok(status);free_future(f);if(!client)return 13;
   if(i==0 && argv[4][0]=='1'){puts("login discovery: start");void *copy=clone_client(client,&status);ok(status);f=login_details(copy);await_future(f,"pointer");void *details=complete(f,&status);ok(status);free_future(f);if(!details)return 14;copy=clone_details(details,&status);ok(status);int8_t supported=password_login(copy,&status);ok(status);free_details(details,&status);ok(status);if(!supported)return 15;puts("login discovery: done password=true");}
   if(i==0 && argv[4][0]=='2'){
    uint64_t (*get_url)(void*,RustBuffer)=symbol("uniffi_matrix_sdk_ffi_fn_method_client_get_url");
    RustBuffer (*complete_buffer)(uint64_t,Status*)=symbol("ffi_matrix_sdk_ffi_rust_future_complete_rust_buffer");
    void (*free_buffer_future)(uint64_t)=symbol("ffi_matrix_sdk_ffi_rust_future_free_rust_buffer");
    const char *endpoint="https://matrix.org/_matrix/client/v3/login";
    RustBuffer address=from_bytes((Bytes){strlen(endpoint),(const uint8_t*)endpoint},&status);ok(status);
    puts("direct HTTPS: start");void *copy=clone_client(client,&status);ok(status);f=get_url(copy,address);await_future(f,"rust_buffer");
    RustBuffer body=complete_buffer(f,&status);ok(status);free_buffer_future(f);
    if(body.len<4){fprintf(stderr,"truncated UniFFI byte sequence\n");return 17;}
    uint32_t count=((uint32_t)body.data[0]<<24)|((uint32_t)body.data[1]<<16)|((uint32_t)body.data[2]<<8)|body.data[3];
    if(count!=body.len-4){fprintf(stderr,"invalid UniFFI byte sequence length\n");return 18;}
    char *text=calloc(count+1,1);memcpy(text,body.data+4,count);int supported=strstr(text,"m.login.password")!=NULL;
    free(text);free_buffer(body,&status);ok(status);if(!supported)return 16;puts("direct HTTPS: PASS verified certificate and login flow response");
   }
   free_client(client,&status);ok(status);
  }
  puts("matrix-sdk-client-storage: PASS sqlite-open-reopen async-runtime");
 }
 puts("matrix-sdk-native-abi: PASS checksums contracts source client-builder media-roundtrip error-path");
 dlclose(lib);return 0;
}
''',encoding='utf8')
    binary=out/'matrix-abi'; target=build['target'].replace('-unknown','')
    if sdk_version.startswith('26.'):
        probe = source.read_text()
        probe = probe.replace('static void *lib;', '''typedef uint64_t Handle;
#define OBJECT_FUTURE_KIND "u64"
static void *lib;''')
        probe = probe.replace('void *(*', 'Handle (*').replace('(void*,', '(Handle,').replace('(void*)', '(Handle)')
        for variable in ['value','object','b','client','copy','details']:
            probe = probe.replace('void *'+variable+'=', 'Handle '+variable+'=')
        probe = probe.replace('"ffi_matrix_sdk_ffi_rust_future_complete_pointer"', '"ffi_matrix_sdk_ffi_rust_future_complete_" OBJECT_FUTURE_KIND')
        probe = probe.replace('"ffi_matrix_sdk_ffi_rust_future_free_pointer"', '"ffi_matrix_sdk_ffi_rust_future_free_" OBJECT_FUTURE_KIND')
        probe = probe.replace('await_future(f,"pointer")', 'await_future(f,OBJECT_FUTURE_KIND)')
        source.write_text(probe)
    defines=['-DLTB_MATRIX_SDK_0240'] if sdk_version!='0.2.34' else []
    (out/'compile.log').write_text(run([sdk/'llvm/bin/clang.exe','--target='+target,'--sysroot='+str(sdk/'sysroot'),*defines,source,'-ldl','-pthread','-o',binary]))
    hdc=hdc_bin()
    def device(*values): return run([hdc,'-t',args.serial,*values])
    with lock_path('ltb-arkts-device-'+hashlib.sha256(args.serial.encode()).hexdigest()[:16]).open('a+') as lock:
        flock(lock,LOCK_EX); assert device('shell','uname','-m').strip()==build['target'].split('-')[0]
        remote='/data/local/tmp/ltb-matrix-sdk-abi'
        storage='/data/local/tmp/ltb-matrix-store-'+hashlib.sha256(str(out).encode()).hexdigest()[:12]
        assert storage.startswith('/data/local/tmp/ltb-matrix-store-') and re.fullmatch(r'[a-f0-9]{12}',storage.rsplit('-',1)[1])
        owns_storage=False
        try:
            device('file','send',artifact,remote+'.so');device('file','send',binary,remote);device('shell','chmod','700',remote)
            if args.client_storage:
                assert 'exists' not in device('shell','if test -e '+storage+'; then echo exists; fi')
                owns_storage=True
            values=[remote,remote+'.so',build['sourceCommit']]+([storage,'2' if args.https_only else '1' if args.network_discovery else '0'] if args.client_storage else [])
            output=device('shell',*values);(out/'execution.txt').write_text(output)
            assert 'matrix-sdk-native-abi: PASS' in output,output
            if args.client_storage:
                assert 'matrix-sdk-client-storage: PASS' in output,output
                report['storageFiles']=device('shell','ls','-la',storage)
                assert '.sqlite' in report['storageFiles'] or '.db' in report['storageFiles'], report['storageFiles']
                report['networkDiscovery']=args.network_discovery
                report['directHttps']=args.https_only
            report['passed']=True; report['execution']=output
        finally:
            device('shell','rm','-f',remote,remote+'.so')
            if owns_storage: device('shell','rm','-r',storage)
except Exception as error:
    report['error']=str(error); raise
finally: (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print(json.dumps(report))
