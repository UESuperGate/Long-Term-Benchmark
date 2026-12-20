"""Package the same native SDK probe in an INTERNET-permitted OHOS app.

Diagnostic application only; it is never an accepted-task client or agent result.
"""
from pathlib import Path
import argparse, hashlib, json, os, shutil, subprocess
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--build-report',type=Path,required=True);p.add_argument('--probe',type=Path,required=True);p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--bundle',default='org.matrix.sdk.ohos.audit');args=p.parse_args();assert args.bundle.startswith('org.matrix.sdk.ohos.audit') and all(c.isalnum() or c=='.' for c in args.bundle)
target=args.project.resolve();assert target.is_relative_to(ROOT/'_sources') and not target.exists()
out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=True)
record=json.loads(args.build_report.read_text());library=Path(record['artifact']['path']);assert hashlib.sha256(library.read_bytes()).hexdigest()==record['artifact']['sha256']
template=ROOT/'clients/wikipedia-android/harmony';target.mkdir(parents=True)
for relative in ['build-profile.json5','hvigorfile.ts','hvigor/hvigor-config.json5','oh-package.json5','entry/build-profile.json5','entry/hvigorfile.ts','entry/oh-package.json5']:
    dest=target/relative;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(template/relative,dest)
for relative in ['AppScope','entry/src/main/resources']:
    shutil.copytree(template/relative,target/relative)
app=json.loads((target/'AppScope/app.json5').read_text());app['app'].update(bundleName=args.bundle,versionCode=1,versionName='0.2.34-audit');(target/'AppScope/app.json5').write_text(json.dumps(app,indent=2))
for path in [target/'AppScope/resources/base/element/string.json',target/'entry/src/main/resources/base/element/string.json']:
    if path.exists():
        data=json.loads(path.read_text())
        for item in data['string']:
            if item['name'] in ['app_name','module_desc','ability_desc']:item['value']='Matrix SDK native validation'
        path.write_text(json.dumps(data,indent=2))
module=json.loads((template/'entry/src/main/module.json5').read_text());module['module'].pop('extensionAbilities',None);module['module']['requestPermissions']=[{'name':'ohos.permission.INTERNET'}];(target/'entry/src/main/module.json5').write_text(json.dumps(module,indent=2))
def write(relative,text):
    path=target/relative;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text,encoding='utf8')
write('entry/src/main/ets/entryability/EntryAbility.ets', '''import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
export default class EntryAbility extends UIAbility { onWindowStageCreate(stage:window.WindowStage):void { stage.loadContent('pages/Index'); } }
''')
write('entry/src/main/ets/pages/Index.ets', '''import common from '@ohos.app.ability.common';
import audit from 'libmatrixaudit.so';
@Entry @Component struct Index {
 @State result:string='Ready'; @State running:boolean=false;
 private async run(mode:string):Promise<void> {
  if(this.running)return;this.running=true;this.result='Running native SDK validation';
  try { this.result=await audit.run((getContext(this) as common.UIAbilityContext).filesDir,mode); }
  catch(error){this.result='FAIL '+String(error);} finally{this.running=false;}
 }
 build(){Column({space:16}){
  Text('Matrix SDK 0.2.34 native validation').fontSize(24)
  Text('Diagnostic application; no account sign-in or message sending.').fontSize(16)
  Button('Verify HTTPS and storage').id('matrix-https').enabled(!this.running).onClick(()=>this.run('2'))
  Button('Verify login discovery').id('matrix-discovery').enabled(!this.running).onClick(()=>this.run('1'))
  Scroll(){Text(this.result).id('matrix-result').width('100%')}.layoutWeight(1)
 }.padding(16).width('100%').height('100%')}
}
''')
types='entry/src/main/cpp/types/libmatrixaudit'
write(types+'/index.d.ts','declare const audit: { run(directory:string, mode:string):Promise<string> }; export default audit;\n')
write(types+'/oh-package.json5',json.dumps({'name':'libmatrixaudit.so','version':'1.0.0','types':'./index.d.ts'}))
package=json.loads((target/'entry/oh-package.json5').read_text());package['dependencies']={'libmatrixaudit.so':'file:./src/main/cpp/types/libmatrixaudit'};(target/'entry/oh-package.json5').write_text(json.dumps(package,indent=2))
probe=args.probe.read_text();probe=probe.replace('int main(int argc,char **argv){','static int probe_body(int argc,char **argv){').replace('dlclose(lib);return 0;','return 0;')
probe=probe.replace('static void *lib;', '''#include <setjmp.h>
static jmp_buf panic_return; static int last_error;
static void probe_exit(int code){last_error=code;longjmp(panic_return,1);}
#define exit(code) probe_exit(code)
static void *lib;''')
probe+='\nint matrix_audit_run(int argc,char **argv){if(setjmp(panic_return))return last_error;return probe_body(argc,argv);}\n'
write('entry/src/main/cpp/probe.c',probe)
wrapper=r'''#include <napi/native_api.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
int matrix_audit_run(int,char**);
typedef struct {napi_async_work work;napi_deferred deferred;char directory[4096];char mode[2];char *text;int code;} Work;
static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;
static void execute(napi_env env,void *data){
 Work *w=data;pthread_mutex_lock(&lock);char log[4200],store[4200];snprintf(log,sizeof(log),"%s/probe.log",w->directory);snprintf(store,sizeof(store),"%s/matrix-store",w->directory);
 int fd=open(log,O_WRONLY|O_CREAT|O_TRUNC,0600),oldout=dup(1),olderr=dup(2);dup2(fd,1);dup2(fd,2);close(fd);
 char *argv[]={"matrix-audit","libmatrix_sdk_ffi.so","SOURCE_COMMIT",store,w->mode};w->code=matrix_audit_run(5,argv);alarm(0);fflush(stdout);fflush(stderr);dup2(oldout,1);dup2(olderr,2);close(oldout);close(olderr);
 FILE *input=fopen(log,"rb");if(input){fseek(input,0,SEEK_END);long n=ftell(input);rewind(input);if(n>=0&&n<1048576){w->text=calloc(n+1,1);fread(w->text,1,n,input);}fclose(input);}
 pthread_mutex_unlock(&lock);
}
static void complete(napi_env env,napi_status status,void *data){
 Work *w=data;napi_value result;napi_create_string_utf8(env,w->text?w->text:"No native output",NAPI_AUTO_LENGTH,&result);
 if(w->code||status!=napi_ok)napi_reject_deferred(env,w->deferred,result);else napi_resolve_deferred(env,w->deferred,result);
 napi_delete_async_work(env,w->work);free(w->text);free(w);
}
static napi_value run(napi_env env,napi_callback_info info){
 size_t count=2;napi_value values[2];napi_get_cb_info(env,info,&count,values,NULL,NULL);if(count!=2){napi_throw_type_error(env,NULL,"Expected directory and mode");return NULL;}
 Work *w=calloc(1,sizeof(Work));size_t n;
 if(napi_get_value_string_utf8(env,values[0],w->directory,sizeof(w->directory),&n)!=napi_ok||n>=sizeof(w->directory)-1||napi_get_value_string_utf8(env,values[1],w->mode,sizeof(w->mode),&n)!=napi_ok){free(w);napi_throw_type_error(env,NULL,"Invalid arguments");return NULL;}
 napi_value promise,name;napi_create_promise(env,&w->deferred,&promise);napi_create_string_utf8(env,"Matrix native validation",NAPI_AUTO_LENGTH,&name);
 napi_create_async_work(env,NULL,name,execute,complete,w,&w->work);napi_queue_async_work(env,w->work);return promise;
}
static napi_value init(napi_env env,napi_value exports){napi_property_descriptor methods[]={{"run",NULL,run,NULL,NULL,NULL,napi_default,NULL}};napi_define_properties(env,exports,1,methods);return exports;}
static napi_module module={.nm_version=1,.nm_flags=0,.nm_filename=NULL,.nm_register_func=init,.nm_modname="matrixaudit",.nm_priv=NULL,.reserved={0}};
__attribute__((constructor)) static void register_module(void){napi_module_register(&module);}
'''.replace('SOURCE_COMMIT',record['sourceCommit'])
write('entry/src/main/cpp/bridge.c',wrapper)
sdk=Path(os.environ.get('OHOS_NATIVE_SDK') or 'D:/Envs/Huawei/Sdk/default/openharmony/native');arch=record['target'].split('-')[0];triple=arch+'-linux-ohos'
libs=target/'entry/libs'/('arm64-v8a' if arch=='aarch64' else arch);libs.mkdir(parents=True)
shutil.copy2(library,libs/library.name)
defines=['-DLTB_MATRIX_SDK_0240'] if record['mavenSdk'].rsplit(':',1)[-1]!='0.2.34' else []
cmd=[str(sdk/'llvm/bin/clang.exe'),'--target='+triple,'--sysroot='+str(sdk/'sysroot'),'-std=c11','-D_GNU_SOURCE',*defines,'-fPIC','-shared',str(target/'entry/src/main/cpp/probe.c'),str(target/'entry/src/main/cpp/bridge.c'),'-lace_napi.z','-ldl','-pthread','-o',str(libs/'libmatrixaudit.so')]
result=subprocess.run(cmd,capture_output=True,text=True,encoding='utf8',errors='replace');(out/'native-build.log').write_text(result.stdout+result.stderr);assert result.returncode==0,result.stdout+result.stderr
title=target/'entry/src/main/ets/pages/Index.ets'
title.write_text(title.read_text().replace('Matrix SDK 0.2.34 native validation','Matrix SDK '+record['mavenSdk'].rsplit(':',1)[-1]+' native validation'))
report={'bundle':args.bundle,'kind':'diagnostic-native-sdk-app','productParityClaim':False,'agentResult':False,'project':str(target),'sdk':record,'nativeBridgeSha256':hashlib.sha256((libs/'libmatrixaudit.so').read_bytes()).hexdigest()}
(out/'prepare.json').write_text(json.dumps(report,indent=2));print(json.dumps(report))
