"""Compile the actual room setting/receipt argument branch against NAPI stubs."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include <cmath>
#include <string>
#include <stdexcept>
#include <iostream>
struct Value{int kind=0;double number=0;std::string text;};
using napi_env=int;using napi_value=Value;static const int napi_ok=0;
static int napi_get_value_double(napi_env,napi_value value,double*out){if(value.kind!=0)return 1;*out=value.number;return 0;}
static std::string string_arg(napi_env,napi_value value){if(value.kind!=1)throw std::runtime_error("Expected string");return value.text;}
struct Work{std::string operation,first,second;bool flag=false;};
static Work parse(const std::string&operation,int count,Value value,bool invalid_room=false,bool invalid_event=false){
 Work work;Work*w=&work;w->operation=operation;int env=0;Value args[5];args[2]=invalid_room?Value{0,1}:Value{1,0,"!owned:test"};
 if(operation=="timelineReadReceipt"){args[3]=invalid_event?Value{0,1}:Value{1,0,"$owned"};args[4]=value;}else args[3]=value;
 if(false){} PRODUCTION_BRANCH return work;
}
static unsigned checks=0;
static void expect(bool value){checks++;if(!value)throw std::runtime_error("Actual room NAPI branch mismatch");}
int main(){try{
 for(const auto&op:{"setRoomUnread","markRoomRead","typingNotice","timelineReadReceipt"}){
  const bool receipt=std::string(op)=="timelineReadReceipt";const int count=receipt?5:4;
  for(int value:{0,1}){auto result=parse(op,count,{0,double(value)});expect(result.flag==bool(value)&&result.first=="!owned:test"&&result.second==(receipt?"$owned":""));}
  for(auto value:{Value{0,-1},Value{0,2},Value{0,.5},Value{0,NAN},Value{0,INFINITY},Value{1,0,"1"},Value{2,1}}){bool rejected=false;try{parse(op,count,value);}catch(const std::runtime_error&){rejected=true;}expect(rejected);}
  for(int wrong:{count-1,count+1}){bool rejected=false;try{parse(op,wrong,{0,1});}catch(const std::runtime_error&){rejected=true;}expect(rejected);}
  bool rejected=false;try{parse(op,count,{0,1},true);}catch(const std::runtime_error&){rejected=true;}expect(rejected);
 }
 bool rejected=false;try{parse("timelineReadReceipt",5,{0,1},false,true);}catch(const std::runtime_error&){rejected=true;}expect(rejected);
 std::cout<<"{\"passed\":true,\"checks\":"<<checks<<"}\n";return 0;
}catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/native/matrix_bridge_modern.cpp';raw=source.read_text(encoding='utf8');start=raw.index('else if(w->operation=="setRoomUnread"',raw.index('static napi_value invoke'));branch=raw[start:raw.index('\n',start)]
(out/'test.cpp').write_text(CPP.replace('PRODUCTION_BRANCH',branch));(out/'production-source.cpp').write_bytes(source.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes())
report={'passed':False,'syntheticNapi':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest()}
try:
 own=psutil.Process();allowed=own.cpu_affinity();own.cpu_affinity([2 if 2 in allowed else allowed[-1]])
 if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 with (out/'compile.log').open('w') as stream:result=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')],stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=result.returncode;assert result.returncode==0
 result=subprocess.run([str(out/'test.exe')],capture_output=True,text=True);report['testExitCode']=result.returncode;assert result.returncode==0;report.update(json.loads(result.stdout))
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
