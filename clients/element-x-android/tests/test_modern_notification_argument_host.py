"""Compile the actual notification argument branch against strict NAPI stubs."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include <cmath>
#include <string>
#include <stdexcept>
#include <iostream>
struct Value {int kind;double number;};
using napi_env=int;using napi_value=Value;static const int napi_ok=0;
static int napi_get_value_double(napi_env,napi_value value,double*out){if(value.kind!=0)return 1;*out=value.number;return 0;}
struct Work{std::string operation;bool flag=false;};
static bool parse(const std::string&operation,int count,Value value){Work work;Work*w=&work;w->operation=operation;int env=0;Value args[3]={{},{},value};if(false){} PRODUCTION_BRANCH return w->flag;}
static unsigned checks=0;
static void expect(bool value){checks++;if(!value)throw std::runtime_error("Actual NAPI branch mismatch");}
int main(){try{
for(const auto&op:{"setRoomMentionEnabled","setInviteForMeEnabled"}){
 expect(!parse(op,3,{0,0}));expect(parse(op,3,{0,1}));
 for(auto value:{Value{0,-1},Value{0,2},Value{0,.5},Value{0,NAN},Value{0,INFINITY},Value{1,1},Value{2,1}}){bool rejected=false;try{parse(op,3,value);}catch(const std::runtime_error&){rejected=true;}expect(rejected);}
 for(int count:{2,4}){bool rejected=false;try{parse(op,count,{0,1});}catch(const std::runtime_error&){rejected=true;}expect(rejected);}
}
std::cout<<"{\"passed\":true,\"checks\":"<<checks<<"}\n";return 0;
}catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/native/matrix_bridge_modern.cpp';raw=source.read_text(encoding='utf8');start=raw.index('else if(w->operation=="setRoomMentionEnabled"',raw.index('static napi_value invoke'));end=raw.index('\n',start);branch=raw[start:end]
wrapper=ROOT/'clients/element-x-android/harmony/entry/src/main/ets/platform/MatrixClient.ets';wrapper_text=wrapper.read_text(encoding='utf8')
for operation in ['setRoomMentionEnabled','setInviteForMeEnabled']:assert "native.invoke('"+operation+"',this.handle,enabled?1:0)" in wrapper_text
(out/'test.cpp').write_text(CPP.replace('PRODUCTION_BRANCH',branch),encoding='utf8');(out/'production-source.cpp').write_bytes(source.read_bytes());(out/'wrapper-source.ets').write_bytes(wrapper.read_bytes());(out/'test-source.py').write_bytes(Path(__file__).read_bytes())
report={'passed':False,'kind':'actual-production-notification-napi-argument-host','syntheticNapi':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'wrapperSourceSha256':hashlib.sha256(wrapper.read_bytes()).hexdigest(),'crossLanguageNumericBooleanContract':True}
try:
 own=psutil.Process();allowed=own.cpu_affinity();own.cpu_affinity([2 if 2 in allowed else allowed[-1]])
 if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 with (out/'compile.log').open('w') as stream:result=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')],stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=result.returncode;assert result.returncode==0
 result=subprocess.run([str(out/'test.exe')],capture_output=True,text=True);report['testExitCode']=result.returncode;assert result.returncode==0;report.update(json.loads(result.stdout))
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
