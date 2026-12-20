"""Isolate only package and exact loopback transport policy for real Matrix testing."""
import argparse,hashlib,json,pathlib,re,shutil,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
from sdk_versions import native_sdk_defines
p=argparse.ArgumentParser();p.add_argument('--output',type=pathlib.Path,required=True);p.add_argument('--bundle',default='io.element.x.harmony.integration');p.add_argument('--source',type=pathlib.Path,default=ROOT/'clients/element-x-android/harmony')
p.add_argument('--legacy-sliding-sync',action='store_true',help='Use the legacy sliding sync proxy only at the private test origin')
a=p.parse_args();source=a.source.resolve();target=a.output.resolve()
assert target.is_relative_to(ROOT/'_sources') and not target.exists()
assert re.fullmatch(r'io\.element\.x\.harmony\.integration(?:\.[a-z][a-z0-9]*)?',a.bundle)
profile=json.loads((source/'AppScope/app.json5').read_text(encoding='utf8'))
sdk_version=json.loads((source/'entry/src/main/cpp/types/libmatrixclient/oh-package.json5').read_text(encoding='utf8'))['version']
defines=native_sdk_defines(sdk_version)
shutil.copytree(source,target,ignore=shutil.ignore_patterns('build','.hvigor','.benchmark-build-receipt.json','integration-source-binding.json'))
changes=[]
def replace(relative,old,new):
    p=target/relative;s=p.read_text(encoding='utf8');assert s.count(old)==1,(relative,s.count(old));before=hashlib.sha256(p.read_bytes()).hexdigest();p.write_text(s.replace(old,new),encoding='utf8');changes.append({'file':relative,'before':before,'after':hashlib.sha256(p.read_bytes()).hexdigest(),'old':old,'new':new})
replace('AppScope/app.json5',profile['app']['bundleName'],a.bundle)
replace('entry/src/main/ets/pages/Index.ets',"server: string = 'https://matrix.org'","server: string = 'http://127.0.0.1:18769'")
replace('entry/src/main/ets/pages/Index.ets',"if (!/^https:\\/\\/[a-zA-Z0-9.-]+(?::\\d+)?$/.test(server))", "if (server!=='http://127.0.0.1:18769'&&!/^https:\\/\\/[a-zA-Z0-9.-]+(?::\\d+)?$/.test(server))")
if a.legacy_sliding_sync:
    replace('entry/src/main/ets/pages/Index.ets', 'if (!fs.accessSync(path)) return undefined;',
            "if (!fs.accessSync(path)) return this.server.trim().replace(/\\/+$/, '') === 'http://127.0.0.1:18769' ? false : undefined;")
replace('entry/src/main/cpp/matrix_bridge.cpp','w.second.rfind("https://",0)!=0','(w.second.rfind("https://",0)!=0&&w.second!="http://127.0.0.1:18769")')
sdk=pathlib.Path('C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/native')
native=[]
for arch,abi in [('x86_64','x86_64'),('aarch64','arm64-v8a')]:
    destination=target/'entry/libs'/abi/'libmatrixclient.so'
    sdk_library=destination.with_name('libmatrix_sdk_ffi.so')
    if not sdk_library.is_file():continue
    command=[str(sdk/'llvm/bin/clang++.exe'),'--target='+arch+'-linux-ohos','--sysroot='+str(sdk/'sysroot'),'-std=c++17','-fPIC','-shared','-static-libstdc++','-D_GNU_SOURCE',*defines,str(target/'entry/src/main/cpp/matrix_bridge.cpp'),'-lace_napi.z','-ldl','-pthread','-o',str(destination)]
    result=subprocess.run(command,capture_output=True,text=True,encoding='utf8',errors='replace');assert result.returncode==0,result.stdout+result.stderr
    native.append({'abi':abi,'adapterSha256':hashlib.sha256(destination.read_bytes()).hexdigest(),'sdkSha256':hashlib.sha256(sdk_library.read_bytes()).hexdigest()})
assert native,'No pinned SDK binaries are available for this project'
(target/'integration-source-binding.json').write_text(json.dumps({'agentResult':False,'source':str(source),'sdkVersion':sdk_version,'changes':changes,'native':native,'originalSdkUnchanged':True,'loopbackOnly':'http://127.0.0.1:18769'},indent=2),encoding='utf8')
print(target)
