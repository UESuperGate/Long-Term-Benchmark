"""Bring up the pinned Signal WebRTC source with the real OpenHarmony toolchain.

Release 7871k, based on the previously audited OHOS build adapter.
This is dependency migration, not a claim of microphone/camera or client parity.
The POSIX GN configuration is retained while the compiler targets OHOS musl.
Platform audio/video adapters are separate work; no simulation library is used.
"""
from __future__ import annotations
import argparse, hashlib, json, os, shutil, subprocess, sys
from pathlib import Path
from prepare_webrtc_armvpx import prepare as prepare_armvpx
from ltb_filelock import LOCK_EX, flock, lock_path

ROOT=Path(__file__).resolve().parents[1]
def main():
    if os.name == 'nt':
        import ctypes
        from ctypes import wintypes
        kernel=ctypes.WinDLL('kernel32',use_last_error=True)
        kernel.GetCurrentProcess.restype=wintypes.HANDLE
        kernel.SetPriorityClass.argtypes=[wintypes.HANDLE,wintypes.DWORD]
        assert kernel.SetPriorityClass(kernel.GetCurrentProcess(),0x4000), 'Could not prioritize device UI over this build'
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--target',choices=['x86_64','aarch64'],default='x86_64');parser.add_argument('--compile',action='store_true');parser.add_argument('--jobs',type=int,default=2);args=parser.parse_args();assert args.jobs>0
    evidence=args.evidence.resolve();evidence.mkdir(parents=True,exist_ok=False)
    source=ROOT/'_sources/signal-webrtc-ohos-7871k/src'
    pristine=ROOT/'_sources/signal-webrtc-7871k/src'
    if args.compile:
        for name in ['any','api','duration','empty','field_mask','source_context','struct','timestamp','type','wrappers']:
            for suffix in ('.pb.cc','.pb.h'):
                assert not (source/'third_party/protobuf/src/google/protobuf'/(name+suffix)).exists(), (
                    'Archive host-only generated files before target compilation; full/lite outputs must not mix')
    # gclient's DEPS export is generated configuration, absent from Git.
    deps=(pristine/'DEPS').read_text(encoding='utf8')
    assert "'generate_location_tags': True" in deps
    assert "'android_ndk_version': Str('2@30.0.14608247')" in deps
    (source/'build/config/gclient_args.gni').write_text('# Generated from pinned DEPS\ngenerate_location_tags = true\nandroid_ndk_version = "2@30.0.14608247"\n',encoding='utf8')
    protoc=ROOT.parent/'.tools/protoc-33.0-bootstrap/protoc.exe'
    sdk=Path(os.environ.get('OHOS_NATIVE_SDK') or 'D:/Envs/Huawei/Sdk/default/openharmony/native')
    compiler=ROOT.parent/'.tools/webrtc-clang-7871k'
    assert (compiler/'bin/clang.exe').is_file()
    cpu='x64' if args.target=='x86_64' else 'arm64';triple=args.target+'-linux-ohos'
    toolchain=source/'build/toolchain/ohos';toolchain.mkdir(exist_ok=True)
    quoted=lambda value:json.dumps(value)
    def executable(name):
        if name in ('clang.exe','clang++.exe'):
            return '"'+(compiler/'bin/clang.exe').as_posix()+'"'+(' --driver-mode=g++' if name=='clang++.exe' else '')
        return '"'+(sdk/'llvm/bin'/name).as_posix()+'"'
    text='import("//build/toolchain/gcc_toolchain.gni")\n'
    for target_cpu,target_triple in [('x64','x86_64-linux-ohos'),('arm64','aarch64-linux-ohos')]:
        flags='--target='+target_triple+' --sysroot="'+(sdk/'sysroot').as_posix()+'"'
        compile_flags=flags+' -isystem "'+(sdk/'llvm/include/c++/v1').as_posix()+'"'
        text+='gcc_toolchain("'+target_cpu+'") {\n'
        for key,name in [('cc','clang.exe'),('cxx','clang++.exe'),('ld','clang++.exe'),('ar','llvm-ar.exe'),('nm','llvm-nm.exe'),('readelf','llvm-readelf.exe')]:
            value=(sdk/'llvm/bin'/name).as_posix() if key=='ar' else executable(name)
            if key=='ld': value+=' -fuse-ld="'+(sdk/'llvm/bin/ld.lld.exe').as_posix()+'"'
            text+='  '+key+' = '+quoted(value)+'\n'
        for key in ['extra_cppflags','extra_asmflags','extra_ldflags']:text+='  '+key+' = '+quoted(flags)+'\n'
        # Clang23 is an external compiler: explicitly select Huawei's OHOS
        # libc++ headers (__n1), not its generic host headers (__1). A normal
        # Preserve the old C command verbatim via extra_cflags, but never mix
        # both libc++ header trees in C++'s include_next chain. Never alias ABI
        # symbols. C/ASM commands and their valid cached objects stay unchanged.
        ohos_cxx=sdk/'llvm/include/libcxx-ohos/include/c++/v1'
        assert '#define _LIBCPP_ABI_NAMESPACE __n1' in (ohos_cxx/'__config_site').read_text()
        text+='  extra_cflags = '+quoted('-isystem "'+(sdk/'llvm/include/c++/v1').as_posix()+'"')+'\n'
        text+='  extra_cxxflags = '+quoted('-nostdinc++ -isystem "'+ohos_cxx.as_posix()+'"')+'\n'
        text+='  toolchain_args = {\n    current_cpu = "'+target_cpu+'"\n    current_os = "linux"\n    is_clang = true\n  }\n}\n'
    (toolchain/'BUILD.gn').write_text(text,encoding='utf8')
    output=source/'out'/('ohos-'+args.target);output.mkdir(parents=True,exist_ok=True)
    values={'target_os':'linux','target_cpu':cpu,'custom_toolchain':'//build/toolchain/ohos:'+cpu,'is_clang':True,'clang_base_path':(sdk/'llvm').as_posix(),'is_debug':False,'is_component_build':False,'use_sysroot':False,'use_custom_libcxx':False,'use_custom_libcxx_for_host':False,'clang_use_chrome_plugins':False,'treat_warnings_as_errors':False,'use_glib':False,'use_udev':False,'use_ozone':False,'rtc_use_x11':False,'rtc_use_pipewire':False,'rtc_include_tests':False,'rtc_build_examples':False,'rtc_build_tools':False,'rtc_include_internal_audio_device':False,'rtc_use_h264':False,'use_remoteexec':False,'use_reclient':False,'symbol_level':1}
    rust_root=ROOT.parent/'.tools/rust-ohos/rustup/toolchains/1.100.1-x86_64-pc-windows-gnu'
    rustc=rust_root/'bin/rustc.exe'
    rust_version=subprocess.check_output([str(rustc),'-V'],text=True).strip()
    assert (rust_root/'lib/rustlib'/(args.target+'-unknown-linux-ohos')/'lib').is_dir()
    values.update(rust_sysroot_absolute=rust_root.as_posix(),rustc_version=rust_version,
                  toolchain_supports_rust_thin_lto=False)
    # Keep the real Rust rate tracker and CXX bridge enabled. Map the actual
    # custom compiler's supported ABI triples, not Linux/glibc or MSVC stdlibs.
    rust_config=source/'build/config/rust.gni'
    rust_text=rust_config.read_text(encoding='utf8')
    if '# LTB actual OHOS/GNU Rust triples' not in rust_text:
        marker='if (toolchain_has_rust) {\n  assert(rust_abi_target != "")'
        assert rust_text.count(marker)==1
        rust_text=rust_text.replace(marker,'''# LTB actual OHOS/GNU Rust triples
if (current_toolchain == default_toolchain) {
  if (current_cpu == "arm64") { rust_abi_target = "aarch64-unknown-linux-ohos" }
  if (current_cpu == "x64") { rust_abi_target = "x86_64-unknown-linux-ohos" }
} else if (is_win && current_cpu == "x64") {
  rust_abi_target = "x86_64-pc-windows-gnu"
}
''' + marker)
        rust_config.write_text(rust_text,encoding='utf8')
    triples=source/'build/rust/known-target-triples.txt'
    known=triples.read_text(encoding='utf8')
    supported=set(subprocess.check_output([str(rustc),'--print','target-list'],text=True).splitlines())
    for rust_triple in ['x86_64-unknown-linux-ohos','aarch64-unknown-linux-ohos','x86_64-pc-windows-gnu']:
        assert rust_triple in supported
        if rust_triple not in known.splitlines(): known+='\n'+rust_triple+'\n'
    triples.write_text(known,encoding='utf8')
    proto_file=source/'third_party/protobuf/proto_library.gni'
    proto=proto_file.read_text(encoding='utf8')
    if 'ltb_protoc_path' not in proto:
        proto='declare_args() { ltb_protoc_path = "" }\n'+proto
        marker='_protoc_gen_js_label ='
        proto=proto.replace(marker,'if (ltb_protoc_path != "") { _protoc_path = ltb_protoc_path }\n'+marker,1)
        proto=proto.replace('deps = [ _protoc_label ]','deps = []\n    if (ltb_protoc_path == "") { deps = [ _protoc_label ] }')
        proto_file.write_text(proto,encoding='utf8')
    values['ltb_protoc_path']=protoc.as_posix();values['enable_js_protobuf']=False
    if 'ltb_perfetto_plugins_dir' not in proto:
        proto='declare_args() { ltb_perfetto_plugins_dir = "" }\n'+proto
        marker='        deps += [ _plugin_host_label ]'
        replacement='''        _plugin_name = get_label_info(_plugin_host_label, "name")
        if (ltb_perfetto_plugins_dir != "" && (_plugin_name == "protozero_plugin" || _plugin_name == "cppgen_plugin" || _plugin_name == "protozero_c_plugin")) {
          _plugin_path = ltb_perfetto_plugins_dir + "/" + _plugin_name + ".exe"
        } else {
          deps += [ _plugin_host_label ]
        }'''
        assert proto.count(marker)==1;proto=proto.replace(marker,replacement)
        proto_file.write_text(proto,encoding='utf8')
    values['ltb_perfetto_plugins_dir']=(ROOT.parent/'.tools/webrtc-perfetto-7871k').as_posix()
    compiled_file=source/'build/compiled_action.gni';compiled=compiled_file.read_text(encoding='utf8')
    if 'ltb_nasm_path' not in compiled:
        compiled='declare_args() { ltb_nasm_path = "" }\n'+compiled
        compiled=compiled.replace('deps += [ host_tool ]','if (invoker.tool == "//third_party/nasm" && ltb_nasm_path != "") {\n      host_executable = ltb_nasm_path\n    } else {\n      deps += [ host_tool ]\n    }')
        compiled_file.write_text(compiled,encoding='utf8')
    values['ltb_nasm_path']=(ROOT.parent/'.tools/webrtc-nasm-7871k-mingw/nasm.exe').as_posix()
    clang_file=source/'build/config/clang/BUILD.gn';clang_config=clang_file.read_text(encoding='utf8')
    if 'ltb_ohos_triple' not in clang_config:
        clang_config='declare_args() { ltb_ohos_triple = "" }\n'+clang_config
        clang_config=clang_config.replace('      _clang_lib_dir =', '      if (ltb_ohos_triple != "" && current_toolchain == default_toolchain) { _dir = ltb_ohos_triple }\n      _clang_lib_dir =')
        clang_file.write_text(clang_config,encoding='utf8')
    values['clang_base_path']=compiler.as_posix()
    values['clang_version']='23';values['ltb_ohos_triple']=triple
    if 'ltb_ohos_runtime_lib_dir' not in clang_config:
        clang_config='declare_args() { ltb_ohos_runtime_lib_dir = "" }\n'+clang_config
        marker='      libs = [ "$_clang_lib_dir/$_dir/$_lib_file" ]'
        assert clang_config.count(marker)==1
        clang_config=clang_config.replace(marker,'''      if (ltb_ohos_runtime_lib_dir != "" && current_toolchain == default_toolchain) {
        _clang_lib_dir = ltb_ohos_runtime_lib_dir
      }
''' + marker)
        clang_file.write_text(clang_config,encoding='utf8')
    values['ltb_ohos_runtime_lib_dir']=(sdk/'llvm/lib/clang/15.0.4/lib').as_posix()
    factory_file=source/'ringrtc/rffi/src/peer_connection_factory.cc'
    # 2.72.0 supplies the real Rust Cubeb ADM; the old desktop enum is gone.
    shutil.copyfile(factory_file,evidence/'peer_connection_factory.cc')
    threads=source/'rtc_base/platform_thread_types.cc'
    thread_text=threads.read_text(encoding='utf8')
    if '#if !defined(__OHOS__)\n#include <linux/prctl.h>' not in thread_text:
        assert thread_text.count('#include <linux/prctl.h>')==1
        thread_text=thread_text.replace('#include <linux/prctl.h>',
            '#if !defined(__OHOS__)\n#include <linux/prctl.h>\n#endif')
        threads.write_text(thread_text,encoding='utf8')
    shutil.copyfile(threads,evidence/'platform_thread_types.cc')
    buffer_file=source/'rtc_base/copy_on_write_buffer.cc'
    buffer_text=buffer_file.read_text(encoding='utf8')
    marker='std::make_unique_for_overwrite<uint8_t[]>(size)'
    if marker in buffer_text:
        assert buffer_text.count(marker)==1
        # libc++15 lacks this C++20 helper. Its array overload is exactly
        # unique_ptr<T[]>(new T[n]): preserve default initialization, not zeroing.
        buffer_text=buffer_text.replace(marker,'std::unique_ptr<uint8_t[]>(new uint8_t[size])')
        buffer_file.write_text(buffer_text,encoding='utf8')
    shutil.copyfile(buffer_file,evidence/'copy_on_write_buffer.cc')
    stun_file=source/'api/transport/stun.cc'
    stun_text=stun_file.read_text(encoding='utf8')
    marker='''return std::ranges::equal(
      data.subspan(current_pos + kStunAttributeHeaderSize, mi_attr_size),
      std::span(hmac).first(mi_attr_size));'''
    if marker in stun_text:
        assert stun_text.count(marker)==1
        stun_text=stun_text.replace(marker,'''const auto actual = data.subspan(current_pos + kStunAttributeHeaderSize, mi_attr_size);
  const auto expected = std::span(hmac).first(mi_attr_size);
  return std::equal(actual.begin(), actual.end(), expected.begin(), expected.end());''')
        stun_file.write_text(stun_text,encoding='utf8')
    shutil.copyfile(stun_file,evidence/'stun.cc')
    protobuf_port=source/'third_party/protobuf/src/google/protobuf/port.h'
    protobuf_text=protobuf_port.read_text(encoding='utf8')
    original='''#if !defined(_MSC_VER)
  template <typename T = std::string, bool = (T(), true)>'''
    adapted='''// Huawei libc++15 declares a constexpr string constructor but its
// storage cannot be constinit with Clang23. Use protobuf's existing dynamic
// Init path, preserving its lifetime, alignment and initialization priority.
#if !defined(_MSC_VER) && \\
    !(defined(__OHOS__) && defined(_LIBCPP_VERSION) && _LIBCPP_VERSION <= 15004)
  template <typename T = std::string, bool = (T(), true)>'''
    if adapted not in protobuf_text:
        assert protobuf_text.count(original)==1
        protobuf_text=protobuf_text.replace(original,adapted)
        protobuf_port.write_text(protobuf_text,encoding='utf8')
    shutil.copyfile(protobuf_port,evidence/'protobuf-port.h')
    payload_picker=source/'call/payload_type_picker.cc'
    payload_text=payload_picker.read_text(encoding='utf8')
    lookup='uri_to_id_.find(std::pair{uri, encrypt})'
    if lookup in payload_text:
        assert payload_text.count(lookup)==2
        # libc++15 lacks heterogeneous std::pair comparison. Match the map's
        # owned string key; the complete URI bytes and bool ordering stay equal.
        payload_text=payload_text.replace(lookup,'uri_to_id_.find(std::pair{std::string(uri), encrypt})')
        payload_picker.write_text(payload_text,encoding='utf8')
    shutil.copyfile(payload_picker,evidence/'payload_type_picker.cc')
    compiler_file=source/'build/config/compiler/BUILD.gn';compiler_config=compiler_file.read_text(encoding='utf8')
    compiler_config=compiler_config.replace('if (default_toolchain != "//build/toolchain/cros:target" &&\n        !llvm_android_mainline) {','if (default_toolchain != "//build/toolchain/cros:target" &&\n        !llvm_android_mainline && clang_version != "15.0.4") {')
    compiler_config=compiler_config.replace('if (default_toolchain != "//build/toolchain/cros:target") {', 'if (default_toolchain != "//build/toolchain/cros:target" && clang_version != "15.0.4") {')
    # The final Rust/CMake link still uses Huawei's linker. Keep standard ELF
    # relocations; CREL requires a newer linker and is an object-size option.
    compiler_config=compiler_config.replace('if (is_linux && use_lld && current_cpu != "arm" && current_cpu != "s390x") {',
        'if (is_linux && use_lld && current_cpu != "arm" && current_cpu != "s390x" && current_toolchain != default_toolchain) {')
    compiler_file.write_text(compiler_config,encoding='utf8')
    # The pinned Clang23 supports the upstream ARM vector targets; do not apply
    # the old Clang15 SVE workaround to this newer release without a real error.
    armvpx=None
    if armvpx:values['ltb_ohos_disable_sve']=True
    settings='\n'.join(key+' = '+json.dumps(value) for key,value in values.items())+'\n';(output/'args.gn').write_text(settings,encoding='utf8')
    shutil.copyfile(toolchain/'BUILD.gn',evidence/'toolchain.gn');shutil.copyfile(output/'args.gn',evidence/'args.gn');shutil.copyfile(__file__,evidence/'build-source.py')
    report={'passed':False,'fullClientParity':False,'agentResult':False,'stage':'dependency-build','target':triple,'platformAdaptersComplete':False,'sourceCommit':'4b0e77c26cef9905817a2e78cd60e61bde18afa0','webrtcTag':'7871k','sdkBuildPassed':False,'steps':[]}
    if armvpx:report['armLibvpx']=armvpx
    report['rustToolchain']={'version':rust_version,'root':str(rust_root),'rustcSha256':hashlib.sha256(rustc.read_bytes()).hexdigest()}
    shutil.copyfile(rust_config,evidence/'rust-config.gni')
    shutil.copyfile(proto_file,evidence/'proto_library.gni')
    shutil.copyfile(compiled_file,evidence/'compiled_action.gni')
    shutil.copyfile(clang_file,evidence/'clang-config.gn')
    shutil.copyfile(compiler_file,evidence/'compiler-config.gn')
    env=os.environ.copy();env['PATH']=str(ROOT.parent/'.tools/llvm-mingw-20250305-msvcrt-x86_64/bin')+os.pathsep+str(ROOT.parent/'.tools/depot-tools-webrtc')+os.pathsep+env['PATH'];env['DEPOT_TOOLS_WIN_TOOLCHAIN']='0';env['DEPOT_TOOLS_UPDATE']='0'
    for key in ['HTTP_PROXY','HTTPS_PROXY','ALL_PROXY']:env.pop(key,None)
    revisions={}
    for rel in ['.','build','third_party/abseil-cpp','third_party/protobuf','third_party/nasm','third_party/libvpx/source/libvpx','third_party/boringssl/src','third_party/opus/src','third_party/perfetto']:
        path=pristine/rel
        revisions[rel]=subprocess.check_output(['git','-C',str(path),'rev-parse','HEAD'],env=env,text=True).strip()
    assert revisions['.']==report['sourceCommit']
    report['sourceRevisions']=revisions
    build_lease=None
    try:
        commands=[('timestamp',[sys.executable,str(source/'build/util/lastchange.py'),'--source-dir',str(pristine),'-o',str(source/'build/util/LASTCHANGE')]),('generate',[str(ROOT.parent/'.tools/webrtc-gn-7871k/gn.exe'),'gen',str(output),'--root-pattern=//:webrtc','--script-executable='+sys.executable])]
        if args.compile:commands.append(('compile',[str(sdk/'build-tools/cmake/bin/ninja.exe'),'-C',str(output),'webrtc','-j',str(args.jobs)]))
        for name,command in commands:
            if name=='compile':
                (evidence/'build-wait.json').write_text(json.dumps({'phase':'waiting-for-heavy-build-lease','agentResult':False}),encoding='utf8')
                build_lease=lock_path('long-term-benchmark-android-full-build.lock').open('a+')
                flock(build_lease,LOCK_EX)
                (evidence/'build-wait.json').unlink()
                from webrtc_clang_memory_guard import available_mib
                import time
                while True:
                    free=available_mib()
                    if free is None or free>=1500: break
                    (evidence/'memory-wait.json').write_text(json.dumps({'phase':'waiting-for-host-memory',
                        'availableMiB':free,'minimumMiB':1500,'agentResult':False}),encoding='utf8')
                    time.sleep(2)
                if (evidence/'memory-wait.json').exists(): (evidence/'memory-wait.json').unlink()
            with (evidence/(name+'.log')).open('w',encoding='utf8') as log:result=subprocess.run(command,cwd=source,env=env,stdout=log,stderr=subprocess.STDOUT)
            report['steps'].append({'name':name,'command':command,'exitCode':result.returncode})
            if result.returncode:raise RuntimeError(name+' failed; see '+str(evidence/(name+'.log')))
        report['passed']=True
        report['sdkBuildPassed']=bool(args.compile and (output/'obj/libwebrtc.a').is_file())
        archive=output/'obj/libwebrtc.a'
        if args.compile and archive.exists():
            with archive.open('rb') as archive_stream:digest=hashlib.file_digest(archive_stream,'sha256').hexdigest()
            report['artifact']={'path':str(archive),'bytes':archive.stat().st_size,'sha256':digest}
    except Exception as error:report['error']=str(error);raise
    finally:
        if build_lease:build_lease.close()
        (evidence/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report))
if __name__=='__main__':main()
