"""Exercise generated native readers, field layout and owned-handle lifetime.

Inputs are public synthetic ABI records. No SDK/session/cryptographic claim.
"""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,struct,subprocess,time
ROOT=Path(__file__).resolve().parents[3]

def string(value):
 data=value.encode('utf8');return struct.pack('>I',len(data))+data
def canon_string(value):
 data=value.encode('utf8');return 's'+str(len(data))+':'+data.hex()+';'

class Encoder:
 def __init__(self,types):self.types=types;self.data=bytearray();self.owned=[];self.sequence=0
 def emit(self,key,path='root',variant=None,empty=False):
  row=self.types[key];kind=row['kind']
  if kind=='alias':return self.emit(row['target'],path,variant,empty)
  if kind=='owned_object':
   self.sequence+=1;handle=9007199254740993+self.sequence;self.data.extend(struct.pack('>Q',handle));self.owned.append((handle,row['freeSymbol'],len(self.data)));return 'h'+str(handle)+':'+row['freeSymbol']+';'
  if kind=='optional':
   self.data.append(0 if empty else 1);return 'n;' if empty else self.emit(row['item'],path)
  if kind=='sequence':
   count=0 if empty else 2;self.data.extend(struct.pack('>I',count));return 'a['+''.join(self.emit(row['item'],path+'.'+str(index)) for index in range(count))+']'
  if kind=='map':
   count=0 if empty else 2;self.data.extend(struct.pack('>I',count));entries=[]
   for index in range(count):
    key_type=self.types[row['key']];choice=key_type['variants'][index%len(key_type['variants'])]['tag'] if key_type['kind']=='enum' else None
    key=self.emit(row['key'],path+'.key'+str(index),variant=choice);value=self.emit(row['value'],path+'.value'+str(index));entries.append('r{'+canon_string('key')+key+canon_string('value')+value+'}')
   return 'm['+''.join(entries)+']'
  if kind in ['record','enum']:
   selected=(next(item for item in row['variants'] if item['tag']==variant) if variant is not None else row['variants'][0]) if kind=='enum' else row
   if kind=='enum':self.data.extend(struct.pack('>I',selected['tag']))
   fields=[(field['name'],self.emit(field['type'],path+'.'+field['name'])) for field in selected['fields']]
   prefix='e'+str(selected['tag'])+':'+selected['name']+'{' if kind=='enum' else 'r{'
   return prefix+''.join(canon_string(name)+value for name,value in sorted(fields))+'}'
  assert kind=='primitive',kind
  name=row['representation']
  if name=='String':
   text=path+'\0🧭';self.data.extend(string(text));return canon_string(text)
  if name=='Boolean':self.data.append(1);return 'b1;'
  if name=='Duration':self.data.extend(struct.pack('>QI',123456,654321));return 'r{'+canon_string('nanoseconds')+'u654321;'+canon_string('seconds')+'u123456;}'
  formats={'Byte':'b','UByte':'B','Short':'h','UShort':'H','Int':'i','UInt':'I','Long':'q','ULong':'Q'}
  if name in formats:
   value=123 if name.startswith('U') else -37;self.data.extend(struct.pack('>'+formats[name],value));return ('u' if name.startswith('U') else 'i')+str(value)+';'
  raise ValueError(name)

CPP=r'''
#include "modern_timeline_value.hpp"
#include "timeline_readers.inc"
#include <fstream>
#include <iostream>
#include <sstream>
static std::map<uint64_t,std::pair<std::string,unsigned>> released;
static bool release_error=false;
static unsigned fixture_index=0;
static void release_handle(const std::string&symbol,uint64_t handle){auto found=released.find(handle);if(found==released.end()||found->second.first!=symbol){release_error=true;return;}found->second.second++;}
static std::string str(const std::string&value){static const char*hex="0123456789abcdef";std::string out="s"+std::to_string(value.size())+":";for(unsigned char c:value){out+=hex[c>>4];out+=hex[c&15];}return out+";";}
static std::string canonical(const Value&v){
 switch(v.kind){
 case Value::Kind::Null:return "n;";
 case Value::Kind::Boolean:return v.boolean?"b1;":"b0;";
 case Value::Kind::Unsigned:return "u"+std::to_string(v.unsigned_value)+";";
 case Value::Kind::Signed:return "i"+std::to_string(v.signed_value)+";";
 case Value::Kind::Text:return str(v.text);
 case Value::Kind::Owned:return "h"+std::to_string(v.handle->value)+":"+v.handle->free_symbol+";";
 case Value::Kind::Sequence:{std::string out="a[";for(const auto&item:v.items)out+=canonical(item);return out+"]";}
 case Value::Kind::Map:{std::string out="m[";for(const auto&item:v.items)out+=canonical(item);return out+"]";}
 case Value::Kind::Record:case Value::Kind::Enumeration:{std::string out=v.kind==Value::Kind::Record?"r{":"e"+std::to_string(v.unsigned_value)+":"+v.text+"{";for(const auto&field:v.fields)out+=str(field.first)+canonical(field.second);return out+"}";}
 default:throw std::runtime_error("Unexpected fixture value kind");
 }
}
static uint64_t number(std::istream&in,unsigned size){uint64_t value=0;while(size--){int c=in.get();if(c<0)throw std::runtime_error("Truncated host fixture");value=(value<<8)|unsigned(c);}return value;}
static std::string text(std::istream&in){auto size=number(in,4);std::string value(size,'\0');in.read(&value[0],size);if(!in)throw std::runtime_error("Truncated host fixture text");return value;}
using Decode=Value(*)(Reader&);
static Decode decoders[]={DECODERS};
int main(int argc,char**argv){try{
 if(argc!=2)throw std::runtime_error("Fixture path required");std::ifstream in(argv[1],std::ios::binary);auto count=number(in,4);unsigned owned_count=0,rejected=0;
 for(unsigned index=0;index<count;index++){
  fixture_index=index;
  auto id=number(in,4);bool should_fail=number(in,1)!=0;auto expected=text(in);auto handles=number(in,4);released.clear();release_error=false;
  std::map<uint64_t,unsigned> expected_frees;
  for(unsigned i=0;i<handles;i++){auto handle=number(in,8);auto symbol=text(in);auto frees=number(in,1);released.emplace(handle,std::make_pair(symbol,0));expected_frees.emplace(handle,unsigned(frees));owned_count+=unsigned(frees);}
  auto size=number(in,4);std::vector<uint8_t>bytes(size);if(size)in.read(reinterpret_cast<char*>(bytes.data()),size);if(!in)throw std::runtime_error("Truncated host fixture bytes");bool failed=false;
  try{
   Reader reader(bytes,release_handle);auto value=decoders[id](reader);reader.finish();if(should_fail)throw std::logic_error("Malformed input was accepted");if(canonical(value)!=expected)throw std::logic_error("Decoded field layout differs from official binding schema");
   auto copy=value;value={};for(const auto&entry:released)if(entry.second.second)throw std::logic_error("Copied SDK handle released too early");copy={};
  }catch(const std::logic_error&){throw;}catch(const std::exception&e){failed=true;if(!should_fail)std::cerr<<"Reader rejection detail: "<<e.what()<<"\n";}
  if(failed!=should_fail)throw std::runtime_error("Unexpected reader rejection");if(failed)rejected++;
  if(release_error)throw std::runtime_error("Wrong or unknown SDK free function");for(const auto&entry:expected_frees)if(released.at(entry.first).second!=entry.second)throw std::runtime_error("SDK handle leak or double release");
 }
 if(in.peek()!=EOF)throw std::runtime_error("Trailing host fixtures");std::cout<<"{\"passed\":true,\"fixtures\":"<<count<<",\"releasedHandles\":"<<owned_count<<",\"rejectedMalformedInputs\":"<<rejected<<"}\n";return 0;
}catch(const std::exception&e){std::cerr<<"Fixture "<<fixture_index<<": "<<e.what()<<"\n";return 1;}}
'''

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--readers',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--prepare-only',action='store_true');p.add_argument('--minimum-mib',type=int,default=2560);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
 schema=json.loads((a.readers/'schema.json').read_text())['types'];keys=sorted(schema);fixtures=[]
 for index,key in enumerate(keys):
  row=schema[key];choices=[(None,False)]+([(None,True)] if row['kind'] in ['optional','map','sequence'] else [])+[(variant['tag'],False) for variant in row.get('variants',[])[1:]]
  for choice,empty in choices:
   encoder=Encoder(schema);expected=encoder.emit(key,variant=choice,empty=empty);data=bytes(encoder.data);fixtures.append((index,False,expected,encoder.owned,len(data),data))
   if data:fixtures.append((index,True,'',encoder.owned,len(data)-1,data[:-1]))
   fixtures.append((index,True,'',encoder.owned,len(data),data+b'\xff'))
  if row['kind']=='enum':fixtures.append((index,True,'',[],0,b'\xff\xff\xff\xff'))
  if row['kind'] in ['map','sequence']:fixtures.append((index,True,'',[],0,b'\xff\xff\xff\xff'))
  if row['kind']=='owned_object':fixtures.append((index,True,'',[],0,b'\0'*8))
  if row['kind']=='primitive':
   name=row['representation']
   if name=='Boolean':fixtures.extend([(index,False,'b0;',[],1,b'\0'),(index,True,'',[],0,b'\x02')])
   if name in ['UByte','UShort','UInt','ULong']:
    size={'UByte':1,'UShort':2,'UInt':4,'ULong':8}[name];fixtures.append((index,False,'u'+str((1<<(size*8))-1)+';',[],size,b'\xff'*size))
   if name=='Long':fixtures.append((index,False,'i-9223372036854775808;',[],8,b'\x80'+b'\0'*7))
   if name=='Duration':fixtures.append((index,True,'',[],0,b'\xff'*8+b'\0'*4))
 binary=bytearray(struct.pack('>I',len(fixtures)))
 for index,failed,expected,owned,prefix,data in fixtures:
  binary.extend(struct.pack('>IB',index,int(failed))+string(expected)+struct.pack('>I',len(owned)))
  for handle,symbol,ending in owned:binary.extend(struct.pack('>Q',handle)+string(symbol)+bytes([int(ending<=prefix)]))
  binary.extend(struct.pack('>I',len(data))+data)
 (out/'fixtures.bin').write_bytes(binary);shutil.copy2(a.readers/'timeline_readers.inc',out/'timeline_readers.inc');header=ROOT/'clients/element-x-android/native/modern_timeline_value.hpp';shutil.copy2(header,out/header.name)
 from emit_modern_timeline_readers import function
 (out/'test.cpp').write_text(CPP.replace('DECODERS',','.join(function(key) for key in keys)),encoding='utf8')
 shutil.copy2(Path(__file__),out/'test-source.py')
 report={'passed':False,'prepared':True,'kind':'generated-timeline-native-reader-host','fixtures':len(fixtures),'devicePass':False,'sdkPass':False,'completeTaskPass':False,'agentResult':False,'headerSha256':hashlib.sha256(header.read_bytes()).hexdigest(),'readerSourceSha256':hashlib.sha256((out/'timeline_readers.inc').read_bytes()).hexdigest(),'testSourceSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'fixtureSha256':hashlib.sha256(binary).hexdigest(),'hostProgramSha256':hashlib.sha256((out/'test.cpp').read_bytes()).hexdigest()}
 if not a.prepare_only:
  own=psutil.Process();own.cpu_affinity([own.cpu_affinity()[-1]])
  if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
  while psutil.virtual_memory().available//1048576<a.minimum_mib:time.sleep(10)
  report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576
  compiler=shutil.which('g++');assert compiler;report['compilerVersion']=subprocess.check_output([compiler,'--version'],text=True).splitlines()[0]
  with (out/'compile.log').open('w',encoding='utf8') as stream:
   process=subprocess.Popen([compiler,'-std=c++17','-O0','-static-libgcc','-static-libstdc++',str(out/'test.cpp'),'-o',str(out/'reader-tests.exe')],stdout=stream,stderr=subprocess.STDOUT);peak=0
   while process.poll() is None:
    try:peak=max(peak,sum(child.memory_info().rss for child in [psutil.Process(process.pid),*psutil.Process(process.pid).children(recursive=True)]))
    except psutil.Error:pass
    time.sleep(.05)
  report['compileExitCode']=process.returncode;report['observedCompilerTreePeakRssMiB']=peak//1048576
  if process.returncode==0:
   result=subprocess.run([str(out/'reader-tests.exe'),str(out/'fixtures.bin')],capture_output=True,text=True,encoding='utf8');(out/'test.log').write_text(result.stdout+result.stderr,encoding='utf8');report['testExitCode']=result.returncode
   if result.returncode==0:report.update(passed=True,result=json.loads(result.stdout))
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report));raise SystemExit(0 if report['passed'] or a.prepare_only else 1)
