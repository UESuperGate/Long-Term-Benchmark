"""Build WebRTC's pinned host generators with Windows LLVM-MinGW."""
import argparse,hashlib,json,os,re,subprocess,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SCRIPT_BYTES=Path(__file__).read_bytes()
from ltb_filelock import LOCK_EX, flock, lock_path
def main():
    p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--tool',choices=['protoc','nasm','perfetto'],required=True);p.add_argument('--webrtc-tag',choices=['6834g','7871k'],default='6834g');p.add_argument('--jobs',type=int,default=1);args=p.parse_args();assert 1 <= args.jobs <= 4
    out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    lease=None
    if args.webrtc_tag=='7871k' and args.tool in ('protoc','perfetto'):
        lease=lock_path('ltb-webrtc-host-7871k-protobuf.lock').open('a+')
        flock(lease,LOCK_EX)
    source=ROOT/('_sources/signal-webrtc-ohos-'+args.webrtc_tag+'/src/third_party')/('protobuf' if args.tool=='protoc' else args.tool)
    base=ROOT.parent/'.tools';host=base/'llvm-mingw-20250305-msvcrt-x86_64/bin';cmake=Path(os.environ.get('OHOS_NATIVE_SDK') or 'D:/Envs/Huawei/Sdk/default/openharmony/native')/'build-tools/cmake/bin'
    project=source;build=base/('webrtc-'+args.tool+'-'+args.webrtc_tag+('-mingw' if args.tool=='nasm' else ''));extra=[]
    if args.tool=='nasm':
        config=source/'config/msvc.h';configuration=config.read_text(encoding='utf8')
        if 'LTB LLVM-MinGW host' not in configuration:
            configuration=re.sub(r'#if _MSC_VER >= (\d+)',r'#if _MSC_VER >= \1 || defined(__MINGW32__)',configuration)
            configuration+='\n/* LTB LLVM-MinGW host provides C99 headers and mempcpy. */\n#if defined(__MINGW32__)\n#define HAVE_MEMPCPY 1\n#endif\n'
            config.write_text(configuration,encoding='utf8')
        (out/'host-config.h').write_text(configuration,encoding='utf8')
        project=base/('webrtc-nasm-project-'+args.webrtc_tag);project.mkdir(exist_ok=True)
        text=(source/'nasm_sources.gni').read_text(encoding='utf8');sources=[]
        for name in ['nasmlib_sources','nasm_sources']:sources+=re.findall(r'"([^"]+\.c)"',re.search(r'^'+name+r'\s*=\s*\[([^]]*)\]',text,re.M|re.S)[1])
        cm='cmake_minimum_required(VERSION 3.16)\nproject(nasm_host C)\nadd_executable(nasm\n'+''.join('"'+(source/s).as_posix()+'"\n' for s in sources)+')\ntarget_include_directories(nasm PRIVATE\n'+''.join('"'+(source/d).as_posix()+'"\n' for d in ['.','asm','disasm','include','output','x86','zlib'])+')\ntarget_compile_definitions(nasm PRIVATE HAVE_CONFIG_H)\n'
        (project/'CMakeLists.txt').write_text(cm,encoding='utf8');(out/'CMakeLists.txt').write_text(cm,encoding='utf8')
    elif args.tool=='perfetto':
        project=base/('webrtc-perfetto-project-'+args.webrtc_tag);project.mkdir(exist_ok=True)
        cm='cmake_minimum_required(VERSION 3.16)\nproject(perfetto_host CXX)\nset(CMAKE_CXX_STANDARD 17)\n'
        if args.webrtc_tag == '7871k':
            # Start only after the standalone protoc build finishes. Reuse its
            # complete CMake cache, including 500+ locked protobuf/Abseil files.
            project=base/'webrtc-protoc-project-7871k'
            build=base/'webrtc-protoc-7871k'
            cm='cmake_minimum_required(VERSION 3.22)\nproject(perfetto_host C CXX)\nset(CMAKE_CXX_STANDARD 17)\nset(ABSL_PROPAGATE_CXX_STD ON)\nset(protobuf_INSTALL OFF CACHE BOOL "" FORCE)\nset(protobuf_LOCAL_DEPENDENCIES_ONLY ON CACHE BOOL "" FORCE)\nset(protobuf_BUILD_TESTS OFF CACHE BOOL "" FORCE)\nset(protobuf_WITH_ZLIB OFF CACHE BOOL "" FORCE)\n'
            cm+='add_subdirectory("'+(source.parent/'abseil-cpp').as_posix()+'" absl)\nadd_subdirectory("'+(source.parent/'protobuf').as_posix()+'" protobuf)\n'
        for tool in ['protozero_plugin','cppgen_plugin','protozero_c_plugin']:
            sources=[source/('src/protozero/protoc_plugin/'+tool+'.cc')]+[source/('src/base/'+name+'.cc') for name in ['string_utils','string_view','logging','time','crash_keys']]
            cm+='add_executable('+tool+'\n'+''.join('"'+file.as_posix()+'"\n' for file in sources)+')\n'
            cm+='target_include_directories('+tool+' PRIVATE\n'+''.join('"'+file.as_posix()+'"\n' for file in [source,source/'include',source/'include/perfetto/base/build_configs/bazel',source.parent/'protobuf/src'])+')\n'
            if args.webrtc_tag == '7871k':
                cm+='target_link_libraries('+tool+' PRIVATE protobuf::libprotoc protobuf::libprotobuf ws2_32)\n'
            else:
                cm+='target_link_libraries('+tool+' PRIVATE "'+(base/('webrtc-protoc-'+args.webrtc_tag+'/libprotoc.a')).as_posix()+'" "'+(base/('webrtc-protoc-'+args.webrtc_tag+'/libprotobuf.a')).as_posix()+'" ws2_32)\n'
        cm+='add_custom_target(perfetto DEPENDS protozero_plugin cppgen_plugin protozero_c_plugin)\n'
        (project/'CMakeLists.txt').write_text(cm,encoding='utf8');(out/'CMakeLists.txt').write_text(cm,encoding='utf8')
    else:
        extra=['-Dprotobuf_BUILD_TESTS=OFF','-Dprotobuf_WITH_ZLIB=OFF','-Dprotobuf_BUILD_SHARED_LIBS=OFF']
        if args.webrtc_tag == '7871k':
            project=base/'webrtc-protoc-project-7871k';project.mkdir(exist_ok=True)
            cm='cmake_minimum_required(VERSION 3.22)\nproject(protoc_host C CXX)\nset(CMAKE_CXX_STANDARD 17)\nset(ABSL_PROPAGATE_CXX_STD ON)\nset(protobuf_INSTALL OFF CACHE BOOL "" FORCE)\nset(protobuf_LOCAL_DEPENDENCIES_ONLY ON CACHE BOOL "" FORCE)\n'
            cm+='add_subdirectory("'+(source.parent/'abseil-cpp').as_posix()+'" absl)\n'
            cm+='add_subdirectory("'+source.as_posix()+'" protobuf)\n'
            (project/'CMakeLists.txt').write_text(cm,encoding='utf8');(out/'CMakeLists.txt').write_text(cm,encoding='utf8')
    env=os.environ.copy();env['PATH']=str(host)+os.pathsep+env['PATH'];report={'passed':False,'tool':args.tool,'webrtcTag':args.webrtc_tag,'agentResult':False,'commands':[]}
    try:
        commands=[('configure',[str(cmake/'cmake.exe'),'-S',project.as_posix(),'-B',build.as_posix(),'-G','Ninja','-DCMAKE_MAKE_PROGRAM='+(cmake/'ninja.exe').as_posix(),'-DCMAKE_C_COMPILER='+(host/'clang.exe').as_posix(),'-DCMAKE_CXX_COMPILER='+(host/'clang++.exe').as_posix(),'-DCMAKE_BUILD_TYPE=Release',*extra]),('build',[str(cmake/'cmake.exe'),'--build',str(build),'--target',args.tool,'--parallel',str(args.jobs)])]
        for name,command in commands:
            with (out/(name+'.log')).open('w',encoding='utf8') as log:r=subprocess.run(command,cwd=ROOT,env=env,stdout=log,stderr=subprocess.STDOUT)
            report['commands'].append({'command':command,'exitCode':r.returncode})
            if r.returncode:raise RuntimeError(name+' failed')
        if args.tool=='perfetto':
            fixture=out/'probe.proto';fixture.write_text('syntax="proto2";package probe;message Probe { optional string value=1; }\n',encoding='utf8')
            report['artifacts']=[]
            for tool in ['protozero_plugin','cppgen_plugin','protozero_c_plugin']:
                executable=build/(tool+'.exe')
                plugin_options='guard_strip_prefix=PROBE,guard_add_prefix=LTB_PROBE:' if args.webrtc_tag=='7871k' and tool=='protozero_c_plugin' else ''
                subprocess.run([str(base/('webrtc-protoc-'+args.webrtc_tag+('/protobuf' if args.webrtc_tag=='7871k' else '')+'/protoc.exe')),'--plugin=protoc-gen-check='+str(executable),'--check_out='+plugin_options+str(out),'-I'+str(out),str(fixture)],env=env,check=True)
                report['artifacts'].append({'path':str(executable),'sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),'bytes':executable.stat().st_size})
                if args.webrtc_tag == '7871k':
                    destination=base/'webrtc-perfetto-7871k';destination.mkdir(exist_ok=True)
                    (destination/executable.name).write_bytes(executable.read_bytes())
            assert (out/'probe.pbzero.h').exists() and (out/'probe.gen.h').exists() and (out/'probe.pzc.h').exists()
            report['passed']=True
        else:
            executable=build/(('protobuf/' if args.tool=='protoc' and args.webrtc_tag=='7871k' else '')+args.tool+'.exe');version=subprocess.check_output([str(executable),'--version' if args.tool=='protoc' else '-v'],env=env,text=True)
            report.update(passed=True,version=version.strip(),artifact={'path':str(executable),'sha256':hashlib.sha256(executable.read_bytes()).hexdigest(),'bytes':executable.stat().st_size})
    except Exception as error:report['error']=str(error);raise
    finally:
        report['executedScriptSha256']=hashlib.sha256(SCRIPT_BYTES).hexdigest()
        (out/'report.json').write_text(json.dumps(report,indent=2),encoding='utf8');(out/'build-source.py').write_bytes(SCRIPT_BYTES)
        if lease: lease.close()
    print(json.dumps(report))
if __name__=='__main__':main()
