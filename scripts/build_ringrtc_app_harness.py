"""Actual application-process RingRTC/OHAudio factory diagnostics; no account/call."""
from pathlib import Path
import argparse,hashlib,json,os,shutil,subprocess,sys
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--build-report',type=Path,required=True);p.add_argument('--project',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--playback',action='store_true');p.add_argument('--capture',action='store_true');p.add_argument('--offer',action='store_true');p.add_argument('--video',action='store_true');p.add_argument('--ice',action='store_true');p.add_argument('--prepare-only',action='store_true',help='Prepare and link the native bridge without starting the HAP SDK');a=p.parse_args()
assert not a.capture or a.playback
assert not ((a.offer or a.video or a.ice) and a.playback)
assert not (a.ice and (a.offer or a.video))
if a.video:a.offer=True
target=a.project.resolve();assert target.is_relative_to(ROOT/'_sources') and not target.exists()
out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
record=json.loads(a.build_report.read_text());assert record['passed'];library=Path(record['artifact']['path'])
with library.open('rb') as stream:assert hashlib.file_digest(stream,'sha256').hexdigest()==record['artifact']['sha256']
version=record['sourceTag'].removeprefix('v');assert version in ('2.50.3','2.72.0')
shutil.copyfile(__file__,out/'executed-script.py')
template=ROOT/'clients/wikipedia-android/harmony';target.mkdir()
for relative in ['build-profile.json5','hvigorfile.ts','hvigor/hvigor-config.json5','oh-package.json5','entry/build-profile.json5','entry/hvigorfile.ts','entry/oh-package.json5']:
 dest=target/relative;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(template/relative,dest)
for relative in ['AppScope','entry/src/main/resources']:shutil.copytree(template/relative,target/relative)
def write(relative,text):
 path=target/relative;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(text,encoding='utf8')
config=json.loads((target/'hvigor/hvigor-config.json5').read_text());config['nodeOptions']={'maxOldSpaceSize':768,'maxSemiSpaceSize':16};config['execution']={'parallel':False,'daemon':False};write('hvigor/hvigor-config.json5',json.dumps(config,indent=2))
app=json.loads((target/'AppScope/app.json5').read_text());app['app'].update(bundleName='org.signal.ringrtc.ohos.audit',versionCode=1,versionName=version+'-audit');write('AppScope/app.json5',json.dumps(app,indent=2))
module=json.loads((template/'entry/src/main/module.json5').read_text());module['module'].pop('extensionAbilities',None);module['module']['requestPermissions']=[{'name':'ohos.permission.INTERNET'}];write('entry/src/main/module.json5',json.dumps(module,indent=2))
for relative in ['AppScope/resources/base/element/string.json','entry/src/main/resources/base/element/string.json']:
 data=json.loads((target/relative).read_text())
 for item in data['string']:
  if item['name'] in ['app_name','module_desc','ability_desc']:item['value']='RingRTC native validation'
 write(relative,json.dumps(data,indent=2))
write('entry/src/main/ets/entryability/EntryAbility.ets',"import UIAbility from '@ohos.app.ability.UIAbility';\nimport window from '@ohos.window';\nexport default class EntryAbility extends UIAbility {onWindowStageCreate(stage:window.WindowStage):void{stage.loadContent('pages/Index');}}\n")
write('entry/src/main/ets/pages/Index.ets','''import audit from 'libringrtcaudit.so';
@Entry @Component struct Index {
 @State result:string='Ready';@State running:boolean=false;
 private async run():Promise<void>{this.running=true;this.result='Running';try{this.result=await audit.run();}catch(error){this.result='FAIL '+String(error);}finally{this.running=false;}}
 build(){Column({space:16}){Text('RingRTC 2.50.3 / OHAudio').fontSize(24)
 Text('Native factory and device validation. No account, recording or call.')
 Button('Verify factory and devices').id('ringrtc-run').enabled(!this.running).onClick(()=>this.run())
 Scroll(){Text(this.result).id('ringrtc-result').width('100%')}.layoutWeight(1)
 }.padding(16).height('100%').width('100%')}
}''')
page=target/'entry/src/main/ets/pages/Index.ets';page.write_text(page.read_text().replace('RingRTC 2.50.3 / OHAudio','RingRTC '+version+' / OHAudio'))
types='entry/src/main/cpp/types/libringrtcaudit'
write(types+'/index.d.ts','declare const audit:{run():Promise<string>};export default audit;\n')
write(types+'/oh-package.json5',json.dumps({'name':'libringrtcaudit.so','version':'1.0.0','types':'./index.d.ts'}))
package=json.loads((target/'entry/oh-package.json5').read_text());package['dependencies']={'libringrtcaudit.so':'file:./src/main/cpp/types/libringrtcaudit'};write('entry/oh-package.json5',json.dumps(package,indent=2))
shutil.copyfile(ROOT/'ports/ringrtc-ohos/factory.h',target/'entry/src/main/cpp/factory.h')
write('entry/src/main/cpp/bridge.cpp',r'''#include <napi/native_api.h>
#include <string>
#include <mutex>
#include "factory.h"
struct Work{napi_async_work work;napi_deferred deferred;std::string result;bool ok=false;};
static std::mutex serial;
static void execute(napi_env,void *data){auto w=static_cast<Work*>(data);std::lock_guard<std::mutex> lock(serial);
 for(int i=0;i<3;++i){char *text=nullptr;auto f=ringrtc_ohos_factory_create(&text);
  if(!f){w->result="Factory: "+std::string(text?text:"unknown");ringrtc_ohos_string_free(text);return;}
  auto code=ringrtc_ohos_factory_devices(f,&text);std::string value=text?text:"";ringrtc_ohos_string_free(text);ringrtc_ohos_factory_destroy(f);
  if(code || value.find("ohaudio")==std::string::npos){w->result="Devices: "+value;return;}
  w->result+=value+"\n";
 }w->ok=true;w->result="PASS 3 factory/device lifecycles\n"+w->result;
}
static void complete(napi_env env,napi_status status,void *data){auto w=static_cast<Work*>(data);napi_value result;napi_create_string_utf8(env,w->result.c_str(),w->result.size(),&result);
 if(w->ok && status==napi_ok)napi_resolve_deferred(env,w->deferred,result);else napi_reject_deferred(env,w->deferred,result);
 napi_delete_async_work(env,w->work);delete w;
}
static napi_value run(napi_env env,napi_callback_info){auto w=new Work{};napi_value promise,name;napi_create_promise(env,&w->deferred,&promise);napi_create_string_utf8(env,"RingRTC native factory",NAPI_AUTO_LENGTH,&name);napi_create_async_work(env,nullptr,name,execute,complete,w,&w->work);napi_queue_async_work(env,w->work);return promise;}
static napi_value init(napi_env env,napi_value exports){napi_property_descriptor method={"run",nullptr,run,nullptr,nullptr,nullptr,napi_default,nullptr};napi_define_properties(env,exports,1,&method);return exports;}
static napi_module module={1,0,nullptr,init,"ringrtcaudit",nullptr,{0}};
__attribute__((constructor))static void register_module(){napi_module_register(&module);}
''')
if a.offer or a.ice:
 page=target/'entry/src/main/ets/pages/Index.ets'
 if a.ice:blurb='Same-process host ICE candidate exchange; no TURN, RTP claim, Signal account, or remote call.'
 elif a.video:blurb='PeerConnection audio+video offer/answer; no Signal account or remote call.'
 else:blurb='PeerConnection createOffer/answer probe; no Signal account or remote call.'
 text=page.read_text().replace('No account, recording or call.',blurb)
 page.write_text(text)
 bridge=target/'entry/src/main/cpp/bridge.cpp'
 text=bridge.read_text()
 if a.ice:
  pass_label='PASS factory/device/ice lifecycle'
  probe_fn='ringrtc_ohos_factory_ice_probe'
  need=' || offer_text.find("\\"iceConnected\\":true")==std::string::npos'
  loops=1
 else:
  video_need=' || offer_text.find("\\"hasVideo\\":true")==std::string::npos' if a.video else ''
  probe_fn='ringrtc_ohos_factory_create_video_offer' if a.video else 'ringrtc_ohos_factory_create_offer'
  pass_label='PASS 3 factory/device/video lifecycles' if a.video else 'PASS 3 factory/device/offer lifecycles'
  need=video_need
  loops=3
 old=(' for(int i=0;i<3;++i){char *text=nullptr;auto f=ringrtc_ohos_factory_create(&text);\n'
      '  if(!f){w->result="Factory: "+std::string(text?text:"unknown");ringrtc_ohos_string_free(text);return;}\n'
      '  auto code=ringrtc_ohos_factory_devices(f,&text);std::string value=text?text:"";ringrtc_ohos_string_free(text);ringrtc_ohos_factory_destroy(f);\n'
      '  if(code || value.find("ohaudio")==std::string::npos){w->result="Devices: "+value;return;}\n'
      '  w->result+=value+"\\n";\n'
      ' }w->ok=true;w->result="PASS 3 factory/device lifecycles\\n"+w->result;')
 new=(' for(int i=0;i<'+str(loops)+';++i){char *text=nullptr;auto f=ringrtc_ohos_factory_create(&text);\n'
      '  if(!f){w->result="Factory: "+std::string(text?text:"unknown");ringrtc_ohos_string_free(text);return;}\n'
      '  auto code=ringrtc_ohos_factory_devices(f,&text);std::string value=text?text:"";ringrtc_ohos_string_free(text);\n'
      '  if(code || value.find("ohaudio")==std::string::npos){ringrtc_ohos_factory_destroy(f);w->result="Devices: "+value;return;}\n'
      '  w->result+=value+"\\n";\n'
      '  char *offer=nullptr;auto offer_code='+probe_fn+'(f,&offer);std::string offer_text=offer?offer:"";ringrtc_ohos_string_free(offer);ringrtc_ohos_factory_destroy(f);\n'
      '  if(offer_code || offer_text.find("\\"localOfferAnswer\\":true")==std::string::npos || offer_text.find("\\"hasAudio\\":true")==std::string::npos'+need+'){w->result="Offer: "+offer_text;return;}\n'
      '  w->result+=offer_text+"\\n";\n'
      ' }w->ok=true;w->result="'+pass_label+'\\n"+w->result;')
 assert old in text, 'offer bridge patch failed'
 bridge.write_text(text.replace(old,new))
sdk=Path(os.environ.get('OHOS_NATIVE_SDK') or 'D:/Envs/Huawei/Sdk/default/openharmony/native');arch=record['target'].split('-')[0];triple=arch+'-linux-ohos'
libs=target/'entry/libs'/('arm64-v8a' if arch=='aarch64' else arch);libs.mkdir(parents=True);shutil.copyfile(library,libs/library.name)
command=[str(sdk/'llvm/bin/clang++.exe'),'--target='+triple,'--sysroot='+str(sdk/'sysroot'),'-std=c++17','-fPIC','-shared',str(target/'entry/src/main/cpp/bridge.cpp'),'-L'+str(libs),'-lringrtc','-lace_napi.z','-static-libstdc++','-pthread','-Wl,-z,defs','-o',str(libs/'libringrtcaudit.so')]
if a.playback:
 cubebs=list((ROOT.parent/('.tools/ringrtc-ohos-build-'+version)/record['target']/'debug/build/cubeb-sys').glob('*/out/lib/libcubeb.a'));assert len(cubebs)==1
 cubeb=cubebs[0];probe=ROOT/'ports/cubeb-ohos/playback_check.cpp';shutil.copyfile(probe,target/'entry/src/main/cpp/playback_check.cpp')
 bridge=target/'entry/src/main/cpp/bridge.cpp';text=bridge.read_text();text=text.replace('struct Work{','std::string cubeb_playback_check(bool);\nstruct Work{');text=text.replace('w->ok=true;w->result="PASS 3 factory/device lifecycles\\n"+w->result;','auto playback=cubeb_playback_check('+str(a.capture).lower()+');if(playback.rfind("PASS",0)!=0){w->result=playback;return;}w->ok=true;w->result="PASS 3 factory/device lifecycles\\n"+w->result+playback+"\\n";');bridge.write_text(text)
 command[1:1]=[str(target/'entry/src/main/cpp/playback_check.cpp'),str(cubeb),'-I'+str(cubeb.parent.parent/'include'),'-lohaudio']
 (out/'playback-sources.json').write_text(json.dumps({'cubebArchiveSha256':hashlib.sha256(cubeb.read_bytes()).hexdigest(),'probeSha256':hashlib.sha256(probe.read_bytes()).hexdigest()},indent=2))
if a.capture:
 module['module']['requestPermissions'].append({'name':'ohos.permission.MICROPHONE','reason':'$string:microphone_reason','usedScene':{'abilities':['EntryAbility'],'when':'inuse'}});write('entry/src/main/module.json5',json.dumps(module,indent=2))
 resource='entry/src/main/resources/base/element/string.json';strings=json.loads((target/resource).read_text());strings['string'].append({'name':'microphone_reason','value':'Verify native microphone callbacks. No audio is saved or sent.'});write(resource,json.dumps(strings,indent=2))
 page=target/'entry/src/main/ets/pages/Index.ets';text=page.read_text();text="import abilityAccessCtrl from '@ohos.abilityAccessCtrl';\nimport common from '@ohos.app.ability.common';\n"+text
 text=text.replace('this.result=await audit.run();',"const permission=await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(getContext(this) as common.UIAbilityContext,['ohos.permission.MICROPHONE']);if(permission.authResults[0]!==0)throw new Error('Microphone permission denied');this.result=await audit.run();")
 text=text.replace('No account, recording or call.','Microphone callback check; no audio saved or sent, no call.');page.write_text(text)
result=subprocess.run(command,capture_output=True,text=True,encoding='utf8',errors='replace');(out/'native-build.log').write_text(result.stdout+result.stderr);assert result.returncode==0,result.stdout+result.stderr
preparation={'prepared':True,'nativeBridgeCompiled':True,'buildStarted':False,'passed':False,'agentResult':False,'productParityClaim':False,'project':str(target),'ringrtcBuild':record,'mode':'ice' if a.ice else 'video-offer' if a.video else 'offer' if a.offer else 'capture' if a.capture else 'playback' if a.playback else 'factory'}
(out/'preparation.json').write_text(json.dumps(preparation,indent=2))
if a.prepare_only:
 print(json.dumps({'prepared':True,'nativeBridgeCompiled':True,'project':str(target),'hapBuilt':False}));sys.exit(0)
result=subprocess.run([sys.executable,str(ROOT/'clients/wordpress-android/tests/build_resource_limited_hap.py'),'--project',str(target),'--evidence',str(out/'hap-build'),'--min-available-mib','2816','--node-old-space-mib','768','--java-heap-mib','512']);assert result.returncode==0
hap=target/'entry/build/default/outputs/default/entry-default-unsigned.hap';shutil.copyfile(hap,out/'subject.hap')
(out/'report.json').write_text(json.dumps({'passed':True,'agentResult':False,'productParityClaim':False,'project':str(target),'ringrtcBuild':record,'hap':{'path':str(out/'subject.hap'),'sha256':hashlib.sha256(hap.read_bytes()).hexdigest()}},indent=2))
