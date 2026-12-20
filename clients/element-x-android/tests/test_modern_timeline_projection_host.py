"""Decode synthetic official ABI events then test the actual product projection."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,struct,subprocess,time
from test_modern_timeline_readers_host import Encoder
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include "modern_timeline_render.hpp"
#include "timeline_readers.inc"
#include <fstream>
#include <iostream>
using namespace modern_timeline;
static unsigned releases=0;
static void release(const std::string&,uint64_t){releases++;}
static uint32_t number(std::istream&in){uint32_t v=0;for(int i=0;i<4;i++){auto c=in.get();if(c<0)throw std::runtime_error("Truncated fixture");v=(v<<8)|unsigned(c);}return v;}
int main(int argc,char**argv){try{std::ifstream in(argv[1],std::ios::binary);unsigned count=number(in);
 for(unsigned i=0;i<count;i++){unsigned expected=number(in),size=number(in);std::vector<uint8_t>bytes(size);in.read(reinterpret_cast<char*>(bytes.data()),size);if(!in)throw std::runtime_error("Truncated fixture bytes");releases=0;
 {Reader reader(bytes,release);auto value=read_org_matrix_rustcomponents_sdk_FfiConverterTypeEventTimelineItem(reader);reader.finish();MediaSources media;auto rendered=event_json(value,"opaque-event",media);value={};if(!media.empty()&&releases==expected)throw std::runtime_error("Media owner released before cache");media.clear();if(releases!=expected)throw std::runtime_error("Owned handle leak/double release");std::cout<<rendered<<"\n";}
 }return 0;}catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}}
'''
class ProjectionEncoder(Encoder):
 def __init__(self,types,choices):super().__init__(types);self.choices=choices
 def emit(self,key,path='root',variant=None,empty=False):
  row=self.types[key]
  if row['kind']=='enum' and key in self.choices:
   variant=next(v['tag'] for v in row['variants'] if v['name']==self.choices[key])
  return super().emit(key,path,variant,empty)

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--readers',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--minimum-mib',type=int,default=1536);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
 types=json.loads((a.readers/'schema.json').read_text())['types'];prefix='org.matrix.rustcomponents.sdk.FfiConverterType';root=prefix+'EventTimelineItem'
 def key(ending):return next(k for k in types if k.endswith('FfiConverterType'+ending))
 content=key('TimelineItemContent');like=key('MsgLikeKind');msg=key('MessageType')
 base={content:'MsgLike',like:'Message'};cases=[]
 def add(name,choices,expected):
  enc=ProjectionEncoder(types,choices);enc.emit(root);cases.append((name,enc,expected))
 for v in types[content]['variants']:add('content/'+v['name'],{content:v['name']},{'kind':'membership' if v['name']=='RoomMembership' else 'state'} if v['name']!='MsgLike' else {})
 for v in types[like]['variants']:add('message-kind/'+v['name'],{content:'MsgLike',like:v['name']},{'kind':'unable_to_decrypt','body':'Unable to decrypt this message'} if v['name']=='UnableToDecrypt' else {})
 for v in types[msg]['variants']:add('message-type/'+v['name'],{**base,msg:v['name']},{'message':True,'msgtype':v['name'].lower()})
 for ending in ['MembershipChange','OtherState','EventSendState']:
  enum=key(ending)
  for v in types[enum]['variants']:
   choices={**base,enum:v['name']}
   if ending=='MembershipChange':choices[content]='RoomMembership'
   if ending=='OtherState':choices[content]='State'
   expected={'sendState':{'NotSentYet':1,'SendingFailed':2,'Sent':3}[v['name']]} if ending=='EventSendState' else {}
   add(ending+'/'+v['name'],choices,expected)
 binary=bytearray(struct.pack('>I',len(cases)))
 for _,enc,_ in cases:binary.extend(struct.pack('>II',len(enc.owned),len(enc.data))+enc.data)
 (out/'fixtures.bin').write_bytes(binary);(out/'test.cpp').write_text(CPP);shutil.copy2(a.readers/'timeline_readers.inc',out/'timeline_readers.inc')
 for name in ['modern_timeline_value.hpp','modern_timeline_render.hpp']:shutil.copy2(ROOT/'clients/element-x-android/native'/name,out/name)
 shutil.copy2(Path(__file__),out/'test-source.py')
 report={'passed':False,'kind':'actual-product-timeline-projection-host','devicePass':False,'sdkPass':False,'completeTaskPass':False,'fixtures':len(cases),'cases':[],'inputSourceSha256':{name:hashlib.sha256((out/name).read_bytes()).hexdigest() for name in ['modern_timeline_value.hpp','modern_timeline_render.hpp','timeline_readers.inc','test.cpp','fixtures.bin','test-source.py']}}
 try:
  own=psutil.Process();own.cpu_affinity([own.cpu_affinity()[-1]])
  if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
  while psutil.virtual_memory().available//1048576<a.minimum_mib:time.sleep(10)
  report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576
  with (out/'compile.log').open('w') as stream:r=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static','-static-libgcc','-static-libstdc++',str(out/'test.cpp'),'-o',str(out/'projection-tests.exe')],stdout=stream,stderr=subprocess.STDOUT)
  report['compileExitCode']=r.returncode;assert r.returncode==0
  r=subprocess.run([str(out/'projection-tests.exe'),str(out/'fixtures.bin')],capture_output=True,text=True,encoding='utf8');report['testExitCode']=r.returncode;(out/'test.log').write_text(r.stdout+r.stderr,encoding='utf8');assert r.returncode==0
  rows=[json.loads(line) for line in r.stdout.splitlines()];assert len(rows)==len(cases)
  for (name,_,expected),row in zip(cases,rows):
   assert all(row[k]==v for k,v in expected.items()),name
   assert row['id']=='opaque-event' and row['timestamp']==123
   receipts=row['readReceipts'];assert receipts==sorted(receipts,key=lambda v:(-v['timestamp'],v['userId']))
   assert row['mediaSource'] in ['','opaque-event']
   report['cases'].append({'name':name,'passed':True})
  report['passed']=True
 finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
