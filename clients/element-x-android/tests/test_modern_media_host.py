"""Exercise real media adapter code with exact records and ownership stubs."""
from pathlib import Path
import argparse,hashlib,json,psutil,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include <cstdint>
#include <memory>
#include <string>
#include <vector>
#include <set>
#include <map>
#include <mutex>
#include <stdexcept>
#include <iostream>
#include <algorithm>
struct Buffer{uint64_t capacity=0,len=0;uint8_t*data=nullptr;};struct Status{int code=0;};
static uint64_t next_handle=9007199254740999ULL;static std::set<uint64_t>live,futures;static std::set<uint8_t*>buffers;
static uint64_t own(){auto id=next_handle++;live.insert(id);return id;}static void consume(uint64_t id){if(live.erase(id)!=1)throw std::runtime_error("Object ownership");}
static void release_buffer(Buffer value){if(buffers.erase(value.data)!=1)throw std::runtime_error("Buffer ownership");delete[]value.data;}
static int lower_count=0,fail_lower_at=0;static Buffer lower(const std::vector<uint8_t>&bytes){if(++lower_count==fail_lower_at)throw std::runtime_error("Allocation failed");auto data=new uint8_t[bytes.size()];std::copy(bytes.begin(),bytes.end(),data);buffers.insert(data);return {bytes.size(),bytes.size(),data};}
static Buffer lower(const std::string&text){return lower(std::vector<uint8_t>(text.begin(),text.end()));}
static std::vector<uint8_t>lift(Buffer value){auto result=std::vector<uint8_t>(value.data,value.data+value.len);release_buffer(value);return result;}
static Buffer optional(const std::string&text,bool present){std::vector<uint8_t>bytes{uint8_t(present)};if(present){uint32_t size=text.size();for(int shift:{24,16,8,0})bytes.push_back(uint8_t(size>>shift));bytes.insert(bytes.end(),text.begin(),text.end());}return lower(bytes);}
static void check(Status status){if(status.code)throw std::runtime_error("SDK status");}
static bool fail_clone=false,fail_future=false,fail_json=false,zero_source=false,zero_file=false,fail_persist=false;static int8_t kept=1;
struct Object{uint64_t value;std::string type;Object(uint64_t id,const char*t):value(id),type(t){}Object(const Object&)=delete;~Object(){if(value)consume(value);}uint64_t take(){auto id=value;value=0;return id;}uint64_t copy()const{if(fail_clone)throw std::runtime_error("Clone failure");return own();}};
static uint64_t clone_client(uint64_t){if(fail_clone)throw std::runtime_error("Client clone failure");return own();}
namespace modern_timeline{struct OwnedHandle{uint64_t value;std::string free_symbol;OwnedHandle():value(own()),free_symbol("uniffi_matrix_sdk_ffi_fn_free_mediasource"){}~OwnedHandle(){consume(value);}};}
struct State{std::mutex mutex;std::map<std::string,std::shared_ptr<modern_timeline::OwnedHandle>>media;};static std::map<uint64_t,std::shared_ptr<State>>modern_timelines;
static uint64_t make_future(){auto id=next_handle++;futures.insert(id);return id;}static std::vector<uint8_t>media_bytes{0,0,0,4,0,17,255,42};
struct Future{uint64_t value;std::string kind;Future(uint64_t id,const char*k):value(id),kind(k){}~Future(){futures.erase(value);}void done(){if(fail_future)throw std::runtime_error("SDK future");}uint64_t handle(){if(kind!="u64")throw std::runtime_error("Wrong file future");done();return zero_file?0:own();}Buffer buffer(){if(kind!="rust_buffer")throw std::runtime_error("Wrong content future");done();return lower(media_bytes);}};
static std::vector<uint8_t>filename_bytes,mime_bytes,temp_bytes,destination_bytes;static std::string json_input;static int8_t cache=-1;static unsigned download_calls=0,persist_calls=0;
static uint64_t from_json(Buffer buffer,Status*status){auto bytes=lift(buffer);json_input=std::string(bytes.begin(),bytes.end());status->code=fail_json?1:0;return fail_json||zero_source?0:own();}
static uint64_t clone_source(uint64_t source,Status*status){if(!live.count(source))throw std::runtime_error("Bad cached source");status->code=fail_clone?1:0;return fail_clone||zero_source?0:own();}
static uint64_t get_content(uint64_t client,uint64_t source){consume(client);consume(source);download_calls++;return make_future();}
static uint64_t get_file(uint64_t client,uint64_t source,Buffer filename,Buffer mime,int8_t use_cache,Buffer temp){consume(client);consume(source);filename_bytes=lift(filename);mime_bytes=lift(mime);temp_bytes=lift(temp);cache=use_cache;download_calls++;return make_future();}
static int8_t persist(uint64_t file,Buffer path,Status*status){consume(file);destination_bytes=lift(path);persist_calls++;status->code=fail_persist?1:0;return kept;}
template<class T>static T symbol(const char*name){std::string value=name;
if(value=="uniffi_matrix_sdk_ffi_fn_constructor_mediasource_from_json")return reinterpret_cast<T>(&from_json);
if(value=="uniffi_matrix_sdk_ffi_fn_clone_mediasource")return reinterpret_cast<T>(&clone_source);
if(value=="uniffi_matrix_sdk_ffi_fn_method_client_get_media_content")return reinterpret_cast<T>(&get_content);
if(value=="uniffi_matrix_sdk_ffi_fn_method_client_get_media_file")return reinterpret_cast<T>(&get_file);
if(value=="uniffi_matrix_sdk_ffi_fn_method_mediafilehandle_persist")return reinterpret_cast<T>(&persist);
throw std::runtime_error("Unexpected symbol");}
BUFFER_GUARD
PRODUCTION
static unsigned checks=0;static void expect(bool value){checks++;if(!value)throw std::runtime_error("Media check "+std::to_string(checks));}
static void released(size_t baseline=0){expect(live.size()==baseline&&buffers.empty()&&futures.empty());}
template<class F>static void rejects(F action,size_t baseline=0){bool rejected=false;try{action();}catch(const std::runtime_error&){rejected=true;}expect(rejected);released(baseline);}
static std::string text(const std::vector<uint8_t>&bytes){return {bytes.begin(),bytes.end()};}
int main(){try{
 const std::string json="{\"url\":\"mxc://owned/test\"}";
 expect(modern_get_media_content(1,json)==std::vector<uint8_t>({0,17,255,42}));expect(json_input==json);released();
 auto original=media_bytes;for(auto invalid:{std::vector<uint8_t>{},std::vector<uint8_t>{0,0,0},std::vector<uint8_t>{0,0,0,0},std::vector<uint8_t>{0,0,0,2,1},std::vector<uint8_t>{0,0,0,1,1,2},std::vector<uint8_t>{255,255,255,255}}){media_bytes=invalid;rejects([&]{modern_get_media_content(1,json);});}media_bytes=original;
 expect(modern_get_media_file(1,json,"image/png","/data/owned/cache","../image:x.png")=="/data/owned/cache/media.bin");expect(cache==0&&text(mime_bytes)=="image/png"&&text(destination_bytes)=="/data/owned/cache/media.bin");expect(filename_bytes==std::vector<uint8_t>({1,0,0,0,9,'m','e','d','i','a','.','b','i','n'}));released();
 expect(modern_get_media_file(1,json,"","/data/owned/cache","")=="/data/owned/cache/media.bin");expect(filename_bytes==std::vector<uint8_t>({0})&&text(mime_bytes)=="application/octet-stream");expect(temp_bytes==std::vector<uint8_t>({1,0,0,0,17,'/','d','a','t','a','/','o','w','n','e','d','/','c','a','c','h','e'}));released();
 for(const std::string&path:std::vector<std::string>{"","relative","/data/../escape","/data/..",std::string("/data\0bad",9)})rejects([&]{modern_get_media_file(1,json,"",path,"file");});
 for(const std::string key:{"","stale-item"})rejects([&]{modern_get_media_content(1,key);});
 auto state=std::make_shared<State>();state->media["owned-item"]=std::make_shared<modern_timeline::OwnedHandle>();modern_timelines[1]=state;
 expect(modern_get_media_content(1,"owned-item")==std::vector<uint8_t>({0,17,255,42}));released(1);
 state->media["owned-item"]->free_symbol="wrong-type";rejects([]{modern_get_media_content(1,"owned-item");},1);state->media["owned-item"]->free_symbol="uniffi_matrix_sdk_ffi_fn_free_mediasource";
 fail_clone=true;rejects([]{modern_get_media_content(1,"owned-item");},1);fail_clone=false;modern_timelines.clear();state.reset();released();
 fail_json=true;rejects([&]{modern_get_media_content(1,json);});fail_json=false;zero_source=true;rejects([&]{modern_get_media_content(1,json);});zero_source=false;
 fail_future=true;rejects([&]{modern_get_media_content(1,json);});rejects([&]{modern_get_media_file(1,json,"","/data/owned/cache","file");});fail_future=false;
 zero_file=true;rejects([&]{modern_get_media_file(1,json,"","/data/owned/cache","file");});zero_file=false;
 for(int8_t value:{int8_t(0),int8_t(2)}){kept=value;rejects([&]{modern_get_media_file(1,json,"","/data/owned/cache","file");});}kept=1;
 fail_persist=true;rejects([&]{modern_get_media_file(1,json,"","/data/owned/cache","file");});fail_persist=false;
 for(int allocation=1;allocation<=5;allocation++){lower_count=0;fail_lower_at=allocation;rejects([&]{modern_get_media_file(1,json,"","/data/owned/cache","file");});}fail_lower_at=0;
 std::cout<<"{\"passed\":true,\"checks\":"<<checks<<"}\n";return 0;
}catch(const std::exception&error){std::cerr<<error.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/native/matrix_media_modern.inc';guard=ROOT/'clients/element-x-android/native/matrix_event_actions_modern.inc';guard_text=guard.read_text(encoding='utf8').split('struct ModernActionBuffer {',1)[1].split('static void modern_require_remote_event',1)[0];guard_text='struct ModernActionBuffer {'+guard_text
(out/'production-source.inc').write_bytes(source.read_bytes());(out/'guard-source.inc').write_bytes(guard.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'test.cpp').write_text(CPP.replace('BUFFER_GUARD',guard_text).replace('PRODUCTION',source.read_text(encoding='utf8')),encoding='utf8')
report={'passed':False,'syntheticSdk':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest()}
try:
 own=psutil.Process();own.cpu_affinity([2]);own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 with (out/'compile.log').open('w',encoding='utf8') as stream:result=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')],stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=result.returncode;assert result.returncode==0
 result=subprocess.run([str(out/'test.exe')],capture_output=True,text=True);(out/'test.log').write_text(result.stdout+result.stderr,encoding='utf8');report['testExitCode']=result.returncode;assert result.returncode==0;report.update(json.loads(result.stdout))
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
