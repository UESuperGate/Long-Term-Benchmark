"""Bring up the pinned Signal WebRTC source with the real OpenHarmony toolchain.

This is dependency migration, not a claim of microphone/camera or client parity.
The POSIX GN configuration is retained while the compiler targets OHOS musl.
Platform audio/video adapters are separate work; no simulation library is used.
"""
from __future__ import annotations
import argparse, hashlib, json, os, shutil, subprocess, sys
from pathlib import Path
from prepare_webrtc_armvpx import prepare as prepare_armvpx

ROOT=Path(__file__).resolve().parents[1]
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--evidence',type=Path,required=True);parser.add_argument('--target',choices=['x86_64','aarch64'],default='x86_64');parser.add_argument('--compile',action='store_true');parser.add_argument('--jobs',type=int,default=2);args=parser.parse_args();assert args.jobs>0
    evidence=args.evidence.resolve();evidence.mkdir(parents=True,exist_ok=False)
    source=ROOT/'_sources/signal-webrtc-ohos-6834g/src'
    protoc=ROOT.parent/'.tools/webrtc-protoc-6834g/protoc.exe'
    sdk=Path(os.environ.get('OHOS_NATIVE_SDK') or 'D:/Envs/Huawei/Sdk/default/openharmony/native')
    cpu='x64' if args.target=='x86_64' else 'arm64';triple=args.target+'-linux-ohos'
    toolchain=source/'build/toolchain/ohos';toolchain.mkdir(exist_ok=True)
    quoted=lambda value:json.dumps(value)
    executable=lambda name:'"'+(sdk/'llvm/bin'/name).as_posix()+'"'
    text='import("//build/toolchain/gcc_toolchain.gni")\n'
    for target_cpu,target_triple in [('x64','x86_64-linux-ohos'),('arm64','aarch64-linux-ohos')]:
        flags='--target='+target_triple+' --sysroot="'+(sdk/'sysroot').as_posix()+'"'
        text+='gcc_toolchain("'+target_cpu+'") {\n'
        for key,name in [('cc','clang.exe'),('cxx','clang++.exe'),('ld','clang++.exe'),('ar','llvm-ar.exe'),('nm','llvm-nm.exe'),('readelf','llvm-readelf.exe')]:text+='  '+key+' = '+quoted((sdk/'llvm/bin'/name).as_posix() if key=='ar' else executable(name))+'\n'
        for key in ['extra_cppflags','extra_asmflags','extra_ldflags']:text+='  '+key+' = '+quoted(flags)+'\n'
        text+='  toolchain_args = {\n    current_cpu = "'+target_cpu+'"\n    current_os = "linux"\n    is_clang = true\n  }\n}\n'
    (toolchain/'BUILD.gn').write_text(text,encoding='utf8')
    output=source/'out'/('ohos-'+args.target);output.mkdir(parents=True,exist_ok=True)
    values={'target_os':'linux','target_cpu':cpu,'custom_toolchain':'//build/toolchain/ohos:'+cpu,'is_clang':True,'clang_base_path':(sdk/'llvm').as_posix(),'is_debug':False,'is_component_build':False,'use_sysroot':False,'use_custom_libcxx':False,'use_custom_libcxx_for_host':False,'clang_use_chrome_plugins':False,'treat_warnings_as_errors':False,'use_glib':False,'use_udev':False,'use_ozone':False,'rtc_use_x11':False,'rtc_use_pipewire':False,'rtc_include_tests':False,'rtc_build_examples':False,'rtc_build_tools':False,'rtc_include_internal_audio_device':False,'rtc_use_h264':False,'use_remoteexec':False,'use_reclient':False,'symbol_level':1}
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
        marker='  } else if (defined(invoker.generator_plugin_script)) {'
        replacement='''    if (ltb_perfetto_plugins_dir != "" && (get_label_info(plugin_host_label, "name") == "protozero_plugin" || get_label_info(plugin_host_label, "name") == "cppgen_plugin" || get_label_info(plugin_host_label, "name") == "protozero_c_plugin")) {
      plugin_path = ltb_perfetto_plugins_dir + "/" + get_label_info(plugin_host_label, "name") + ".exe"
      plugin_host_label = ""
    }
'''+marker
        assert marker in proto;proto=proto.replace(marker,replacement).replace('if (defined(plugin_host_label)) {','if (defined(plugin_host_label) && plugin_host_label != "") {')
        proto_file.write_text(proto,encoding='utf8')
    values['ltb_perfetto_plugins_dir']=(ROOT.parent/'.tools/webrtc-perfetto-6834g').as_posix()
    compiled_file=source/'build/compiled_action.gni';compiled=compiled_file.read_text(encoding='utf8')
    if 'ltb_nasm_path' not in compiled:
        compiled='declare_args() { ltb_nasm_path = "" }\n'+compiled
        compiled=compiled.replace('deps += [ host_tool ]','if (invoker.tool == "//third_party/nasm" && ltb_nasm_path != "") {\n      host_executable = ltb_nasm_path\n    } else {\n      deps += [ host_tool ]\n    }')
        compiled_file.write_text(compiled,encoding='utf8')
    values['ltb_nasm_path']=(ROOT.parent/'.tools/webrtc-nasm-6834g-mingw/nasm.exe').as_posix()
    clang_file=source/'build/config/clang/BUILD.gn';clang_config=clang_file.read_text(encoding='utf8')
    if 'ltb_ohos_triple' not in clang_config:
        clang_config='declare_args() { ltb_ohos_triple = "" }\n'+clang_config
        clang_config=clang_config.replace('      _clang_lib_dir =', '      if (ltb_ohos_triple != "" && current_toolchain == default_toolchain) { _dir = ltb_ohos_triple }\n      _clang_lib_dir =')
        clang_file.write_text(clang_config,encoding='utf8')
    values['clang_version']='15.0.4';values['ltb_ohos_triple']=triple
    factory_file=source/'ringrtc/rffi/src/peer_connection_factory.cc'
    factory=factory_file.read_text(encoding='utf8')
    if 'OHOS uses RingRTC' not in factory:
        for layer in ['kDummyAudio','kPlatformDefaultAudio']:
            original='return AudioDeviceModule::Create(\n          AudioDeviceModule::'+layer+', dependencies.task_queue_factory.get());'
            assert original in factory
            factory=factory.replace(original,'#if defined(__OHOS__)\n        // OHOS uses RingRTC with real OHAudio; these desktop backends are unavailable.\n        return nullptr;\n#else\n        '+original+'\n#endif')
        factory=factory.replace('    dependencies.adm = adm;','    if (!adm) { RTC_LOG(LS_ERROR) << "Requested audio backend unavailable"; return nullptr; }\n    dependencies.adm = adm;')
        factory_file.write_text(factory,encoding='utf8')
    shutil.copyfile(factory_file,evidence/'peer_connection_factory.cc')
    compiler_file=source/'build/config/compiler/BUILD.gn';compiler_config=compiler_file.read_text(encoding='utf8')
    compiler_config=compiler_config.replace('if (default_toolchain != "//build/toolchain/cros:target" &&\n        !llvm_android_mainline) {','if (default_toolchain != "//build/toolchain/cros:target" &&\n        !llvm_android_mainline && clang_version != "15.0.4") {')
    compiler_file.write_text(compiler_config,encoding='utf8')
    armvpx=prepare_armvpx(source,evidence) if args.target=='aarch64' else None
    if armvpx:values['ltb_ohos_disable_sve']=True
    settings='\n'.join(key+' = '+json.dumps(value) for key,value in values.items())+'\n';(output/'args.gn').write_text(settings,encoding='utf8')
    shutil.copyfile(toolchain/'BUILD.gn',evidence/'toolchain.gn');shutil.copyfile(output/'args.gn',evidence/'args.gn');shutil.copyfile(__file__,evidence/'build-source.py')
    report={'passed':False,'fullClientParity':False,'agentResult':False,'stage':'dependency-build','target':triple,'platformAdaptersComplete':False,'sourceCommit':'1ca6659849a56f56a474e036d128644f3b0f3e76','steps':[]}
    if armvpx:report['armLibvpx']=armvpx
    shutil.copyfile(proto_file,evidence/'proto_library.gni')
    shutil.copyfile(compiled_file,evidence/'compiled_action.gni')
    shutil.copyfile(clang_file,evidence/'clang-config.gn')
    shutil.copyfile(compiler_file,evidence/'compiler-config.gn')
    env=os.environ.copy();env['PATH']=str(ROOT.parent/'.tools/llvm-mingw-20250305-msvcrt-x86_64/bin')+os.pathsep+str(ROOT.parent/'.tools/depot-tools-webrtc')+os.pathsep+env['PATH'];env['DEPOT_TOOLS_WIN_TOOLCHAIN']='0';env['DEPOT_TOOLS_UPDATE']='0'
    for key in ['HTTP_PROXY','HTTPS_PROXY','ALL_PROXY']:env.pop(key,None)
    revisions={}
    for rel in ['.','build','third_party/abseil-cpp','third_party/protobuf','third_party/nasm','third_party/libvpx/source/libvpx','third_party/boringssl/src','third_party/opus/src','third_party/perfetto']:
        path=source/rel
        revisions[rel]=subprocess.check_output(['git','-C',str(path),'rev-parse','HEAD'],env=env,text=True).strip()
    assert revisions['.']==report['sourceCommit']
    report['sourceRevisions']=revisions
    try:
        commands=[('timestamp',[sys.executable,str(source/'build/util/lastchange.py'),'--source-dir',str(source),'-o',str(source/'build/util/LASTCHANGE')]),('generate',[str(source/'buildtools/win/gn.exe'),'gen',str(output),'--root-pattern=//:webrtc','--script-executable='+sys.executable])]
        if args.compile:commands.append(('compile',[str(sdk/'build-tools/cmake/bin/ninja.exe'),'-C',str(output),'webrtc','-j',str(args.jobs)]))
        for name,command in commands:
            with (evidence/(name+'.log')).open('w',encoding='utf8') as log:result=subprocess.run(command,cwd=source,env=env,stdout=log,stderr=subprocess.STDOUT)
            report['steps'].append({'name':name,'command':command,'exitCode':result.returncode})
            if result.returncode:raise RuntimeError(name+' failed; see '+str(evidence/(name+'.log')))
        report['passed']=True
        archive=output/'obj/libwebrtc.a'
        if args.compile and archive.exists():report['artifact']={'path':str(archive),'bytes':archive.stat().st_size,'sha256':hashlib.sha256(archive.read_bytes()).hexdigest()}
    except Exception as error:report['error']=str(error);raise
    finally:(evidence/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8')
    print(json.dumps(report))
if __name__=='__main__':main()
