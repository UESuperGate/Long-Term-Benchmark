"""Build pinned RingRTC with real OHOS WebRTC; platform audio remains separately audited."""
from pathlib import Path
import argparse,os,json,hashlib,shutil,subprocess,urllib.request,zipfile,re
import tomllib
from ltb_filelock import LOCK_EX, flock, lock_path
from prepare_cubeb_ohos import prepare
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--target',choices=['x86_64','aarch64'],default='x86_64');p.add_argument('--jobs',type=int,default=2);p.add_argument('--sdk-version',choices=['2.50.3','2.72.0'],default='2.50.3');p.add_argument('--check-only',action='store_true');a=p.parse_args();assert a.jobs>0
out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
if os.name=='nt':
 import ctypes
 from ctypes import wintypes
 kernel=ctypes.WinDLL('kernel32',use_last_error=True)
 kernel.GetCurrentProcess.restype=wintypes.HANDLE
 kernel.SetPriorityClass.argtypes=[wintypes.HANDLE,wintypes.DWORD]
 assert kernel.SetPriorityClass(kernel.GetCurrentProcess(),0x4000), 'Could not prioritize device UI over this build'
def file_sha256(path):
 with path.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
# Share the heavy build reservation with original Android and WebRTC builds.
# Acquire before mutating the shared adapted source or compiler wrappers.
build_lease=lock_path('long-term-benchmark-android-full-build.lock').open('a+')
print('Waiting for the shared full build reservation',flush=True)
flock(build_lease,LOCK_EX)
from webrtc_clang_memory_guard import available_mib
import time
while (available_mib() or 4096)<2000:
 print('RingRTC waiting for 2000 MiB available memory',flush=True);time.sleep(30)
release={'2.50.3':('2503','6834g','e9652f57d47fe35fad00baff69ff1c1a8284ccb8','factory.rs'),'2.72.0':('2720','7871k','a1d2ffed1de6ac5b22458a3dced8374513cc44f8','factory_v2720.rs')}[a.sdk_version]
source=ROOT/('_sources/ringrtc-v'+release[0]);commit=subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip();assert commit==release[2]
assert not subprocess.check_output(['git','-C',str(source),'status','--porcelain'],text=True).strip()
adapted=ROOT/('_sources/ringrtc-ohos-v'+release[0])
if not adapted.exists():shutil.copytree(source,adapted,ignore=shutil.ignore_patterns('.git','target'))
webrtc=ROOT/('_sources/signal-webrtc-ohos-'+release[1]+'/src/out')/('ohos-'+a.target)/'obj/libwebrtc.a'
assert a.check_only or webrtc.is_file(),'Build the real release-matched OHOS WebRTC archive first'
build=source/'src/rust/build.rs';text=build.read_text(encoding='utf8')
text=text.replace('format!("{}/{}/obj", out_dir, build_type)','env::var("RINGRTC_WEBRTC_LIB_DIR").unwrap_or_else(|_|format!("{}/{}/obj", out_dir, build_type))')
text=text.replace('cfg!(target_os = "macos")','target_os == "macos"').replace('cfg!(target_os = "windows")','target_os == "windows"')
text=text.replace('} else {\n            println!("cargo:rustc-link-lib=stdc++");','} else if target.ends_with("-ohos") {\n            println!("cargo:rustc-link-lib=static=c++_static");\n        } else {\n            println!("cargo:rustc-link-lib=stdc++");')
(adapted/'src/rust/build.rs').write_text(text,encoding='utf8')
bridge=ROOT/'ports/ringrtc-ohos'/release[3]
shutil.copyfile(bridge,adapted/'src/rust/src/ohos_factory.rs')
(adapted/'src/rust/src/lib.rs').write_text((source/'src/rust/src/lib.rs').read_text(encoding='utf8')+'\n#[cfg(all(target_env = "ohos", feature = "native", not(feature = "sim")))]\nmod ohos_factory;\n',encoding='utf8')
tools=ROOT.parent/'.tools';rust=tools/'rust-ohos';sdk=Path(os.environ.get('OHOS_NATIVE_SDK') or 'D:/Envs/Huawei/Sdk/default/openharmony/native')
env=os.environ.copy()
for k in ['HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','http_proxy','https_proxy','all_proxy']:env.pop(k,None)
env.update(CARGO_HOME=str(rust/'cargo'),RUSTUP_HOME=str(rust/'rustup'),RUSTUP_TOOLCHAIN='1.100.1-x86_64-pc-windows-gnu',CARGO_NET_GIT_FETCH_WITH_CLI='true',GIT_CONFIG_COUNT='1',GIT_CONFIG_KEY_0='http.proxy',GIT_CONFIG_VALUE_0='',CARGO_BUILD_JOBS=str(a.jobs),CARGO_TARGET_DIR=str(tools/('ringrtc-ohos-build-'+a.sdk_version)))
protoc=tools/'protoc-29.3'
if not (protoc/'bin/protoc.exe').exists():
 url='https://github.com/protocolbuffers/protobuf/releases/download/v29.3/protoc-29.3-win64.zip';data=urllib.request.build_opener(urllib.request.ProxyHandler({})).open(url,timeout=120).read();archive=out/'protoc.zip';archive.write_bytes(data)
 (out/'protoc-download.json').write_text(json.dumps({'url':url,'sha256':hashlib.sha256(data).hexdigest()}));protoc.mkdir(exist_ok=True)
 with zipfile.ZipFile(archive) as z:z.extractall(protoc)
env['PROTOC']=str(protoc/'bin/protoc.exe');env['LIBCLANG_PATH']=str(sdk/'llvm/bin');env['PATH']=os.pathsep.join([str(rust/'cargo/bin'),str(sdk/'llvm/bin'),str(sdk/'build-tools/cmake/bin'),str(sdk/'build-tools'),env['PATH']])
triple=a.target+'-unknown-linux-ohos';sysroot=rust/'rustup/toolchains/1.100.1-x86_64-pc-windows-gnu';crt=sysroot/'lib/rustlib/x86_64-pc-windows-gnu/lib/self-contained'
env['RUSTC_WRAPPER']=str(rust/'wrappers/rustc-host.exe');env['CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER']=str(rust/'wrappers/host-clang.exe');env['LTB_HOST_CLANG']=str(sdk/'llvm/bin/clang.exe');env['LTB_HOST_CRT']=str(crt)
env['PATH']=str(sysroot/'lib/rustlib/x86_64-pc-windows-gnu/bin/self-contained')+os.pathsep+env['PATH']
# Rust's Windows GNU dlltool delegates its temporary assembly to GNU as.
# The SDK provides Clang's integrated assembler, so translate that host-only CLI.
assembler=rust/'wrappers/as.exe';assembly_source=out/'host-assembler.rs'
assembly_source.write_text(r'''use std::{env,process::Command};
fn main(){let args:Vec<_>=env::args_os().skip(1).filter(|a|a!="--64" && a!="--32").collect();let status=Command::new(env::var_os("LTB_HOST_CLANG").unwrap()).args(["--target=x86_64-w64-windows-gnu","-c","-x","assembler"]).args(args).status().expect("host assembler");std::process::exit(status.code().unwrap_or(1));}''')
subprocess.run([str(rust/'cargo/bin/rustc.exe'),str(assembly_source),'--edition=2021','-C','link-self-contained=yes','-C','linker='+str(rust/'wrappers/host-clang.exe'),'-o',str(assembler)],env=env,check=True)
dllproxy=out/'host-dlltool.exe';dllsource=out/'host-dlltool.rs'
dllsource.write_text(r'''use std::{env,process::Command};fn main(){let status=Command::new(env::var_os("LTB_DLLTOOL_REAL").unwrap()).arg("-S").arg(env::var_os("LTB_HOST_AS").unwrap()).args(env::args_os().skip(1)).status().expect("dlltool");std::process::exit(status.code().unwrap_or(1));}''')
subprocess.run([str(rust/'cargo/bin/rustc.exe'),str(dllsource),'--edition=2021','-C','link-self-contained=yes','-C','linker='+str(rust/'wrappers/host-clang.exe'),'-o',str(dllproxy)],env=env,check=True)
env['LTB_DLLTOOL_REAL']=str(sysroot/'lib/rustlib/x86_64-pc-windows-gnu/bin/self-contained/dlltool.exe');env['LTB_HOST_AS']=str(assembler);env['LTB_HOST_DLLTOOL']=str(dllproxy)
rustproxy_source=out/'rustc-proxy.rs';rustproxy=out/'rustc-proxy.exe'
rustproxy_source.write_text((rust/'wrappers/compiler_proxy.rs').read_text().replace('if host { command.args(', 'if host { command.arg("-C").arg(format!("dlltool={}",env::var("LTB_HOST_DLLTOOL").unwrap())); command.args('))
subprocess.run([str(rust/'cargo/bin/rustc.exe'),str(rustproxy_source),'--edition=2021','-C','link-self-contained=yes','-C','linker='+str(rust/'wrappers/host-clang.exe'),'-o',str(rustproxy)],env=env,check=True)
# This proxy detects its rustc role by its executable name.
rustproxy_named=out/'rustc-host-proxy.exe';shutil.copy2(rustproxy,rustproxy_named);env['RUSTC_WRAPPER']=str(rustproxy_named)
env['PATH']=str(rust/'wrappers')+os.pathsep+env['PATH']
env['CARGO_TARGET_'+triple.upper().replace('-','_')+'_LINKER']=str(sdk/'llvm/bin/clang.exe')
for variable,compiler in [('CC','clang.exe'),('CXX','clang++.exe')]:
 wrapper=out/(variable.lower()+'.cmd');wrapper.write_text('@"'+str(sdk/'llvm/bin'/compiler)+'" --target='+a.target+'-linux-ohos --sysroot="'+str(sdk/'sysroot')+'" -D__MUSL__ %*\n');env[variable+'_'+triple.replace('-','_')]=str(wrapper)
env['AR_'+triple.replace('-','_')]=str(sdk/'llvm/bin/llvm-ar.exe')
env['BORING_BSSL_RUST_CPPLIB_'+triple.replace('-','_')]='c++_static'
# This pinned boring-sys calls Env::from_env with host/target reversed.
# Its TARGET fallback still distinguishes cross compilation from host builds.
env['TARGET_BORING_BSSL_RUST_CPPLIB']='c++_static'
env['CXXSTDLIB_'+triple.replace('-','_')]='c++_static'
config=out/'cargo-platform.toml';config.write_text('[target.'+triple+']\nrustflags = '+json.dumps(['-C','link-arg=--target='+a.target+'-linux-ohos','-C','link-arg=--sysroot='+str(sdk/'sysroot'),'-C','link-arg=-fuse-ld=lld','-C','link-arg=-Wl,-z,defs','-L','native='+str(sdk/('llvm/lib/'+a.target+'-linux-ohos')),'-C','link-arg=-lc++abi','-C','link-arg=-lunwind'])+'\n')
host=tools/'llvm-mingw-20250305-msvcrt-x86_64'
assert (host/'bin/x86_64-w64-mingw32-clang.exe').exists()
env['CMAKE_GENERATOR']='Ninja'
oh_toolchain=out/'ohos-toolchain.cmake'
oh_toolchain.write_text('set(OHOS_ARCH '+('arm64-v8a' if a.target=='aarch64' else 'x86_64')+')\nset(OHOS_STL c++_static)\ninclude("'+(sdk/'build/cmake/ohos.toolchain.cmake').as_posix()+'")\n')
env['CMAKE_TOOLCHAIN_FILE_'+triple.replace('-','_')]=str(oh_toolchain)
env['TARGET_CMAKE_TOOLCHAIN_FILE']=str(oh_toolchain)

env['CC_x86_64_pc_windows_gnu']=str(host/'bin/x86_64-w64-mingw32-clang.exe')
env['CXX_x86_64_pc_windows_gnu']=str(host/'bin/x86_64-w64-mingw32-clang++.exe')
env['AR_x86_64_pc_windows_gnu']=str(host/'bin/llvm-ar.exe')
# Keep each platform's headers and CRT separate; OHOS still uses Huawei's SDK.
env['PATH']=str(protoc/'bin')+os.pathsep+str(host/'bin')+os.pathsep+env['PATH']
env['PATH']+=os.pathsep+'C:/Program Files/Git/usr/bin'
env['RINGRTC_WEBRTC_LIB_DIR']=str(webrtc.parent)
port=prepare(adapted,rust/'cargo',upstream=source)
# A local patch changes only this package's source identity. Preserve every
# other pinned dependency, including optional workspace packages not cached.
locked=(source/'Cargo.lock').read_text(encoding='utf8')
def local_package(match):
 block=match.group()
 return re.sub(r'^(?:source|checksum) = .*\n','',block,flags=re.M)
locked,count=re.subn(r'\[\[package\]\]\nname = "cubeb-sys"\n.*?(?=\n\[\[package\]\]|\Z)',local_package,locked,flags=re.S)
assert count==1
(adapted/'Cargo.lock').write_text(locked,encoding='utf8')
original=tomllib.loads((source/'Cargo.lock').read_text(encoding='utf8'))['package']
changed=tomllib.loads((adapted/'Cargo.lock').read_text(encoding='utf8'))['package']
assert [p for p in original if p['name']!='cubeb-sys']==[p for p in changed if p['name']!='cubeb-sys'],'Unrelated dependency lock changed'
for rel in ['build.rs','libcubeb/CMakeLists.txt','libcubeb/src/cubeb.c','libcubeb/src/cubeb_ohos.cpp']:
 dest=out/'cubeb-port'/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(Path(port['path'])/rel,dest)
command=[str(rust/'cargo/bin/cargo.exe'),'--config',str(config),'check' if a.check_only else 'build','--locked','-p','ringrtc','--lib','--features','native','--target',triple]
record={'sourceCommit':commit,'sourceTag':'v'+a.sdk_version,'target':triple,'toolchain':env['RUSTUP_TOOLCHAIN'],'webrtc':{'path':str(webrtc),'tag':release[1],'sha256':file_sha256(webrtc) if webrtc.is_file() else None},'command':command,'checkOnly':a.check_only,'sdkBuildPassed':False,'agentResult':False,'fullClientParity':False,'platformAdaptersComplete':False,'simulation':False}
record['cubebPort']=port
record['factoryBridgeSha256']=hashlib.sha256(bridge.read_bytes()).hexdigest()
shutil.copyfile(bridge,out/'factory.rs')
shutil.copyfile(__file__,out/'build-source.py')
with (out/'build.log').open('w',encoding='utf8') as log:result=subprocess.run(command,cwd=adapted,env=env,stdout=log,stderr=subprocess.STDOUT)
record['exitCode']=result.returncode;record['passed']=result.returncode==0
record['sdkBuildPassed']=not result.returncode and not a.check_only
if not result.returncode and not a.check_only:
 artifact=Path(env['CARGO_TARGET_DIR'])/triple/'debug/libringrtc.so';dest=out/artifact.name;shutil.copy2(artifact,dest);record['artifact']={'sha256':file_sha256(dest),'bytes':dest.stat().st_size,'path':str(dest)}
for rel in ['Cargo.lock','src/rust/Cargo.toml','src/rust/build.rs']:
 dest=out/'adapted-sources'/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(adapted/rel,dest)
(out/'report.json').write_text(json.dumps(record,indent=2));print(json.dumps(record));raise SystemExit(result.returncode)
