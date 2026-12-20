"""Compile the actual file/image NAPI branch, including NaN-safe numeric limits."""
from pathlib import Path
import argparse,hashlib,json,psutil,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include <cmath>
#include <cstdint>
#include <string>
#include <stdexcept>
#include <iostream>
struct Value{int kind=0;double number=0;std::string text;};using napi_env=int;using napi_value=Value;static const int napi_ok=0;
static int napi_get_value_double(napi_env,napi_value value,double*out){if(value.kind)return 1;*out=value.number;return 0;}
static std::string string_arg(napi_env,napi_value value){if(value.kind!=1)throw std::runtime_error("Expected string");return value.text;}
struct Work{std::string operation,first,second,third;uint64_t size=0,width=0,height=0;};
static Work parse(const std::string&operation,int count,Value size,Value width={0,2},Value height={0,3},int bad_string=-1){
 Work value;auto w=&value;w->operation=operation;int env=0;Value args[8];args[2]={1,0,"/owned/path"};args[3]={1,0,"image/png"};
 if(operation=="sendImage"){args[4]=width;args[5]=height;args[6]=size;args[7]={1,0,"caption"};}else args[4]=size;
 if(bad_string>=0)args[bad_string]={0,1};
 if(false){} PRODUCTION_BRANCH
 return value;
}
static unsigned checks=0;static void expect(bool value){checks++;if(!value)throw std::runtime_error("Actual upload argument mismatch");}
template<class F>static void rejects(F action){bool rejected=false;try{action();}catch(const std::runtime_error&){rejected=true;}expect(rejected);}
int main(){try{
 for(const std::string operation:{"sendFile","sendImage"}){
  const int count=operation=="sendImage"?8:5;
  for(double size:{1.0,16777216.0}){auto value=parse(operation,count,{0,size});expect(value.size==uint64_t(size)&&value.first=="/owned/path"&&value.second=="image/png");if(operation=="sendImage")expect(value.width==2&&value.height==3&&value.third=="caption");}
  for(auto bad:{Value{0,0},Value{0,-1},Value{0,.5},Value{0,16777217},Value{0,NAN},Value{0,INFINITY},Value{1,0,"4"},Value{2,1}})rejects([&]{parse(operation,count,bad);});
  for(int wrong:{count-1,count+1})rejects([&]{parse(operation,wrong,{0,4});});
  for(int bad:{2,3})rejects([&]{parse(operation,count,{0,4},{0,2},{0,3},bad);});
 }
 for(double value:{1.0,65535.0}){auto result=parse("sendImage",8,{0,4},{0,value},{0,value});expect(result.width==uint64_t(value)&&result.height==uint64_t(value));}
 for(auto bad:{Value{0,0},Value{0,-1},Value{0,.5},Value{0,65536},Value{0,NAN},Value{0,INFINITY},Value{1,0,"2"},Value{2,1}}){rejects([&]{parse("sendImage",8,{0,4},bad,{0,3});});rejects([&]{parse("sendImage",8,{0,4},{0,2},bad);});}
 rejects([]{parse("sendImage",8,{0,4},{0,2},{0,3},7);});
 std::cout<<"{\"passed\":true,\"checks\":"<<checks<<"}\n";return 0;
}catch(const std::exception&error){std::cerr<<error.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/native/matrix_bridge_modern.cpp';raw=source.read_text(encoding='utf8');assert 'size_t count=8;napi_value args[8]' in raw
start=raw.index('else if(w->operation=="sendFile"',raw.index('static napi_value invoke'));end=raw.index('else if(w->operation=="getMediaFile"',start);branch=raw[start:end]
(out/'test.cpp').write_text(CPP.replace('PRODUCTION_BRANCH',branch),encoding='utf8');(out/'production-source.cpp').write_bytes(source.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes())
report={'passed':False,'syntheticNapi':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest()}
try:
 own=psutil.Process();own.cpu_affinity([2]);own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 with (out/'compile.log').open('w',encoding='utf8') as stream:result=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')],stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=result.returncode;assert result.returncode==0
 result=subprocess.run([str(out/'test.exe')],capture_output=True,text=True);(out/'test.log').write_text(result.stdout+result.stderr,encoding='utf8');report['testExitCode']=result.returncode;assert result.returncode==0;report.update(json.loads(result.stdout))
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
