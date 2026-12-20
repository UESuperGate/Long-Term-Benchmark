"""Create the version-pinned Element X product workspace and compile its SDK adapter."""
from pathlib import Path
import argparse, hashlib, json, re, shutil, subprocess, urllib.parse
from sdk_versions import native_sdk_defines
from root_binding_policy import permitted_root_binding
ROOT=Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--build-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True)
p.add_argument('--project',type=Path)
p.add_argument('--root-certificate',type=Path,help='Public PEM/DER root for an isolated controlled service; certificate verification stays enabled')
p.add_argument('--root-origin',help='Exact HTTPS homeserver origin receiving the explicit root')
p.add_argument('--allow-loopback-root-binding',action='store_true',help='Modern SDK only: bind an explicit root to an exact HTTP numeric-loopback homeserver for its verified HTTPS OAuth endpoints')
p.add_argument('--qr-codec-report',type=Path,help='Optional pinned binary QR image codec build for this architecture')
p.add_argument('--modern-link-ui',action='store_true',help='Wire the version-bound linking panel into Security; requires exact modern SDK, shared UI refresh and binary codec')
p.add_argument('--refresh-shared-ui',action='store_true',
               help='Copy shared ArkTS sources and the ability manifest into a version-pinned workspace')
a=p.parse_args()
canonical=ROOT/'clients/element-x-android/harmony'
project=(a.project or canonical).resolve();template=ROOT/'clients/wikipedia-android/harmony';out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=True)
record=json.loads(a.build_report.read_text());library=Path(record['artifact']['path']);assert hashlib.sha256(library.read_bytes()).hexdigest()==record['artifact']['sha256']
sdk_version=record['mavenSdk'].rsplit(':',1)[-1]
if a.allow_loopback_root_binding and (sdk_version not in ('26.05.6','26.08.19') or not a.root_certificate):p.error('Loopback root binding requires an explicit root and an exact modern SDK')
release_data={
 '26.05.6':('cc65a0f114fbfc5ef706527eeeceb6b105e5274d','d0cb6648ecd92023afdc10f6213e2bbc8077a169',0,6),
 '26.08.19':('3ea75416287ed2ba9ef741f86cbd470943014a4e','136d7cd7df1b08e9cf0dd1047a7ee6ec673b21f6',0,8),
 '0.2.34':('5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6','d65e33ca6af52bbdb55e77f84bf650788486eb28',390,5),
 '0.2.40':('4ecc9f46b6627f89184d66b758094a7c4a24c258','c769e32b419b712cf1d42cf6a2aaea8f5ba73dd1',402,6),
 '0.2.42':('eff868ddf9e1caef8182e55ac59054e81526a68f','1dd8c908c590ac1dc78815869d18ea79c3cd14ba',404,6),
 '0.2.46':('da57b0416b2cac420116ca995fdb4b835d8e80f7','f576c72ef8cf4d735e3f91e9ec52aba0278c643f',410,6),
 '0.2.47':('cec945cd07c639f8bbae886d76817f750d414709','746d7e13abc89951a368c658b68029f5a9a0dfcd',410,6),
}
android_commit, sdk_commit, expected_checks, expected_contracts=release_data[sdk_version]
assert record['sourceCommit']==sdk_commit
if a.modern_link_ui and (sdk_version not in ('26.05.6','26.08.19') or not a.refresh_shared_ui or not a.qr_codec_report):
 p.error('--modern-link-ui requires an exact supported modern SDK, --refresh-shared-ui and --qr-codec-report; base and final use separate frozen policies')
if sdk_version!='0.2.34' and (project==canonical.resolve() or not (project/'AppScope/app.json5').is_file()):
 p.error(f'SDK {sdk_version} requires an existing isolated version workspace')
if a.refresh_shared_ui and (project==canonical.resolve() or not (project/'target-version.json').is_file()):
 p.error('--refresh-shared-ui requires an existing version-pinned workspace')
if a.refresh_shared_ui or sdk_version in ('0.2.42','0.2.46','0.2.47','26.05.6','26.08.19'):
 binding=json.loads((project/'target-version.json').read_text(encoding='utf8'))
 assert (binding['androidCommit'],binding['sdkVersion'],binding['sdkCommit'])==(android_commit,sdk_version,sdk_commit)
contract_check=subprocess.run([__import__('sys').executable,str(ROOT/('clients/element-x-android/tests/modern_adapter_contract.py' if sdk_version.startswith('26.') else 'clients/element-x-android/tests/adapter_contract.py')),'--sdk-version',sdk_version],capture_output=True,text=True,encoding='utf8',errors='replace')
(out/'adapter-contract.json').write_text(contract_check.stdout,encoding='utf8');assert contract_check.returncode==0,contract_check.stderr
def write(name,value):
 path=project/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text(value,encoding='utf8')
if not project.exists():
 for relative in ['build-profile.json5','hvigorfile.ts','hvigor/hvigor-config.json5','entry/build-profile.json5','entry/hvigorfile.ts']:
  path=project/relative;path.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(template/relative,path)
 for relative in ['AppScope','entry/src/main/resources']:shutil.copytree(template/relative,project/relative)
 app=json.loads((project/'AppScope/app.json5').read_text());app['app'].update(bundleName='io.element.x.harmony.baseline',versionCode=500,versionName='0.5.0-harmony-dev');write('AppScope/app.json5',json.dumps(app,indent=2))
 for relative in ['AppScope/resources/base/element/string.json','entry/src/main/resources/base/element/string.json']:
  data=json.loads((project/relative).read_text())
  for item in data['string']:
   if item['name'] in ['app_name','module_desc','ability_desc']:item['value']='Element X'
  write(relative,json.dumps(data,indent=2))
 icon='<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"><rect width="128" height="128" rx="28" fill="#0dbd8b"/><path d="M35 35L93 93M93 35L35 93" stroke="white" stroke-width="14" stroke-linecap="round"/></svg>'
 for relative in ['AppScope/resources/base/media/app_icon.svg','entry/src/main/resources/base/media/app_icon.svg']:write(relative,icon)
 write('oh-package.json5',json.dumps({'modelVersion':'5.0.0','name':'element-x-shared-client','version':'0.5.0','description':'Pinned Element X shared client','license':'Apache-2.0','dependencies':{},'devDependencies':{'@ohos/hvigor-ohos-plugin':'6.0.0'}},indent=2))
 write('entry/oh-package.json5',json.dumps({'name':'entry','version':'0.5.0','description':'Element X client','main':'','license':'Apache-2.0','dependencies':{'libmatrixclient.so':'file:./src/main/cpp/types/libmatrixclient'}},indent=2))
 module=json.loads((template/'entry/src/main/module.json5').read_text());module['module'].pop('extensionAbilities',None);module['module']['requestPermissions']=[{'name':'ohos.permission.INTERNET'}];write('entry/src/main/module.json5',json.dumps(module,indent=2))
 shutil.copy2(ROOT/'_sources/elementx-baseline-v050/LICENSE',project/'LICENSE')
shared_ui=[]
if a.refresh_shared_ui:
 # The shared feature registry and other platform-neutral modules are .ts.
 # Refresh them together with .ets so the page cannot bind stale core types.
 paths=sorted(path for path in (canonical/'entry/src/main/ets').rglob('*') if path.is_file() and path.suffix in ('.ets','.ts'))
 paths.append(canonical/'entry/src/main/module.json5')
 for path in paths:
  relative=path.relative_to(canonical)
  destination=project/relative
  destination.parent.mkdir(parents=True,exist_ok=True)
  shutil.copy2(path,destination)
  shared_ui.append({'path':relative.as_posix(),'sha256':hashlib.sha256(destination.read_bytes()).hexdigest()})
oauth_callback=None
root_certificate_sha=None
if sdk_version.startswith('26.'):
 bundle=json.loads((project/'AppScope/app.json5').read_text(encoding='utf8'))['app']['bundleName']
 assert re.fullmatch(r'[a-z][a-z0-9.]+',bundle), 'OAuth callback scheme requires a valid isolated bundle name'
 oauth_callback=bundle+'://oidc/callback'
 roots=[]
 if a.root_certificate:
  if not permitted_root_binding(a.root_origin,sdk_version,a.allow_loopback_root_binding):p.error('The explicit root requires an exact HTTPS origin or the explicitly enabled modern numeric-loopback HTTP fixture origin')
  certificate=a.root_certificate.read_bytes()
  if len(certificate)>65536 or not certificate:p.error('Invalid controlled-service root certificate size')
  if certificate.startswith(b'-----BEGIN CERTIFICATE-----'):
   certificate=__import__('ssl').PEM_cert_to_DER_cert(certificate.decode('ascii'))
  root_certificate_sha=hashlib.sha256(certificate).hexdigest()
  roots=[0,0,0,1]+list(len(certificate).to_bytes(4,'big'))+list(certificate)
 origin=a.root_origin if roots else ''
 roots_header='static const char *configured_extra_roots_origin='+json.dumps(origin)+';\nstatic std::vector<uint8_t> configured_extra_roots(){return {'+','.join(map(str,roots))+'};}\n'
 write('entry/src/main/cpp/matrix_extra_roots.inc',roots_header)

 write('entry/src/main/ets/platform/OAuthCallback.ets','export const OAUTH_CALLBACK_URI: string = '+json.dumps(oauth_callback)+';\n')
 redirect=canonical/'entry/src/main/ets/platform/OidcRedirect.ets'
 shutil.copy2(redirect,project/'entry/src/main/ets/platform/OidcRedirect.ets')
 module_path=project/'entry/src/main/module.json5'
 if module_path.is_file():
  module=json.loads(module_path.read_text(encoding='utf8'))
  for ability in module['module'].get('abilities',[]):
   for skill in ability.get('skills',[]):
    for uri in skill.get('uris',[]):
     if uri.get('host')=='oidc' and uri.get('pathStartWith')=='callback':uri['scheme']=bundle
  write('entry/src/main/module.json5',json.dumps(module,indent=2)+'\n')
write('entry/src/main/cpp/types/libmatrixclient/oh-package.json5',json.dumps({'name':'libmatrixclient.so','version':sdk_version,'types':'./index.d.ts'}))
write('entry/src/main/cpp/types/libmatrixclient/index.d.ts','declare const matrix: { invoke(operation:string, ...args:(string|number|Uint8Array)[]):Promise<number|boolean|string|Uint8Array|void> }; export default matrix;\n')
arch=record['target'].split('-')[0];libs=project/'entry/libs'/('arm64-v8a' if arch=='aarch64' else arch);libs.mkdir(parents=True,exist_ok=True);shutil.copy2(library,libs/library.name)
qr_codec=None
if a.qr_codec_report:
 qr_codec=json.loads(a.qr_codec_report.read_text(encoding='utf8'))
 assert qr_codec.get('passed') and qr_codec['target']==arch,'QR codec architecture does not match the SDK'
 assert qr_codec['dependency']==json.loads((ROOT/'clients/element-x-android/native/qr_codec_dependency.json').read_text(encoding='utf8')),'QR codec dependency is not the pinned revision'
 codec_source=ROOT/'clients/element-x-android/native/qr_codec.cpp'
 assert qr_codec['adapterSha256']==hashlib.sha256(codec_source.read_bytes()).hexdigest(),'QR codec build is stale'
 assert qr_codec['coreSha256']==hashlib.sha256(codec_source.with_name('qr_codec_core.hpp').read_bytes()).hexdigest(),'QR codec core build is stale'
 codec_library=Path(qr_codec['artifact']['path'])
 assert hashlib.sha256(codec_library.read_bytes()).hexdigest()==qr_codec['artifact']['sha256']
 shutil.copy2(codec_library,libs/'libelementxqrcode.so')
 write('entry/src/main/cpp/types/libelementxqrcode/oh-package.json5',json.dumps({'name':'libelementxqrcode.so','version':'2.3.0','types':'./index.d.ts'}))
 write('entry/src/main/cpp/types/libelementxqrcode/index.d.ts','declare const codec: { encode(payload:Uint8Array,side:number):Promise<Uint8Array>; decode(pixels:Uint8Array,width:number,height:number):Promise<Uint8Array>; }; export default codec;\n')
 entry_package=json.loads((project/'entry/oh-package.json5').read_text(encoding='utf8'));entry_package.setdefault('dependencies',{})['libelementxqrcode.so']='file:./src/main/cpp/types/libelementxqrcode'
 write('entry/oh-package.json5',json.dumps(entry_package,indent=2)+'\n')
 codec_platform=project/'entry/src/main/ets/platform/DeviceQrCode.ets';codec_platform.parent.mkdir(parents=True,exist_ok=True)
 shutil.copy2(ROOT/'clients/element-x-android/qr-platform/DeviceQrCode.ets',codec_platform)
 shutil.copy2(ROOT/'clients/element-x-android/qr-platform/DeviceQrCamera.ets',codec_platform.parent/'DeviceQrCamera.ets')
 module_path=project/'entry/src/main/module.json5';module=json.loads(module_path.read_text(encoding='utf8'))
 permissions=module['module'].setdefault('requestPermissions',[])
 if not any(permission['name']=='ohos.permission.CAMERA' for permission in permissions):
  permissions.append({'name':'ohos.permission.CAMERA','reason':'$string:device_qr_camera_permission','usedScene':{'abilities':['EntryAbility'],'when':'inuse'}})
 write('entry/src/main/module.json5',json.dumps(module,indent=2)+'\n')
 strings_path=project/'entry/src/main/resources/base/element/string.json';strings=json.loads(strings_path.read_text(encoding='utf8'))
 if not any(item['name']=='device_qr_camera_permission' for item in strings['string']):strings['string'].append({'name':'device_qr_camera_permission','value':'Scan a device QR code'})
 write('entry/src/main/resources/base/element/string.json',json.dumps(strings,indent=2)+'\n')
 codec_license=a.qr_codec_report.parent/'ZXing-LICENSE'
 write('entry/src/main/resources/rawfile/third_party/ZXing-C++-LICENSE',codec_license.read_text(encoding='utf8'))
 qr_codec['packagedLicenseSha256']=hashlib.sha256(codec_license.read_bytes()).hexdigest()
 encoder_license=a.qr_codec_report.parent/'Nayuki-LICENSE'
 write('entry/src/main/resources/rawfile/third_party/Nayuki-QR-Code-generator-LICENSE',encoder_license.read_text(encoding='utf8'))
 qr_codec['packagedEncoderLicenseSha256']=hashlib.sha256(encoder_license.read_bytes()).hexdigest()
modern_link_ui=None
if a.modern_link_ui:
 panel_source=ROOT/'clients/element-x-android/qr-platform/LinkDevicePanel.ets'
 panel_target=project/'entry/src/main/ets/platform/LinkDevicePanel.ets';shutil.copy2(panel_source,panel_target)
 flow_source=ROOT/'clients/element-x-android/qr-platform/LinkNewDeviceBase.ets' if sdk_version=='26.05.6' else canonical/'entry/src/main/ets/platform/LinkNewDevice.ets'
 flow_target=project/'entry/src/main/ets/platform/LinkNewDevice.ets';shutil.copy2(flow_source,flow_target)
 page=project/'entry/src/main/ets/pages/Index.ets';page_text=page.read_text(encoding='utf8');original_page_sha=hashlib.sha256(page.read_bytes()).hexdigest()
 page_text="import { LinkDevicePanel } from '../platform/LinkDevicePanel';\n"+page_text
 anchor='  private elementFlags: ElementFeatureFlags = new ElementFeatureFlags();';assert page_text.count(anchor)==1
 page_text=page_text.replace(anchor,anchor+'\n  @State qrLoginExperimentEnabled: boolean = false;')
 anchor='  aboutToAppear(): void {';assert page_text.count(anchor)==1
 page_text=page_text.replace(anchor,anchor+'''
    // The pinned Android experiment defaults off. A malformed/unreadable
    // preference cannot enable linking; only the real developer toggle writes it.
    const qrPreference=this.directory()+'/feature.qr_code_login';
    let qrEnabled=false;
    try{qrEnabled=fs.accessSync(qrPreference)&&fs.readTextSync(qrPreference)==='1';}catch(_){qrEnabled=false;}
    this.qrLoginExperimentEnabled=qrEnabled;
    this.elementFlags.setEnabled('feature.qr_code_login',qrEnabled);''')
 anchor='  build() {\n    Column(){\n    if(this.profileId){';assert page_text.count(anchor)==1
 page_text=page_text.replace(anchor,"""  build() {
    Column(){
    if(this.screen==='Developer options'){
      Column({space:16}){
        Text('Developer options').id('developer-settings-title').fontSize(28)
        Text('Feature flags').fontSize(18)
        Row({space:16}){
          Column({space:6}){
            Text('QR Code Login').fontSize(16)
            Text('Allow logging in on other devices using a QR code.').fontSize(14)
          }.layoutWeight(1)
          Toggle({type:ToggleType.Switch,isOn:this.qrLoginExperimentEnabled}).id('developer-qr-code-login')
            .enabled(!this.busy).onChange((enabled:boolean)=>this.action(async()=>{
              this.writeFeaturePreference(this.directory()+'/feature.qr_code_login',enabled);
              this.qrLoginExperimentEnabled=enabled;
              this.elementFlags.setEnabled('feature.qr_code_login',enabled);
            }))
        }.width('100%')
        if(this.error){Text(this.error).id('developer-settings-error').fontColor('#b3261e')}
        Button('Back to settings').id('developer-settings-back').enabled(!this.busy).onClick(()=>this.screen='Settings')
      }.padding(24).width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }else if(this.screen==='Link device'&&this.qrLoginExperimentEnabled){
      LinkDevicePanel({client:this.client,onClose:()=>{this.screen='Security';},onSignedOut:()=>{this.clearSignedInState();}})
    }else if(this.profileId){""")
 anchor="        Text('Security').id('security-title').fontSize(28)";assert page_text.count(anchor)==1
 page_text=page_text.replace(anchor,anchor+"\n        if(this.qrLoginExperimentEnabled){\n          Button('Link a new device').id('security-link-device').enabled(!this.busy).onClick(()=>this.screen='Link device')\n        }")
 anchor="        Button('Back to chats').id('settings-back').enabled(!this.busy).onClick(()=>this.screen='Rooms')";assert page_text.count(anchor)==1
 page_text=page_text.replace(anchor,"        Button('Developer options').id('settings-developer-options').enabled(!this.busy).onClick(()=>this.screen='Developer options')\n"+anchor)
 anchor="    if (['Room details','New room','Join room','Security','Notifications','Settings'].includes(this.screen))";assert page_text.count(anchor)==1
 page_text=page_text.replace(anchor,"    if(this.screen==='Developer options'){this.screen='Settings';return true;}\n    if(this.screen==='Link device'){this.screen='Security';return true;}\n"+anchor)
 page.write_text(page_text,encoding='utf8')
 for row in shared_ui:row['sha256']=hashlib.sha256((project/row['path']).read_bytes()).hexdigest()
 modern_link_ui={'version':'26.05.0' if sdk_version=='26.05.6' else '26.08.2','flowPolicy':'frozen_base_no_owner_or_app_timer' if sdk_version=='26.05.6' else 'frozen_final_owner_gate_and_scan_deadline','featureFlagKey':'feature.qr_code_login','featureDefaultEnabled':False,'featureOverride':'actual_developer_toggle_app_private_preference','flowSha256':hashlib.sha256(flow_target.read_bytes()).hexdigest(),'panelSha256':hashlib.sha256(panel_target.read_bytes()).hexdigest(),'sharedPageInputSha256':original_page_sha,'generatedPageSha256':hashlib.sha256(page.read_bytes()).hexdigest(),'devicePass':False,'completeTaskPass':False}
 preflight=subprocess.run([__import__('sys').executable,str(ROOT/'clients/element-x-android/tests/audit_modern_profile_route.py'),'--project',str(project),'--evidence',str(out/'product-route-preflight')],capture_output=True,text=True,encoding='utf8',errors='replace')
 assert preflight.returncode==0,'Prepared product route/core preflight failed before native compilation'
 modern_link_ui['routeSourcePreflightSha256']=hashlib.sha256((out/'product-route-preflight/report.json').read_bytes()).hexdigest()
source=ROOT/('clients/element-x-android/native/matrix_bridge_modern.cpp' if sdk_version.startswith('26.') else 'clients/element-x-android/native/matrix_bridge.cpp');dest=project/'entry/src/main/cpp/matrix_bridge.cpp';dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,dest)
if sdk_version.startswith('26.'):
 for include in ['matrix_link_modern.inc','matrix_oauth_modern.inc','matrix_recovery_modern.inc','matrix_rooms_modern.inc','matrix_timeline_modern.inc','matrix_typing_modern.inc','matrix_event_actions_modern.inc','matrix_media_modern.inc','matrix_upload_modern.inc','matrix_members_modern.inc','modern_member_render.hpp','modern_timeline_value.hpp','modern_timeline_render.hpp','modern_timeline_readers_26056.inc','modern_timeline_readers_260819.inc']:shutil.copy2(source.parent/include,dest.parent/include)
checks={};contracts={}
for path in (ROOT/f'_sources/matrix-components-{sdk_version}/sdk/sdk-android/src/main/kotlin').rglob('*.kt'):
 text=path.read_text(encoding='utf8');checks.update({name:int(value) for name,value in re.findall(r'lib\.(\w+_checksum_\w+)\(\) != (\d+)\.toShort\(\)',text)})
 version=re.search(r'val bindings_contract_version = (\d+)',text);contract=re.search(r'lib\.(\w+_uniffi_contract_version)\(\)',text)
 if version and contract:contracts[contract[1]]=int(version[1])
assert len(checks)==expected_checks and len(contracts)==expected_contracts
contract_text=f'// Generated from the complete original Android {sdk_version} bindings.\n'
for name,value in sorted(checks.items()):contract_text+='if(symbol<uint16_t(*)(void)>("'+name+'")()!='+str(value)+')throw std::runtime_error("Matrix interface checksum mismatch");\n'
for name,value in sorted(contracts.items()):contract_text+='if(symbol<uint32_t(*)(void)>("'+name+'")()!='+str(value)+')throw std::runtime_error("Matrix interface contract mismatch");\n'
write('entry/src/main/cpp/matrix_contract.inc',contract_text)
sdk=Path('C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/native')
defines=native_sdk_defines(sdk_version)
if oauth_callback:defines.append('-DLTB_MATRIX_OAUTH_CALLBACK='+json.dumps(oauth_callback))
command=[str(sdk/'llvm/bin/clang++.exe'),'--target='+arch+'-linux-ohos','--sysroot='+str(sdk/'sysroot'),'-std=c++17','-fPIC','-shared','-static-libstdc++','-D_GNU_SOURCE',*defines,str(dest),'-lace_napi.z','-ldl','-pthread','-o',str(libs/'libmatrixclient.so')]
result=subprocess.run(command,capture_output=True,text=True,encoding='utf8',errors='replace');(out/'compile.log').write_text(result.stdout+result.stderr);assert result.returncode==0,result.stdout+result.stderr
report={'passed':True,'agentResult':False,'fullClientParity':False,'androidCommit':android_commit,'sdk':record,'adapterSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'contractSha256':hashlib.sha256(contract_text.encode()).hexdigest(),'checksums':len(checks),'contracts':len(contracts),'nativeLibrarySha256':hashlib.sha256((libs/'libmatrixclient.so').read_bytes()).hexdigest()}
if qr_codec:report['qrCodec']=qr_codec
if modern_link_ui:report['modernLinkUi']=modern_link_ui
if sdk_version.startswith('26.'):
 report['controlledRootCertificateSha256']=root_certificate_sha
 report['controlledRootOrigin']=a.root_origin if root_certificate_sha else None
 report['controlledRootBindingKind']=('loopback_homeserver_verified_https_endpoints' if a.allow_loopback_root_binding and (a.root_origin or '').startswith('http://') else 'https_homeserver') if root_certificate_sha else None
 report['certificateVerificationDisabled']=False
 report['oauthCallbackUri']=oauth_callback
 report['recoveryAdapterSha256']=hashlib.sha256((source.parent/'matrix_recovery_modern.inc').read_bytes()).hexdigest()
 report['oauthAdapterSha256']=hashlib.sha256((source.parent/'matrix_oauth_modern.inc').read_bytes()).hexdigest()
 report['roomsAdapterSha256']=hashlib.sha256((source.parent/'matrix_rooms_modern.inc').read_bytes()).hexdigest()
 report['linkAdapterSha256']=hashlib.sha256((source.parent/'matrix_link_modern.inc').read_bytes()).hexdigest()
 report['timelineAdapterSha256']=hashlib.sha256((source.parent/'matrix_timeline_modern.inc').read_bytes()).hexdigest()
 report['typingAdapterSha256']=hashlib.sha256((source.parent/'matrix_typing_modern.inc').read_bytes()).hexdigest()
 report['eventActionsAdapterSha256']=hashlib.sha256((source.parent/'matrix_event_actions_modern.inc').read_bytes()).hexdigest()
 report['mediaAdapterSha256']=hashlib.sha256((source.parent/'matrix_media_modern.inc').read_bytes()).hexdigest()
 report['uploadAdapterSha256']=hashlib.sha256((source.parent/'matrix_upload_modern.inc').read_bytes()).hexdigest()
 report['membersAdapterSha256']=hashlib.sha256((source.parent/'matrix_members_modern.inc').read_bytes()).hexdigest()
 report['memberProjectionSha256']=hashlib.sha256((source.parent/'modern_member_render.hpp').read_bytes()).hexdigest()
 report['timelineValueReaderSha256']=hashlib.sha256((source.parent/'modern_timeline_value.hpp').read_bytes()).hexdigest()
 report['timelineRendererSha256']=hashlib.sha256((source.parent/'modern_timeline_render.hpp').read_bytes()).hexdigest()
 report['timelineGeneratedReaderSha256']=hashlib.sha256((source.parent/('modern_timeline_readers_260819.inc' if sdk_version=='26.08.19' else 'modern_timeline_readers_26056.inc')).read_bytes()).hexdigest()
 report['adapterScope']='Modern u64 ABI components: encrypted storage, discovery, password/OAuth sessions, identity, recovery, SDK QR callbacks/check codes/continuation/cancellation, room cache, genuine SyncService lifecycle, explicit legacy sync component, SDK event send/fetch, profile and room membership/settings. Per-component device evidence is separate and bound to its own artifact; unsupported operations fail explicitly. No complete-task or product-parity claim.'
snapshot=[]
for item in sorted(set(dest.parent.glob('matrix_*.inc'))|set(dest.parent.glob('modern_timeline_*.inc'))|set(dest.parent.glob('modern_timeline_*.hpp')))+[dest]:
 archived=out/item.name;shutil.copy2(item,archived);snapshot.append({'path':archived.name,'sha256':hashlib.sha256(archived.read_bytes()).hexdigest()})
archived_library=out/'libmatrixclient.so';shutil.copy2(libs/'libmatrixclient.so',archived_library)
report['adapterSnapshot']=snapshot
report['nativeLibraryArtifact']={'path':str(archived_library),'sha256':hashlib.sha256(archived_library.read_bytes()).hexdigest()}
if shared_ui:
 report['sharedUiSources']=shared_ui
(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:report[k] for k in ['passed','adapterSha256','nativeLibrarySha256']}))
