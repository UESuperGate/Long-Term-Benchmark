"""Exercise production typing subscription/callback lifetime with pinned readers."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include <atomic>
#include <exception>
#include <mutex>
#include <set>
#include <iostream>
#include "modern_timeline_value.hpp"
#include "PINNED_READERS"
struct Buffer{std::vector<uint8_t>bytes;uint64_t id=0;};struct Status{int code=0;Buffer error;};
static uint64_t next_buffer=1;static std::set<uint64_t>buffers;
static Buffer transfer(std::vector<uint8_t>bytes){uint64_t id=next_buffer++;buffers.insert(id);return {std::move(bytes),id};}
static std::vector<uint8_t> lift(Buffer buffer){if(buffers.erase(buffer.id)!=1)throw std::runtime_error("Buffer consumed twice");return buffer.bytes;}
static Buffer lower(const std::string&text){return transfer(std::vector<uint8_t>(text.begin(),text.end()));}
static void check(Status status){if(status.code){if(status.error.id)lift(status.error);throw std::runtime_error("SDK failure");}}
static void modern_release_timeline_handle(const std::string&,uint64_t){throw std::runtime_error("Unexpected object inside string sequence");}
static std::string json_escape(const std::string&text){return "\""+text+"\"";}
static void modern_typing_callback_free(uint64_t);
static uint64_t next_handle=9007199254741200ULL;static std::map<uint64_t,unsigned>references;
struct Task{std::vector<uint64_t>callbacks;};static std::map<uint64_t,Task>tasks;
static uint64_t own(){uint64_t value=next_handle++;references.emplace(value,1);return value;}
static void release(uint64_t value){auto found=references.find(value);if(found==references.end()||!found->second)throw std::runtime_error("Invalid owned handle");if(--found->second)return;auto task=tasks.find(value);if(task!=tasks.end()){for(auto callback:task->second.callbacks)modern_typing_callback_free(callback);tasks.erase(task);}references.erase(found);}
struct Object{uint64_t value;Object(uint64_t value,const char*):value(value){}~Object(){if(value)release(value);}uint64_t copy(){if(!references.count(value))throw std::runtime_error("Copy closed handle");references[value]++;return value;}};
static uint64_t modern_room(uint64_t,const std::string&){return own();}
static unsigned initialized=0,subscribed=0,canceled=0;static bool fail_subscribe=false,zero_subscribe=false,fail_cancel=false;
static void initialize(void*){initialized++;}
static uint64_t subscribe(uint64_t room,uint64_t callback,Status*status){release(room);subscribed++;if(fail_subscribe){modern_typing_callback_free(callback);status->code=1;return 0;}if(zero_subscribe){modern_typing_callback_free(callback);return 0;}uint64_t task=own();tasks.emplace(task,Task{{callback}});return task;}
static void cancel(uint64_t task,Status*status){release(task);canceled++;if(fail_cancel){status->code=1;return;}auto found=tasks.find(task);if(found==tasks.end())throw std::runtime_error("Cancel missing task");for(auto callback:found->second.callbacks)modern_typing_callback_free(callback);found->second.callbacks.clear();}
template<class T>static T symbol(const char*name){std::string method=name;if(method=="uniffi_matrix_sdk_ffi_fn_init_callback_vtable_typingnotificationslistener")return reinterpret_cast<T>(&initialize);if(method=="uniffi_matrix_sdk_ffi_fn_method_room_subscribe_to_typing_notifications")return reinterpret_cast<T>(&subscribe);if(method=="uniffi_matrix_sdk_ffi_fn_method_taskhandle_cancel")return reinterpret_cast<T>(&cancel);throw std::runtime_error("Unknown typing SDK call");}
#include "matrix_typing_modern.inc"
struct ModernTimelineState{std::mutex mutex;std::unique_ptr<Object>task;bool closed=false;std::vector<int>items,media;};
static std::map<uint64_t,std::shared_ptr<ModernTimelineState>>modern_timelines;
PRODUCTION_CLOSE_TIMELINE
static unsigned checks=0;static void expect(bool value){checks++;if(!value)throw std::runtime_error("Typing lifecycle mismatch");}
static std::vector<uint8_t> sequence(const std::vector<std::string>&users){std::vector<uint8_t>bytes;auto number=[&](uint32_t value){for(int shift:{24,16,8,0})bytes.push_back(uint8_t(value>>shift));};number(users.size());for(const auto&user:users){number(user.size());bytes.insert(bytes.end(),user.begin(),user.end());}return bytes;}
static void deliver(uint64_t callback,const std::vector<std::string>&users){Status status{};modern_typing_update(callback,transfer(sequence(users)),nullptr,&status);expect(status.code==0&&buffers.empty());}
template<class F>static void rejects(F body){bool rejected=false;try{body();}catch(const std::runtime_error&){rejected=true;}expect(rejected);}
static uint64_t callback_for(uint64_t client){auto task=modern_typing.at(client)->task->value;return tasks.at(task).callbacks.at(0);}
static void clean(){expect(modern_typing.empty()&&modern_typing_callbacks.empty()&&references.empty()&&tasks.empty()&&buffers.empty());}
int main(){try{
 expect(modern_typing_users(1,"!one:test")=="[]");expect(initialized==1&&subscribed==1);uint64_t first=callback_for(1);
 expect(modern_typing_users(1,"!one:test")=="[]"&&subscribed==1);
 deliver(first,{"@alice:test","@bob:test"});expect(modern_typing_users(1,"!one:test")=="[\"@alice:test\",\"@bob:test\"]");
 expect(modern_typing_users(2,"!two:test")=="[]"&&initialized==1&&subscribed==2);uint64_t second=callback_for(2);
 deliver(second,{"@carol:test"});expect(modern_typing_users(1,"!one:test")=="[\"@alice:test\",\"@bob:test\"]");expect(modern_typing_users(2,"!two:test")=="[\"@carol:test\"]");
 auto retained=modern_typing.at(1);uint64_t late=modern_typing_callback_clone(first);expect(late&&late!=first);modern_close_typing(1);expect(retained->closed&&retained->users.empty());
 deliver(late,{"@stale:test"});expect(retained->users.empty());modern_typing_callback_free(late);retained.reset();
 deliver(first,{"@unknown:test"});expect(!modern_typing.count(1));expect(modern_typing_callback_clone(first)==0);
 deliver(second,{});expect(modern_typing_users(2,"!two:test")=="[]");
 Status malformed{};modern_typing_update(second,transfer({0,0,0,1,0,0,0,5,'a'}),nullptr,&malformed);expect(malformed.code==2);expect(!lift(malformed.error).empty()&&buffers.empty());rejects([]{modern_typing_users(2,"!two:test");});
 fail_cancel=true;rejects([]{modern_close_typing(2);});fail_cancel=false;clean();modern_close_typing(2);clean();
 fail_subscribe=true;rejects([]{modern_typing_users(3,"!three:test");});fail_subscribe=false;clean();
 zero_subscribe=true;rejects([]{modern_typing_users(3,"!three:test");});zero_subscribe=false;clean();
 expect(modern_typing_users(3,"!three:test")=="[]");uint64_t old=callback_for(3);deliver(old,{"@old:test"});
 expect(modern_typing_users(3,"!new:test")=="[]");expect(!modern_typing_callbacks.count(old)&&modern_typing.at(3)->room=="!new:test");
 modern_close_typing(3);clean();expect(canceled==4);
 expect(modern_typing_users(4,"!four:test")=="[]");auto timeline=std::make_shared<ModernTimelineState>();uint64_t task=own();tasks.emplace(task,Task{});timeline->task=std::make_unique<Object>(task,"taskhandle");timeline->items.push_back(1);timeline->media.push_back(1);modern_timelines.emplace(4,timeline);
 fail_cancel=true;rejects([]{modern_close_timeline(4);});fail_cancel=false;expect(modern_timelines.empty()&&modern_typing.empty()&&timeline->closed&&timeline->items.empty()&&timeline->media.empty());timeline.reset();clean();expect(canceled==6);
 modern_close_timeline(4);clean();
 std::cout<<"{\"passed\":true,\"checks\":"<<checks<<"}\n";return 0;
}catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--sdk-version',choices=['26.05.6','26.08.19'],required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
native=ROOT/'clients/element-x-android/native';reader='modern_timeline_readers_'+('260819' if a.sdk_version=='26.08.19' else '26056')+'.inc';names=['matrix_typing_modern.inc','modern_timeline_value.hpp',reader]
for name in names:shutil.copy2(native/name,out/name)
timeline=native/'matrix_timeline_modern.inc';raw=timeline.read_text();close=raw[raw.index('static void modern_close_timeline('):raw.index('static std::shared_ptr<ModernTimelineState> modern_current_timeline(')]
(out/'test.cpp').write_text(CPP.replace('PINNED_READERS',reader).replace('PRODUCTION_CLOSE_TIMELINE',close));(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'timeline-source.inc').write_bytes(timeline.read_bytes())
report={'passed':False,'sdkVersion':a.sdk_version,'syntheticSdkHandles':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionTimelineCloseIncluded':True,'sourceSha256':{name:hashlib.sha256((native/name).read_bytes()).hexdigest() for name in names+['matrix_timeline_modern.inc']}}
try:
 own_process=psutil.Process();allowed=own_process.cpu_affinity();own_process.cpu_affinity([2 if 2 in allowed else allowed[-1]])
 if os.name=='nt':own_process.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 with (out/'compile.log').open('w') as stream:result=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')],stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=result.returncode;assert result.returncode==0
 result=subprocess.run([str(out/'test.exe')],capture_output=True,text=True);report['testExitCode']=result.returncode;(out/'test-stderr.txt').write_text(result.stderr);assert result.returncode==0;report.update(json.loads(result.stdout))
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
