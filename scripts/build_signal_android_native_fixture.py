"""Build the pinned, explicitly fixture-bound Android JNI; never install it."""
from pathlib import Path
import argparse, hashlib, json, os, shutil, subprocess, time
from ltb_filelock import LOCK_EX, flock, lock_path
from webrtc_clang_memory_guard import available_mib
from prepare_signal_android_native_fixture import RELEASES

ROOT = Path(__file__).resolve().parents[1]


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def main():
    if os.name=='nt':
        import ctypes
        from ctypes import wintypes
        kernel=ctypes.WinDLL('kernel32',use_last_error=True)
        kernel.GetCurrentProcess.restype=wintypes.HANDLE
        kernel.SetPriorityClass.argtypes=[wintypes.HANDLE,wintypes.DWORD]
        assert kernel.SetPriorityClass(kernel.GetCurrentProcess(),0x4000), 'Could not prioritize device UI over this build'
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--project',type=Path,required=True)
    p.add_argument('--evidence',type=Path,required=True)
    p.add_argument('--prepare-only',action='store_true')
    p.add_argument('--include-testing',action='store_true',help='Also build the real JNI testing superset preferred by upstream Native.kt')
    a=p.parse_args();project=a.project.resolve();out=a.evidence.resolve()
    assert project.is_relative_to(ROOT/'work') and not out.exists()
    binding=json.loads((project/'ltb-controlled-network-binding.json').read_text())
    assert binding['prepared'] and not binding['cryptoChanged'] and not binding['tlsVerificationDisabled']
    assert digest(project/'rust/net/src/env.rs')==binding['adaptedEnvSha256']
    assert digest(project/'rust/net/res/ltb-fixture-root.der')==binding['certificateDerSha256']
    version=binding['sdkVersion'];code=version.replace('.','')
    source=ROOT/'_sources'/('libsignal-v'+code)
    assert binding['sourceCommit']==RELEASES[version][1]
    assert subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip()==binding['sourceCommit']
    assert not subprocess.check_output(['git','-C',str(source),'status','--porcelain'],text=True).strip()
    tracked=subprocess.check_output(['git','-C',str(source),'ls-files','-z']).decode('utf8').split('\0')
    def verify_source_closure():
        rows=[]
        for relative in sorted(filter(None,tracked)):
            original=source/relative; adapted=project/relative
            expected=binding['adaptedEnvSha256'] if relative=='rust/net/src/env.rs' else digest(original)
            actual=digest(adapted)
            assert actual==expected, 'Unapproved source change: '+relative
            rows.append(dict(path=relative,sha256=actual))
        return rows
    closure=verify_source_closure()
    context=ROOT/'audits/native_dependency_migration_20261210'/('libsignal-'+code+'-x86-20261216-v1')
    if not context.is_dir():
        context=ROOT/'audits/native_dependency_migration_20261210/libsignal-01030-x86-20261216-v1'
    tools=ROOT.parent/'.tools';rust=tools/'rust-ohos'
    host=tools/'llvm-mingw-20250305-msvcrt-x86_64'
    ndk=ROOT/'work/signal-android-build-tools/sdk/ndk/28.0.13004108'
    llvm=ndk/'toolchains/llvm/prebuilt/windows-x86_64'
    sdk=Path('D:/Envs/Huawei/Sdk/default/openharmony/native')
    toolchain=rust/'rustup/toolchains/1.100.1-x86_64-pc-windows-gnu'
    assert (llvm/'bin/clang.exe').is_file()
    assert (context/'rustc-host-proxy.exe').is_file()
    assert (toolchain/'lib/rustlib/x86_64-linux-android/lib').is_dir()
    script=(project/'java/build_jni.sh').read_text()
    assert 'ANDROID_MIN_SDK_VERSION=23' in script
    assert 'static:-bundle=c++' in script
    out.mkdir(parents=True);shutil.copyfile(__file__,out/'executed-script.py')
    (out/'verified-source-files.json').write_text(json.dumps(closure,indent=2))
    env=os.environ.copy()
    for k in ('HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','http_proxy','https_proxy','all_proxy'):env.pop(k,None)
    env.update(CARGO_HOME=str(rust/'cargo'),RUSTUP_HOME=str(rust/'rustup'),
        RUSTUP_TOOLCHAIN='1.100.1-x86_64-pc-windows-gnu',CARGO_BUILD_JOBS='1',
        CARGO_TARGET_DIR=str(tools/('libsignal-android-fixture-'+version)),
        CARGO_NET_GIT_FETCH_WITH_CLI='true',GIT_CONFIG_COUNT='1',GIT_CONFIG_KEY_0='http.proxy',GIT_CONFIG_VALUE_0='',
        PROTOC=str(tools/'protoc-29.3/bin/protoc.exe'),LIBCLANG_PATH=str(sdk/'llvm/bin'),
        ANDROID_NDK_HOME=str(ndk),ANDROID_NDK_ROOT=str(ndk),ANDROID_PLATFORM='android-23',
        RUSTC_WRAPPER=str(context/'rustc-host-proxy.exe'),
        CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER=str(rust/'wrappers/host-clang.exe'),
        LTB_HOST_CLANG=str(sdk/'llvm/bin/clang.exe'),
        LTB_HOST_CRT=str(toolchain/'lib/rustlib/x86_64-pc-windows-gnu/lib/self-contained'),
        LTB_DLLTOOL_REAL=str(toolchain/'lib/rustlib/x86_64-pc-windows-gnu/bin/self-contained/dlltool.exe'),
        LTB_HOST_AS=str(context/'host-tools/as.exe'),LTB_HOST_DLLTOOL=str(context/'host-dlltool.exe'),
        CC_x86_64_pc_windows_gnu=str(host/'bin/x86_64-w64-mingw32-clang.exe'),
        CXX_x86_64_pc_windows_gnu=str(host/'bin/x86_64-w64-mingw32-clang++.exe'),
        AR_x86_64_pc_windows_gnu=str(host/'bin/llvm-ar.exe'),
        CMAKE_GENERATOR='Ninja',BORING_BSSL_RUST_CPPLIB='static:-bundle=c++',
        TARGET_BORING_BSSL_RUST_CPPLIB='static:-bundle=c++')
    env['PATH']=os.pathsep.join(map(str,[context/'host-tools',rust/'wrappers',rust/'cargo/bin',
        host/'bin',tools/'protoc-29.3/bin',toolchain/'lib/rustlib/x86_64-pc-windows-gnu/bin/self-contained',
        sdk/'build-tools/cmake/bin',sdk/'build-tools',llvm/'bin',Path('C:/Program Files/Git/usr/bin')]))+os.pathsep+env['PATH']
    triple='x86_64-linux-android';stem=triple.replace('-','_')
    for name,compiler in [('CC','clang.exe'),('CXX','clang++.exe')]:
        wrapper=out/(name.lower()+'.cmd')
        wrapper.write_text('@"'+str(llvm/'bin'/compiler)+'" --target=x86_64-linux-android23 %*\n')
        env[name+'_'+stem]=str(wrapper)
    env['AR_'+stem]=str(llvm/'bin/llvm-ar.exe')
    # Link via the real Clang binary, with the same API 23 target as upstream.
    env['CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER']=str(llvm/'bin/clang.exe')
    config=out/'cargo-platform.toml'
    flags=['--cfg','aes_armv8','--cfg','tokio_unstable','--cfg','curve25519_dalek_bits="64"',
           '-C','link-arg=--target=x86_64-linux-android23']
    config.write_text('[target.'+triple+']\nrustflags = '+json.dumps(flags)+'\n')
    command=[str(rust/'cargo/bin/cargo.exe'),'--config',str(config),'build','--locked',
             '-p','libsignal-jni','--target',triple]
    if a.include_testing: command.extend(['-p','libsignal-jni-testing'])
    report=dict(passed=False,prepared=True,buildStarted=False,agentResult=False,
        fullClientParity=False,fullApplicationVersionBound=False,kind='controlled-Android-JNI',
        binding=binding,command=command,ndk='28.0.13004108',androidMinSdk=23,
        profile='debug; real JNI and dependencies',target=triple,includeTesting=a.include_testing)
    (out/'report.json').write_text(json.dumps(report,indent=2))
    if a.prepare_only:
        print(json.dumps(report));return
    with lock_path('long-term-benchmark-android-full-build.lock').open('a+') as lease:
        print('Waiting for the shared full build reservation',flush=True);flock(lease,LOCK_EX)
        while (available_mib() or 4096)<2500:time.sleep(10)
        assert verify_source_closure()==closure, 'Source changed while waiting for the build reservation'
        report['buildStarted']=True
        (out/'report.json').write_text(json.dumps(report,indent=2))
        with (out/'build.log').open('w',encoding='utf8') as log:
            result=subprocess.run(command,cwd=project,env=env,stdout=log,stderr=subprocess.STDOUT)
        report.update(exitCode=result.returncode,passed=result.returncode==0)
        if report['passed']:
            artifact=Path(env['CARGO_TARGET_DIR'])/triple/'debug/libsignal_jni.so'
            dest=out/artifact.name;shutil.copyfile(artifact,dest)
            report['artifact']=dict(path=str(dest),sha256=digest(dest),bytes=dest.stat().st_size)
            if a.include_testing:
                testing=artifact.with_name('libsignal_jni_testing.so')
                testing_dest=out/testing.name;shutil.copyfile(testing,testing_dest)
                report['testingArtifact']=dict(path=str(testing_dest),sha256=digest(testing_dest),bytes=testing_dest.stat().st_size)
        (out/'report.json').write_text(json.dumps(report,indent=2))
        print(json.dumps(report));raise SystemExit(result.returncode)


if __name__=='__main__':main()
