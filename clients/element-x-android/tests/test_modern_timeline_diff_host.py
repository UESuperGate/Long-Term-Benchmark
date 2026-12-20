"""Exercise actual production vector-diff mutation and owned handle lifetime."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess,time
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include "modern_timeline_value.hpp"
#include <iostream>
#include <functional>
using namespace modern_timeline;
struct ModernTimelineState{std::vector<std::shared_ptr<OwnedHandle>>items;};
PRODUCTION_FUNCTIONS
static std::map<uint64_t,unsigned>freed;
static unsigned checks=0;
static void release(const std::string&symbol,uint64_t value){if(symbol!="uniffi_matrix_sdk_ffi_fn_free_timelineitem"||++freed[value]!=1)std::terminate();}
static Value handle(uint64_t id){Value value;value.kind=Value::Kind::Owned;value.handle=std::make_shared<OwnedHandle>(9007199254740993ULL+id,"uniffi_matrix_sdk_ffi_fn_free_timelineitem",release);return value;}
static Value diff(const char*name){return Value::variant(name,1);}
static void expect(const ModernTimelineState&s,std::initializer_list<uint64_t>ids){if(s.items.size()!=ids.size())throw std::runtime_error("Wrong diff length");size_t i=0;for(auto id:ids)if(s.items[i++]->value!=9007199254740993ULL+id)throw std::runtime_error("Wrong diff identity/order");checks++;}
static void reject(ModernTimelineState&s,Value value){auto before=s.items;bool rejected=false;try{modern_apply_timeline_diff(s,value);}catch(const std::exception&){rejected=true;}if(!rejected||before!=s.items)throw std::runtime_error("Invalid diff mutated timeline or was accepted");checks++;}
int main(){try{ModernTimelineState state;
 {auto d=diff("Append");auto values=Value::sequence();values.items={handle(11),handle(12)};d.fields.emplace("values",values);modern_apply_timeline_diff(state,d);}expect(state,{11,12});
 {auto d=diff("PushFront");d.fields.emplace("value",handle(10));modern_apply_timeline_diff(state,d);}expect(state,{10,11,12});
 {auto d=diff("PushBack");d.fields.emplace("value",handle(13));modern_apply_timeline_diff(state,d);}expect(state,{10,11,12,13});
 {auto d=diff("Insert");d.fields.emplace("index",Value::number(4));d.fields.emplace("value",handle(14));modern_apply_timeline_diff(state,d);}expect(state,{10,11,12,13,14});
 {auto d=diff("Set");d.fields.emplace("index",Value::number(0));d.fields.emplace("value",handle(9));modern_apply_timeline_diff(state,d);}expect(state,{9,11,12,13,14});
 {auto d=diff("Remove");d.fields.emplace("index",Value::number(1));modern_apply_timeline_diff(state,d);}expect(state,{9,12,13,14});
 modern_apply_timeline_diff(state,diff("PopFront"));expect(state,{12,13,14});modern_apply_timeline_diff(state,diff("PopBack"));expect(state,{12,13});
 {auto d=diff("Truncate");d.fields.emplace("length",Value::number(UINT64_MAX));modern_apply_timeline_diff(state,d);}expect(state,{12,13});
 {auto d=diff("Truncate");d.fields.emplace("length",Value::number(1));modern_apply_timeline_diff(state,d);}expect(state,{12});
 {auto d=diff("Reset");auto values=Value::sequence();values.items={handle(21),handle(22)};d.fields.emplace("values",values);modern_apply_timeline_diff(state,d);}expect(state,{21,22});
 // Snapshot copies must retain SDK objects after live clear.
 {auto snapshot=state.items;modern_apply_timeline_diff(state,diff("Clear"));expect(state,{});for(const auto&item:snapshot)if(freed.count(item->value))throw std::runtime_error("Snapshot handle released prematurely");checks++;}
 if(freed.size()!=8)throw std::runtime_error("Owned diff handle leak");checks++;
 reject(state,diff("PopFront"));reject(state,diff("PopBack"));reject(state,diff("Unknown"));reject(state,diff("Append"));
 {auto d=diff("Append");d.fields.emplace("values",Value::record());reject(state,d);}
 {auto d=diff("Remove");d.fields.emplace("index",Value::number(0));reject(state,d);}
 {auto d=diff("Insert");d.fields.emplace("index",Value::number(UINT64_MAX));d.fields.emplace("value",handle(30));reject(state,d);}
 {auto d=diff("Set");d.fields.emplace("index",Value::number(0));d.fields.emplace("value",handle(31));reject(state,d);}
 {auto d=diff("PushBack");d.fields.emplace("value",Value::string("not a handle"));reject(state,d);}
 if(freed.size()!=10)throw std::runtime_error("Rejected diff handle leak");checks++;
 std::cout<<"{\"passed\":true,\"checks\":"<<checks<<",\"exactOwnedHandleReleases\":"<<freed.size()<<"}\n";return 0;
}catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}}
'''
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);p.add_argument('--prepare-only',action='store_true');a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
 source=ROOT/'clients/element-x-android/native/matrix_timeline_modern.inc';text=source.read_text(encoding='utf8');start=text.index('static std::vector<std::shared_ptr<modern_timeline::OwnedHandle>> modern_timeline_items');end=text.index('static void modern_timeline_update',start);functions=text[start:end]
 (out/'test.cpp').write_text(CPP.replace('PRODUCTION_FUNCTIONS',functions),encoding='utf8');shutil.copy2(ROOT/'clients/element-x-android/native/modern_timeline_value.hpp',out/'modern_timeline_value.hpp');shutil.copy2(source,out/source.name);shutil.copy2(Path(__file__),out/'test-source.py')
 report={'passed':False,'prepared':True,'kind':'actual-product-timeline-vector-diff-host','sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'extractedFunctionsSha256':hashlib.sha256(functions.encode()).hexdigest(),'hostProgramSha256':hashlib.sha256((out/'test.cpp').read_bytes()).hexdigest()}
 try:
  if not a.prepare_only:
   own=psutil.Process();own.cpu_affinity([own.cpu_affinity()[-1]])
   if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
   while psutil.virtual_memory().available//1048576<2560:time.sleep(10)
   report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576
   with (out/'compile.log').open('w') as stream:result=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'diff-tests.exe')],stdout=stream,stderr=subprocess.STDOUT)
   report['compileExitCode']=result.returncode;assert result.returncode==0
   result=subprocess.run([str(out/'diff-tests.exe')],capture_output=True,text=True,encoding='utf8');report['testExitCode']=result.returncode;(out/'test.log').write_text(result.stdout+result.stderr,encoding='utf8');assert result.returncode==0
   report['result']=json.loads(result.stdout);report['passed']=True
 finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
