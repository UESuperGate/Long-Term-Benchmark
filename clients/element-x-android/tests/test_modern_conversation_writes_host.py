"""Exercise the actual five production SDK write helpers with owned ABI stubs."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include <cstdint>
#include <memory>
#include <string>
#include <stdexcept>
#include <vector>
#include <set>
#include <map>
#include <iostream>
using Buffer=std::vector<uint8_t>;
struct Status{int code=0;};static void check(Status status){if(status.code)throw std::runtime_error("SDK status failure");}
static Buffer lower(const Buffer&value){return value;}static Buffer lower(const std::string&value){return Buffer(value.begin(),value.end());}
static uint64_t next_handle=9007199254741100ULL;static std::set<uint64_t>live,futures;
static uint64_t own(){auto value=next_handle++;live.insert(value);return value;}
static void consume(uint64_t value){if(live.erase(value)!=1)throw std::runtime_error("Handle consumed twice");}
struct Object{uint64_t value;Object(uint64_t value,const char*):value(value){}~Object(){consume(value);}uint64_t copy(){if(!live.count(value))throw std::runtime_error("Closed SDK object");return own();}};
struct State{std::string room="!owned:test";std::unique_ptr<Object>timeline=std::make_unique<Object>(own(),"timeline");};
static std::shared_ptr<State>state=std::make_shared<State>();
static auto modern_current_timeline(uint64_t){return state;}
static uint64_t modern_room(uint64_t,const std::string&){return own();}
struct Call{std::string method;int flag=0;Buffer receipt,event;};static std::vector<Call>calls;static bool fail_future=false,fail_status=false;
static uint64_t future(){auto value=next_handle++;futures.insert(value);return value;}
struct Future{uint64_t value;Future(uint64_t value,const char*kind):value(value){if(std::string(kind)!="void")throw std::runtime_error("Wrong future type");}~Future(){futures.erase(value);}void done(){if(!futures.erase(value))throw std::runtime_error("Missing SDK future");if(fail_future){fail_future=false;throw std::runtime_error("SDK future failure");}}};
static uint64_t set_unread(uint64_t value,int8_t flag){consume(value);calls.push_back({"unread",flag});return future();}
static uint64_t mark_read(uint64_t value,Buffer receipt){consume(value);calls.push_back({"read",0,receipt});return future();}
static uint64_t send_receipt(uint64_t value,Buffer receipt,Buffer event){consume(value);calls.push_back({"receipt",0,receipt,event});return future();}
static uint64_t typing(uint64_t value,int8_t flag){consume(value);calls.push_back({"typing",flag});return future();}
static void queue(uint64_t value,int8_t flag,Status*status){consume(value);calls.push_back({"queue",flag});status->code=fail_status?1:0;}
template<class T>static T symbol(const char*name){
 std::string method=name;
 if(method=="uniffi_matrix_sdk_ffi_fn_method_room_set_unread_flag")return reinterpret_cast<T>(&set_unread);
 if(method=="uniffi_matrix_sdk_ffi_fn_method_room_mark_as_read")return reinterpret_cast<T>(&mark_read);
 if(method=="uniffi_matrix_sdk_ffi_fn_method_timeline_send_read_receipt")return reinterpret_cast<T>(&send_receipt);
 if(method=="uniffi_matrix_sdk_ffi_fn_method_room_typing_notice")return reinterpret_cast<T>(&typing);
 if(method=="uniffi_matrix_sdk_ffi_fn_method_room_enable_send_queue")return reinterpret_cast<T>(&queue);
 throw std::runtime_error("Unexpected SDK method");
}
PRODUCTION_FUNCTIONS
static unsigned checks=0;static void expect(bool value){checks++;if(!value)throw std::runtime_error("Production write mismatch");}
static void released(){expect(live.size()==1&&futures.empty());}
template<class F>static void rejects(F body){bool rejected=false;try{body();}catch(const std::runtime_error&){rejected=true;}expect(rejected);released();}
int main(){try{
 for(bool enabled:{false,true}){calls.clear();modern_set_room_unread(1,"!owned:test",enabled);expect(calls.size()==1&&calls[0].method=="unread"&&calls[0].flag==enabled);released();}
 for(bool public_receipt:{false,true}){
  const Buffer expected=public_receipt?Buffer{0,0,0,1}:Buffer{0,0,0,2};
  calls.clear();modern_mark_room_read(1,"!owned:test",public_receipt);expect(calls.size()==2&&calls[0].method=="unread"&&calls[0].flag==0&&calls[1].method=="read"&&calls[1].receipt==expected);released();
  calls.clear();modern_send_timeline_receipt(1,"!owned:test","$owned",public_receipt);expect(calls.size()==1&&calls[0].method=="receipt"&&calls[0].receipt==expected&&calls[0].event==Buffer({'$','o','w','n','e','d'}));released();
 }
 for(bool enabled:{false,true}){calls.clear();modern_send_typing_notice(1,"!owned:test",enabled);expect(calls.size()==1&&calls[0].method=="typing"&&calls[0].flag==enabled);released();}
 calls.clear();modern_retry_messages(1);expect(calls.size()==1&&calls[0].method=="queue"&&calls[0].flag==1);released();
 calls.clear();rejects([]{modern_send_timeline_receipt(1,"!other:test","$owned",true);});expect(calls.empty());
 rejects([]{modern_send_timeline_receipt(1,"!owned:test","",true);});expect(calls.empty());
 rejects([]{modern_send_timeline_receipt(1,"!owned:test","local-echo",true);});expect(calls.empty());
 rejects([]{modern_send_typing_notice(1,"!other:test",true);});expect(calls.empty());
 fail_future=true;rejects([]{modern_mark_room_read(1,"!owned:test",true);});expect(calls.size()==1&&calls[0].method=="unread");
 calls.clear();fail_status=true;rejects([]{modern_retry_messages(1);});fail_status=false;
 std::cout<<"{\"passed\":true,\"checks\":"<<checks<<"}\n";return 0;
}catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/native/matrix_timeline_modern.inc';raw=source.read_text();functions=raw[raw.index('static Buffer modern_receipt_type('):]
(out/'test.cpp').write_text(CPP.replace('PRODUCTION_FUNCTIONS',functions));(out/'production-source.inc').write_bytes(source.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes())
report={'passed':False,'syntheticSdkHandles':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest()}
try:
 own_process=psutil.Process();allowed=own_process.cpu_affinity();own_process.cpu_affinity([2 if 2 in allowed else allowed[-1]])
 if os.name=='nt':own_process.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 with (out/'compile.log').open('w') as stream:result=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')],stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=result.returncode;assert result.returncode==0
 result=subprocess.run([str(out/'test.exe')],capture_output=True,text=True);report['testExitCode']=result.returncode;assert result.returncode==0;report.update(json.loads(result.stdout))
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
