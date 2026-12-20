"""Build the pinned binary QR codec with the real OHOS native toolchain."""
from pathlib import Path
import argparse,ctypes,hashlib,json,os,shutil,subprocess,sys

ROOT=Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--encoder-source',type=Path,required=True);p.add_argument('--target',choices=['x86_64','aarch64'],required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False);source=a.source.resolve();adapter=Path(__file__).parent/'native/qr_codec.cpp';lock=Path(__file__).parent/'native/qr_codec_dependency.json';dependency=json.loads(lock.read_text(encoding='utf8'))
core=adapter.with_name('qr_codec_core.hpp');encoder=a.encoder_source.resolve()
report={'passed':False,'kind':'binary-qr-ohos-native-codec-build','target':a.target,'dependency':dependency,'adapterSha256':hashlib.sha256(adapter.read_bytes()).hexdigest(),'coreSha256':hashlib.sha256(core.read_bytes()).hexdigest(),'agentResult':False,'completeTaskPass':False,'fullClientParity':False,'devicePass':False};phase='source-integrity'
try:
 assert subprocess.check_output(['git','-C',str(source),'rev-parse','HEAD'],text=True).strip()==dependency['commit']
 assert not subprocess.check_output(['git','-C',str(source),'diff','--name-only','HEAD'],text=True).strip(),'Dependency source was modified'
 assert subprocess.check_output(['git','-C',str(encoder),'rev-parse','HEAD'],text=True).strip()==dependency['encoder']['commit']
 assert not subprocess.check_output(['git','-C',str(encoder),'diff','--name-only','HEAD'],text=True).strip(),'Encoder source was modified'
 if os.name=='nt':
  from ctypes import wintypes
  kernel=ctypes.windll.kernel32;kernel.GetCurrentProcess.restype=wintypes.HANDLE;kernel.SetPriorityClass.argtypes=[wintypes.HANDLE,wintypes.DWORD];kernel.SetPriorityClass.restype=wintypes.BOOL
  assert kernel.SetPriorityClass(kernel.GetCurrentProcess(),0x4000)
 sdk=Path('C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/native');cmake=sdk/'build-tools/cmake/bin/cmake.exe';ninja=sdk/'build-tools/cmake/bin/ninja.exe';assert cmake.is_file() and ninja.is_file()
 project=out/'project';project.mkdir();shutil.copy2(adapter,project/'qr_codec.cpp');shutil.copy2(lock,out/lock.name);shutil.copy2(source/'LICENSE',out/'ZXing-LICENSE')
 shutil.copy2(core,project/core.name)
 for name in ['qrcodegen.hpp','qrcodegen.cpp']:shutil.copy2(encoder/'cpp'/name,project/name)
 (out/'Nayuki-LICENSE').write_text((encoder/'cpp/qrcodegen.hpp').read_text(encoding='utf8').split('*/',1)[0]+'*/\n',encoding='utf8')
 toolchain=out/'ohos-toolchain.cmake';toolchain.write_text('set(OHOS_ARCH '+('arm64-v8a' if a.target=='aarch64' else 'x86_64')+')\nset(OHOS_STL c++_static)\ninclude("'+(sdk/'build/cmake/ohos.toolchain.cmake').as_posix()+'")\n',encoding='utf8')
 (project/'CMakeLists.txt').write_text('''cmake_minimum_required(VERSION 3.16)
project(ElementXBinaryQr LANGUAGES CXX)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(ZXING_READERS ON CACHE BOOL "" FORCE)
set(ZXING_WRITERS OFF CACHE STRING "" FORCE)
set(ZXING_EXAMPLES OFF CACHE BOOL "" FORCE)
set(ZXING_UNIT_TESTS OFF CACHE BOOL "" FORCE)
set(ZXING_BLACKBOX_TESTS OFF CACHE BOOL "" FORCE)
set(ZXING_PYTHON_MODULE OFF CACHE BOOL "" FORCE)
add_subdirectory("'''+source.as_posix()+'''" zxing)
add_library(elementxqrcode SHARED qr_codec.cpp qrcodegen.cpp)
target_include_directories(elementxqrcode PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}")
target_compile_features(elementxqrcode PRIVATE cxx_std_17)
target_link_libraries(elementxqrcode PRIVATE ZXing::ZXing ace_napi.z)
''',encoding='utf8')
 commands=[[str(cmake),'-S',str(project),'-B',str(out/'build'),'-G','Ninja','-DCMAKE_MAKE_PROGRAM='+str(ninja),'-DCMAKE_TOOLCHAIN_FILE='+str(toolchain),'-DCMAKE_BUILD_TYPE=Release'],[str(cmake),'--build',str(out/'build'),'--parallel','2','--target','elementxqrcode']];report['commands']=commands
 for name,command in zip(['configure','compile'],commands):
  phase=name
  with (out/(name+'.log')).open('w',encoding='utf8') as log:result=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT)
  assert result.returncode==0,name+' failed; see retained log'
 phase='artifact';libraries=list((out/'build').rglob('libelementxqrcode.so'));assert len(libraries)==1
 library=out/'libelementxqrcode.so';shutil.copy2(libraries[0],library);report['artifact']={'path':str(library),'sha256':hashlib.sha256(library.read_bytes()).hexdigest(),'bytes':library.stat().st_size};report['passed']=True
except BaseException as error:report['errorType']=type(error).__name__;report['failedPhase']=phase
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8')
print(json.dumps(report));sys.exit(0 if report['passed'] else 1)
