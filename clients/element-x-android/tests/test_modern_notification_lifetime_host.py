"""Run actual production settings ownership against counted synthetic handles."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include <cstdint>
#include <map>
#include <string>
#include <stdexcept>
#include <iostream>
struct Status{int8_t code=0;};
static std::map<uint64_t,uint64_t>notification_settings;
static std::map<uint64_t,int>refs;
static unsigned creates=0,clones=0,frees=0,checks=0;
static bool fail_clone=false,fail_create=false;
static void check(Status s){if(s.code)throw std::runtime_error("Synthetic clone rejection");}
static uint64_t clone_client(uint64_t value){return value;}
static uint64_t create(uint64_t client){if(fail_create)throw std::runtime_error("Synthetic creation rejection");auto id=9007199254740993ULL+client;refs[id]++;creates++;return id;}
static uint64_t clone(uint64_t value,Status*status){if(fail_clone){status->code=1;return 0;}if(refs[value]<1)throw std::runtime_error("Cloned a dead handle");refs[value]++;clones++;return value;}
template<class T>static T symbol(const char*name){std::string s(name);if(s=="uniffi_matrix_sdk_ffi_fn_method_client_get_notification_settings")return reinterpret_cast<T>(&create);if(s=="uniffi_matrix_sdk_ffi_fn_clone_notificationsettings")return reinterpret_cast<T>(&clone);throw std::runtime_error("Unexpected production interface");}
struct Future{uint64_t value;Future(uint64_t v,const char*kind):value(v){if(std::string(kind)!="u64")throw std::runtime_error("Wrong future ABI");}uint64_t handle(){return value;}};
struct Object{uint64_t value;Object(uint64_t v,const char*type):value(v){if(std::string(type)!="notificationsettings")throw std::runtime_error("Wrong object type");}~Object(){if(value){if(refs[value]<1)std::terminate();refs[value]--;frees++;}}uint64_t take(){auto result=value;value=0;return result;}};
PRODUCTION_FUNCTIONS
static void expect(bool value){if(!value)throw std::runtime_error("Production lifetime contract failed");checks++;}
int main(){try{
 auto first=modern_notification_settings(1);{Object call(first,"notificationsettings");expect(creates==1&&refs[first]==2);}expect(refs[first]==1);
 {Object call(modern_notification_settings(1),"notificationsettings");expect(call.value==first&&creates==1&&refs[first]==2);}expect(refs[first]==1);
 auto second=modern_notification_settings(2);{Object call(second,"notificationsettings");expect(second!=first&&creates==2);}expect(refs[first]==1&&refs[second]==1);
 fail_clone=true;bool rejected=false;try{modern_notification_settings(1);}catch(const std::runtime_error&){rejected=true;}fail_clone=false;expect(rejected&&refs[first]==1&&notification_settings.at(1)==first);
 modern_close_notification_settings(1);expect(refs[first]==0&&refs[second]==1);auto before=frees;modern_close_notification_settings(1);expect(frees==before);
 modern_close_notification_settings(2);expect(refs[second]==0&&notification_settings.empty());
 fail_create=true;rejected=false;try{modern_notification_settings(3);}catch(const std::runtime_error&){rejected=true;}expect(rejected&&notification_settings.empty());
 expect(clones==3&&frees==5);std::cout<<"{\"passed\":true,\"checks\":"<<checks<<",\"ownedFactoryHandles\":"<<creates<<",\"clones\":"<<clones<<",\"exactReleases\":"<<frees<<"}\n";return 0;
}catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/native/matrix_rooms_modern.inc';raw=source.read_text(encoding='utf8');start=raw.index('static void modern_close_notification_settings');end=raw.index('static std::string modern_notification_rules',start);functions=raw[start:end]
(out/'test.cpp').write_text(CPP.replace('PRODUCTION_FUNCTIONS',functions),encoding='utf8');(out/'production-source.inc').write_bytes(source.read_bytes());(out/'test-source.py').write_bytes(Path(__file__).read_bytes())
report={'passed':False,'kind':'actual-production-notification-handle-lifetime-host','syntheticSdkHandles':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'extractedFunctionsSha256':hashlib.sha256(functions.encode()).hexdigest()}
try:
 own=psutil.Process();allowed=own.cpu_affinity();own.cpu_affinity([2 if 2 in allowed else allowed[-1]])
 if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 with (out/'compile.log').open('w') as stream:result=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')],stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=result.returncode;assert result.returncode==0
 result=subprocess.run([str(out/'test.exe')],capture_output=True,text=True,encoding='utf8');(out/'test.log').write_text(result.stdout+result.stderr,encoding='utf8');report['testExitCode']=result.returncode;assert result.returncode==0;report['result']=json.loads(result.stdout);report['passed']=True
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
