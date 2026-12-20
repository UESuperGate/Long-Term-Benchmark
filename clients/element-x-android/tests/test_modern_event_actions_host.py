"""Run exact production remote-action code against an ownership-checking ABI stub."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include <cstdint>
#include <memory>
#include <string>
#include <vector>
#include <set>
#include <map>
#include <stdexcept>
#include <iostream>
struct Buffer{uint64_t capacity=0,len=0;uint8_t*data=nullptr;};struct Status{int code=0;};
static uint64_t next_handle=9007199254740999ULL;static std::set<uint64_t>live,futures;static std::set<uint8_t*>buffers;
static uint64_t own(){auto id=next_handle++;live.insert(id);return id;}
static void consume(uint64_t id){if(live.erase(id)!=1)throw std::runtime_error("Bad transferred object");}
static bool fail_clone=false,fail_future=false,fail_create=false;static int lower_count=0,fail_lower_at=0;
static void release_buffer(Buffer value){if(buffers.erase(value.data)!=1)throw std::runtime_error("Bad transferred buffer");delete[]value.data;}
static std::vector<uint8_t> bytes(Buffer value){return {value.data,value.data+value.len};}
static Buffer lower(const std::vector<uint8_t>&value){if(++lower_count==fail_lower_at)throw std::runtime_error("Allocation failure");auto data=new uint8_t[value.size()];std::copy(value.begin(),value.end(),data);buffers.insert(data);return {value.size(),value.size(),data};}
static Buffer lower(const std::string&value){return lower(std::vector<uint8_t>(value.begin(),value.end()));}
static Buffer optional(const std::string&,bool present){if(present)throw std::runtime_error("Unexpected reason");return lower(std::vector<uint8_t>{0});}
static void check(Status value){if(value.code)throw std::runtime_error("SDK status failure");}
struct Object{uint64_t value;std::string type;Object(uint64_t id,const char*t):value(id),type(t){}Object(const Object&)=delete;~Object(){if(value)consume(value);}uint64_t take(){auto id=value;value=0;return id;}uint64_t copy()const{if(fail_clone)throw std::runtime_error("Clone failure");return own();}};
struct State{std::unique_ptr<Object>timeline=std::make_unique<Object>(own(),"timeline");};static auto state=std::make_shared<State>();static auto modern_current_timeline(uint64_t){return state;}
static std::map<uint64_t,std::string>kinds;static bool reaction_added=true;static std::string operation;static std::vector<uint8_t>event_bytes,content_bytes,other_bytes;static uint64_t embedded_handle=0;
static uint64_t make_future(const std::string&kind){auto id=next_handle++;futures.insert(id);kinds[id]=kind;return id;}
struct Future{uint64_t value;Future(uint64_t id,const char*kind):value(id){if(kinds[id]!=kind)throw std::runtime_error("Wrong pinned future kind");}~Future(){futures.erase(value);kinds.erase(value);}void done(){if(fail_future)throw std::runtime_error("SDK async failure");}uint64_t handle(){done();return own();}bool boolean(){done();return reaction_added;}};
static uint64_t create_content(Buffer buffer,Status*status){other_bytes=bytes(buffer);release_buffer(buffer);status->code=fail_create?1:0;return fail_create?0:own();}
static uint64_t create_html(Buffer plain,Buffer formatted,Status*status){other_bytes=bytes(plain);content_bytes=bytes(formatted);release_buffer(plain);release_buffer(formatted);status->code=fail_create?1:0;return fail_create?0:own();}
static uint64_t send_html(uint64_t timeline,uint64_t content){consume(timeline);consume(content);operation="html";return make_future("u64");}
static uint64_t reply(uint64_t timeline,uint64_t content,Buffer id){consume(timeline);consume(content);operation="reply";event_bytes=bytes(id);release_buffer(id);
#if defined(LTB_MATRIX_SDK_260819)
return make_future("u64");
#else
return make_future("void");
#endif
}
static uint64_t edit(uint64_t timeline,Buffer id,Buffer content){consume(timeline);operation="edit";event_bytes=bytes(id);content_bytes=bytes(content);release_buffer(id);release_buffer(content);if(content_bytes.size()!=12)throw std::runtime_error("Bad edit size");embedded_handle=0;for(size_t i=4;i<12;i++)embedded_handle=(embedded_handle<<8)|content_bytes[i];consume(embedded_handle);return make_future("void");}
static uint64_t redact(uint64_t timeline,Buffer id,Buffer reason){consume(timeline);operation="redact";event_bytes=bytes(id);other_bytes=bytes(reason);release_buffer(id);release_buffer(reason);return make_future("void");}
static uint64_t react(uint64_t timeline,Buffer id,Buffer key){consume(timeline);operation="react";event_bytes=bytes(id);other_bytes=bytes(key);release_buffer(id);release_buffer(key);return make_future("i8");}
template<class T>static T symbol(const char*name){std::string value=name;
if(value=="uniffi_matrix_sdk_ffi_fn_func_message_event_content_from_markdown")return reinterpret_cast<T>(&create_content);
if(value=="uniffi_matrix_sdk_ffi_fn_func_message_event_content_from_html")return reinterpret_cast<T>(&create_html);
if(value=="uniffi_matrix_sdk_ffi_fn_method_timeline_send")return reinterpret_cast<T>(&send_html);
if(value=="uniffi_matrix_sdk_ffi_fn_method_timeline_send_reply")return reinterpret_cast<T>(&reply);
if(value=="uniffi_matrix_sdk_ffi_fn_method_timeline_edit")return reinterpret_cast<T>(&edit);
if(value=="uniffi_matrix_sdk_ffi_fn_method_timeline_redact_event")return reinterpret_cast<T>(&redact);
if(value=="uniffi_matrix_sdk_ffi_fn_method_timeline_toggle_reaction")return reinterpret_cast<T>(&react);
throw std::runtime_error("Unexpected symbol");}
PRODUCTION
static unsigned checks=0;static void expect(bool value){checks++;if(!value)throw std::runtime_error("Action check failed "+std::to_string(checks));}
static void released(){expect(live.size()==1&&buffers.empty()&&futures.empty()&&kinds.empty());}
template<class F>static void rejects(F call){bool rejected=false;try{call();}catch(const std::runtime_error&){rejected=true;}expect(rejected);released();}
int main(){try{
 const std::vector<uint8_t>typed{0,0,0,1,0,0,0,3,'$','o','k'};
 modern_reply_message(1,"$ok","reply body");expect(operation=="reply"&&event_bytes==std::vector<uint8_t>({'$','o','k'}));released();
 modern_edit_message(1,"$ok","edited body");expect(operation=="edit"&&event_bytes==typed&&embedded_handle>9007199254740991ULL);expect(std::vector<uint8_t>(content_bytes.begin(),content_bytes.begin()+4)==std::vector<uint8_t>({0,0,0,1}));released();
 modern_redact_message(1,"$ok");expect(operation=="redact"&&event_bytes==typed&&other_bytes==std::vector<uint8_t>({0}));released();
 for(bool added:{false,true}){reaction_added=added;expect(modern_react_message(1,"$ok","+1")==added);expect(operation=="react"&&event_bytes==typed&&other_bytes==std::vector<uint8_t>({'+','1'}));released();}
 for(const std::string id:{"","local-echo","!room:test"}){rejects([&]{modern_reply_message(1,id,"body");});rejects([&]{modern_edit_message(1,id,"body");});rejects([&]{modern_redact_message(1,id);});rejects([&]{modern_react_message(1,id,"+1");});}
 rejects([]{modern_edit_message(1,"$ok","");});rejects([]{modern_reply_message(1,"$ok","");});rejects([]{modern_react_message(1,"$ok","");});
 fail_future=true;rejects([]{modern_reply_message(1,"$ok","body");});rejects([]{modern_edit_message(1,"$ok","body");});rejects([]{modern_redact_message(1,"$ok");});rejects([]{modern_react_message(1,"$ok","+1");});fail_future=false;
 fail_clone=true;rejects([]{modern_reply_message(1,"$ok","body");});rejects([]{modern_edit_message(1,"$ok","body");});rejects([]{modern_redact_message(1,"$ok");});rejects([]{modern_react_message(1,"$ok","+1");});fail_clone=false;
 fail_create=true;rejects([]{modern_reply_message(1,"$ok","body");});rejects([]{modern_edit_message(1,"$ok","body");});fail_create=false;
 for(int allocation=1;allocation<=3;allocation++){lower_count=0;fail_lower_at=allocation;rejects([]{modern_edit_message(1,"$ok","body");});}fail_lower_at=0;
 modern_send_html_message(1,"body","<b>body</b>");expect(operation=="html"&&other_bytes==std::vector<uint8_t>({'b','o','d','y'})&&content_bytes==std::vector<uint8_t>({'<','b','>','b','o','d','y','<','/','b','>'}));released();
 rejects([]{modern_send_html_message(1,"","<b>body</b>");});rejects([]{modern_send_html_message(1,"body","");});
 fail_create=true;rejects([]{modern_send_html_message(1,"body","<b>body</b>");});fail_create=false;
 fail_clone=true;rejects([]{modern_send_html_message(1,"body","<b>body</b>");});fail_clone=false;
 fail_future=true;rejects([]{modern_send_html_message(1,"body","<b>body</b>");});fail_future=false;
 lower_count=0;fail_lower_at=2;rejects([]{modern_send_html_message(1,"body","<b>body</b>");});fail_lower_at=0;
 std::cout<<"{\"passed\":true,\"checks\":"<<checks<<"}\n";return 0;
}catch(const std::exception&error){std::cerr<<error.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--sdk-version',choices=['26.05.6','26.08.19'],required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/native/matrix_event_actions_modern.inc';(out/'production-source.inc').write_bytes(source.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'test.cpp').write_text(CPP.replace('PRODUCTION',source.read_text(encoding='utf8')),encoding='utf8')
report={'passed':False,'sdkVersion':a.sdk_version,'syntheticSdk':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest()}
try:
 own=psutil.Process();own.cpu_affinity([2]);own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 args=[shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')]
 if a.sdk_version=='26.08.19':args.append('-DLTB_MATRIX_SDK_260819')
 with (out/'compile.log').open('w',encoding='utf8') as stream:result=subprocess.run(args,stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=result.returncode;assert result.returncode==0
 result=subprocess.run([str(out/'test.exe')],capture_output=True,text=True);(out/'test.log').write_text(result.stdout+result.stderr,encoding='utf8');report['testExitCode']=result.returncode;assert result.returncode==0;report.update(json.loads(result.stdout))
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
