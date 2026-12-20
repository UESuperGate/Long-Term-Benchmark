"""Build Signal v7.40.2's full libsignal FFI with matching media features for OHOS."""
from pathlib import Path
import argparse,os,json,hashlib,shutil,subprocess,urllib.request,zipfile,tomllib
ROOT=Path(__file__).resolve().parents[1]
RELEASES={
 '0.69.1':('libsignal-v0691','5da4ff2ea9c17cafd95903b80d3fc0ff83092111','556bcda58ae65abbba75bf899a43666ba6d9d427'),
 '0.102.2':('libsignal-v01022','8fc2113bda042fc972a166a24b974b0d34155c6c','d0b314d2d7197c38737c6189d1f6c294e76e247e'),
 '0.103.0':('libsignal-v01030','ba133bd3457f556fbf56db0a5ab985de0af79da6','d8d36376f480eb4669efe8bfee94b2c196a9f7bd'),
}
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--target',choices=['x86_64','aarch64'],default='x86_64')
p.add_argument('--sdk-version',choices=RELEASES,default='0.69.1');p.add_argument('--jobs',type=int,default=4)
p.add_argument('--compiler-context',type=Path,help='Reuse compiler wrapper paths from a previous build')
a=p.parse_args()
out=a.evidence.resolve();assert not out.exists();out.mkdir(parents=True)
source_name,expected_commit,android_commit=RELEASES[a.sdk_version]
source=ROOT/'_sources'/source_name;commit=subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip();assert commit==expected_commit
assert subprocess.check_output(['git','-C',str(source),'rev-parse','v'+a.sdk_version+'^{commit}'],text=True).strip()==expected_commit
assert not subprocess.check_output(['git','-C',str(source),'status','--porcelain'],text=True).strip()
adapted=ROOT/'_sources'/source_name.replace('libsignal-','libsignal-ohos-')
assert tomllib.loads((source/'Cargo.toml').read_text())['workspace']['package']['version']==a.sdk_version
compiler_context=a.compiler_context.resolve() if a.compiler_context else out
compiler_context.mkdir(parents=True,exist_ok=True)
if not adapted.exists():shutil.copytree(source,adapted,ignore=shutil.ignore_patterns('.git','target'))
manifest=adapted/'rust/bridge/ffi/Cargo.toml';manifest.write_text((source/'rust/bridge/ffi/Cargo.toml').read_text().replace('crate-type = ["staticlib"]','crate-type = ["cdylib"]'),encoding='utf8')
tools=ROOT.parent/'.tools';rust=tools/'rust-ohos';sdk=Path(os.environ.get('OHOS_NATIVE_SDK') or 'D:/Envs/Huawei/Sdk/default/openharmony/native')
env=os.environ.copy()
for k in ['HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','http_proxy','https_proxy','all_proxy']:env.pop(k,None)
env.update(CARGO_HOME=str(rust/'cargo'),RUSTUP_HOME=str(rust/'rustup'),RUSTUP_TOOLCHAIN='1.100.1-x86_64-pc-windows-gnu',CARGO_NET_GIT_FETCH_WITH_CLI='true',GIT_CONFIG_COUNT='1',GIT_CONFIG_KEY_0='http.proxy',GIT_CONFIG_VALUE_0='',CARGO_BUILD_JOBS=str(a.jobs),CARGO_TARGET_DIR=str(tools/('libsignal-ohos-build-'+a.sdk_version)))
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
host_tools=compiler_context/'host-tools';host_tools.mkdir(exist_ok=True)
assembler=host_tools/'as.exe';assembly_source=out/'host-assembler.rs'
env['PATH']=str(host_tools)+os.pathsep+env['PATH']
assembly_source.write_text(r'''use std::{env,process::Command};
fn main(){let args:Vec<_>=env::args_os().skip(1).filter(|a|a!="--64" && a!="--32").collect();let status=Command::new(env::var_os("LTB_HOST_CLANG").unwrap()).args(["--target=x86_64-w64-windows-gnu","-c","-x","assembler"]).args(args).status().expect("host assembler");std::process::exit(status.code().unwrap_or(1));}''')
subprocess.run([str(rust/'cargo/bin/rustc.exe'),str(assembly_source),'--edition=2021','-C','link-self-contained=yes','-C','linker='+str(rust/'wrappers/host-clang.exe'),'-o',str(assembler)],env=env,check=True)
dllproxy=compiler_context/'host-dlltool.exe';dllsource=out/'host-dlltool.rs'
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
 wrapper=compiler_context/(variable.lower()+'.cmd');wrapper.write_text('@"'+str(sdk/'llvm/bin'/compiler)+'" --target='+a.target+'-linux-ohos --sysroot="'+str(sdk/'sysroot')+'" -D__MUSL__ %*\n');env[variable+'_'+triple.replace('-','_')]=str(wrapper)
env['AR_'+triple.replace('-','_')]=str(sdk/'llvm/bin/llvm-ar.exe')
env['BORING_BSSL_RUST_CPPLIB_'+triple.replace('-','_')]='c++_static'
# This pinned boring-sys calls Env::from_env with host/target reversed.
# Its TARGET fallback still distinguishes cross compilation from host builds.
env['TARGET_BORING_BSSL_RUST_CPPLIB']='c++_static'
env['CXXSTDLIB_'+triple.replace('-','_')]='c++_static'
config=out/'cargo-platform.toml';config.write_text('[target.'+triple+']\nrustflags = '+json.dumps(['-C','link-arg=--target='+a.target+'-linux-ohos','-C','link-arg=--sysroot='+str(sdk/'sysroot'),'-C','link-arg=-fuse-ld=lld','-L','native='+str(sdk/('llvm/lib/'+a.target+'-linux-ohos')),'-C','link-arg=-lc++abi','-C','link-arg=-lunwind'])+'\n')
host=tools/'llvm-mingw-20250305-msvcrt-x86_64'
assert (host/'bin/x86_64-w64-mingw32-clang.exe').exists()
env['CMAKE_GENERATOR']='Ninja'
oh_toolchain=compiler_context/'ohos-toolchain.cmake'
oh_toolchain.write_text('set(OHOS_ARCH '+('arm64-v8a' if a.target=='aarch64' else 'x86_64')+')\nset(OHOS_STL c++_static)\ninclude("'+(sdk/'build/cmake/ohos.toolchain.cmake').as_posix()+'")\n')
env['CMAKE_TOOLCHAIN_FILE_'+triple.replace('-','_')]=str(oh_toolchain)
env['TARGET_CMAKE_TOOLCHAIN_FILE']=str(oh_toolchain)

env['CC_x86_64_pc_windows_gnu']=str(host/'bin/x86_64-w64-mingw32-clang.exe')
env['CXX_x86_64_pc_windows_gnu']=str(host/'bin/x86_64-w64-mingw32-clang++.exe')
env['AR_x86_64_pc_windows_gnu']=str(host/'bin/llvm-ar.exe')
# Keep each platform's headers and CRT separate; OHOS still uses Huawei's SDK.
env['PATH']=str(protoc/'bin')+os.pathsep+str(host/'bin')+os.pathsep+env['PATH']
command=[str(rust/'cargo/bin/cargo.exe'),'--config',str(config),'build','--locked','-p','libsignal-ffi','--features','signal-media','--target',triple]
record={'sourceCommit':commit,'sourceTag':'v'+a.sdk_version,'androidCommit':android_commit,'target':triple,'toolchain':env['RUSTUP_TOOLCHAIN'],'upstreamToolchain':(source/'rust-toolchain').read_text().strip(),'adaptations':['Export the same full FFI and media features as a shared library for NAPI'],'command':command,'compilerContext':str(compiler_context),'agentResult':False,'fullClientParity':False}
with (out/'build.log').open('w',encoding='utf8') as log:result=subprocess.run(command,cwd=adapted,env=env,stdout=log,stderr=subprocess.STDOUT)
record['exitCode']=result.returncode;record['passed']=result.returncode==0
if not result.returncode:
 artifact=Path(env['CARGO_TARGET_DIR'])/triple/'debug/libsignal_ffi.so';dest=out/artifact.name;shutil.copy2(artifact,dest);record['artifact']={'sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),'bytes':dest.stat().st_size,'path':str(dest)}
for rel in ['Cargo.lock','rust/bridge/ffi/Cargo.toml']:
 dest=out/'adapted-sources'/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(adapted/rel,dest)
(out/'report.json').write_text(json.dumps(record,indent=2));print(json.dumps(record));raise SystemExit(result.returncode)
