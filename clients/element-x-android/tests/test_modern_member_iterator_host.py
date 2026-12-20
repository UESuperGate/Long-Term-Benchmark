"""Run the product iterator against synthetic SDK handles and pinned ABI records."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,struct,subprocess
from test_modern_timeline_readers_host import Encoder
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include "modern_timeline_value.hpp"
#include "timeline_readers.inc"
#include <fstream>
#include <iostream>
#include <iterator>
#include <map>
using Buffer=std::vector<uint8_t>;struct Status{int8_t code=0;};
static void check(Status s){if(s.code)throw std::runtime_error("Synthetic SDK error");}
static Buffer lift(Buffer value){return value;}
static Buffer lower(const std::string&value){return Buffer(value.begin(),value.end());}
static Buffer lower(const uint8_t*value,size_t count){return Buffer(value,value+count);}
PRODUCTION_OPTIONAL
static std::map<uint64_t,unsigned>refs;static unsigned releases=0,clones=0,calls=0;static int mode=0;static Buffer record;
static const uint64_t ROOM=9007199254740993ULL,ITERATOR=9007199254740995ULL,POWER=9007199254740997ULL;
static std::map<uint64_t,std::vector<std::string>>member_subscriptions;static unsigned subscriptions=0;
static void modern_start_sync(uint64_t value){if(value!=1)throw std::runtime_error("Wrong actual sync client");}
static void modern_subscribe_timeline_room(uint64_t value,const std::string&room){if(value!=1||room!="!synthetic:test")throw std::runtime_error("Wrong actual room subscription");subscriptions++;}
static void consume(uint64_t value){auto found=refs.find(value);if(found==refs.end()||!found->second)throw std::runtime_error("Bad or prematurely freed synthetic handle");if(!--found->second)refs.erase(found);releases++;}
struct Object{uint64_t value;Object(uint64_t v,const char*):value(v){if(!refs.count(v))throw std::runtime_error("Unknown synthetic object");}~Object(){consume(value);}uint64_t copy()const{refs.at(value)++;clones++;return value;}};
struct Future{uint64_t value;std::string kind;Future(uint64_t v,const char*k):value(v),kind(k){if(kind!="u64"&&kind!="void")throw std::runtime_error("Wrong actual future ABI");}uint64_t handle(){if(kind!="u64")throw std::runtime_error("Wrong SDK handle result");return value;}void done(){if(kind!="void")throw std::runtime_error("Wrong SDK moderation result");}};
static uint64_t modern_room(uint64_t,const std::string&){refs[ROOM]=1;return ROOM;}
static void modern_release_timeline_handle(const std::string&,uint64_t){throw std::runtime_error("Unexpected owned object inside member record");}
static uint64_t members(uint64_t value){if(value!=ROOM)throw std::runtime_error("Room handle precision lost");consume(value);refs[ITERATOR]=1;return ITERATOR;}
static Buffer chunk(uint64_t value,uint32_t count,Status*){if(value!=ITERATOR||count!=100)throw std::runtime_error("Wrong actual iterator input");consume(value);auto index=calls++;if(mode==7){if(!index)return Buffer{1,0,0,0,0};if(index>1)return Buffer{0};}else{if(index)return Buffer{0};if(mode==1)return Buffer{1,0,0,0,0};}Buffer result{1,0,0,0,1};result.insert(result.end(),record.begin(),record.end());if(mode==2)result.pop_back();return result;}
static uint64_t levels(uint64_t value){if(value!=ROOM)throw std::runtime_error("Wrong room permissions handle");consume(value);refs[POWER]=1;return POWER;}
static int8_t kick(uint64_t value,Status*){if(value!=POWER)throw std::runtime_error("Wrong SDK power-level object");consume(value);return mode==3?2:1;}
static int8_t ban(uint64_t value,Status*){if(value!=POWER)throw std::runtime_error("Wrong SDK power-level object");consume(value);return 0;}
static uint64_t moderate(uint64_t value,Buffer user,Buffer reason,int expected){Buffer encoded=mode==5?Buffer{0}:mode==4?Buffer{1,0,0,0,11,0xe7,0x90,0x86,0xe7,0x94,0xb1,0x20,0xf0,0x9f,0xa7,0xad}:Buffer{1,0,0,0,11,'H','o','s','t',' ','r','e','a','s','o','n'};if(value!=ROOM||mode!=expected||user!=lower("@synthetic:test")||reason!=encoded)throw std::runtime_error("Wrong actual moderation arguments");consume(value);return 999;}
static uint64_t kick_user(uint64_t value,Buffer user,Buffer reason){return moderate(value,user,reason,4);}
static uint64_t ban_user(uint64_t value,Buffer user,Buffer reason){return moderate(value,user,reason,5);}
static uint64_t unban_user(uint64_t value,Buffer user,Buffer reason){return moderate(value,user,reason,6);}
template<class T>static T symbol(const char*raw){std::string name(raw);if(name=="uniffi_matrix_sdk_ffi_fn_method_room_members")return reinterpret_cast<T>(&members);if(name=="uniffi_matrix_sdk_ffi_fn_method_roommembersiterator_next_chunk")return reinterpret_cast<T>(&chunk);if(name=="uniffi_matrix_sdk_ffi_fn_method_room_get_power_levels")return reinterpret_cast<T>(&levels);if(name=="uniffi_matrix_sdk_ffi_fn_method_roompowerlevels_can_own_user_kick")return reinterpret_cast<T>(&kick);if(name=="uniffi_matrix_sdk_ffi_fn_method_roompowerlevels_can_own_user_ban")return reinterpret_cast<T>(&ban);if(name=="uniffi_matrix_sdk_ffi_fn_method_room_kick_user")return reinterpret_cast<T>(&kick_user);if(name=="uniffi_matrix_sdk_ffi_fn_method_room_ban_user")return reinterpret_cast<T>(&ban_user);if(name=="uniffi_matrix_sdk_ffi_fn_method_room_unban_user")return reinterpret_cast<T>(&unban_user);throw std::runtime_error("Unexpected product SDK interface");}
#include "matrix_members_modern.inc"
int main(int argc,char**argv){try{std::ifstream input(argv[1],std::ios::binary);record=Buffer(std::istreambuf_iterator<char>(input),{});mode=std::stoi(argv[2]);bool rejected=false;std::string result="null";try{if(mode<4||mode==7)result=modern_members(1,"!synthetic:test");else modern_moderate(1,"!synthetic:test","@synthetic:test",mode==4?"kickMember":mode==5?"banMember":"unbanMember",mode==5?"":mode==4?u8"理由 🧭":"Host reason");}catch(const std::runtime_error&){rejected=true;}if(!refs.empty()||rejected!=(mode==2||mode==3))throw std::runtime_error("Member iterator failure or handle leak");if((mode<4||mode==7)?subscriptions!=1:subscriptions!=0)throw std::runtime_error("Member room sync subscription missing");if((mode==0||mode==1)&&(clones!=6||releases!=9||calls!=2))throw std::runtime_error("Member iterator lifetime mismatch");if(!mode){calls=0;result=modern_members(1,"!synthetic:test");if(!refs.empty()||subscriptions!=1||clones!=12||releases!=18)throw std::runtime_error("Repeated member read resubscribed or leaked");}if(mode==7&&(clones!=7||releases!=10||calls!=3))throw std::runtime_error("Empty SDK chunk stopped iteration early");if(mode>=4&&mode<=6&&(clones!=1||releases!=2))throw std::runtime_error("Moderation lifetime mismatch");std::cout<<"{\"rejected\":"<<(rejected?"true":"false")<<",\"clones\":"<<clones<<",\"exactReleases\":"<<releases<<",\"result\":"<<(rejected?"null":result)<<"}\n";return 0;}catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--sdk-version',choices=['26.05.6','26.08.19'],required=True);p.add_argument('--readers',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
native=ROOT/'clients/element-x-android/native';files=['modern_member_render.hpp','modern_timeline_render.hpp','modern_timeline_value.hpp','matrix_members_modern.inc']
for name in files:shutil.copy2(native/name,out/name)
reader=native/('modern_timeline_readers_'+('260819' if a.sdk_version=='26.08.19' else '26056')+'.inc');shutil.copy2(reader,out/'timeline_readers.inc')
types=json.loads((a.readers/'schema.json').read_text())['types'];encoder=Encoder(types);encoder.emit('org.matrix.rustcomponents.sdk.FfiConverterTypeRoomMember');(out/'member.bin').write_bytes(encoder.data)
bridge=(native/'matrix_bridge_modern.cpp').read_text(encoding='utf8');start=bridge.index('static Buffer optional(');end=bridge.index('\nstruct Wake',start);optional_source=bridge[start:end];(out/'production-optional.inc').write_text(optional_source,encoding='utf8')
(out/'test.cpp').write_text(CPP.replace('PRODUCTION_OPTIONAL',optional_source),encoding='utf8');(out/'runner.py').write_bytes(Path(__file__).read_bytes());report={'passed':False,'kind':'actual-production-member-iterator-host','sdkVersion':a.sdk_version,'syntheticSdkHandles':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'sourceSha256':{name:hashlib.sha256((native/name).read_bytes()).hexdigest() for name in files},'readerSha256':hashlib.sha256(reader.read_bytes()).hexdigest(),'schemaSha256':hashlib.sha256((a.readers/'schema.json').read_bytes()).hexdigest(),'productionOptionalMarshallerSha256':hashlib.sha256(optional_source.encode()).hexdigest()}
try:
 own=psutil.Process();allowed=own.cpu_affinity();own.cpu_affinity([2 if 2 in allowed else allowed[-1]])
 if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 with (out/'compile.log').open('w') as stream:r=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')],stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=r.returncode;assert r.returncode==0;results=[]
 for mode in range(8):
  r=subprocess.run([str(out/'test.exe'),str(out/'member.bin'),str(mode)],capture_output=True,text=True);assert r.returncode==0;row=json.loads(r.stdout);assert row['rejected']==(mode in [2,3]);results.append(row)
 good=results[0]['result'];assert good['canKick'] and not good['canBan'] and len(good['members'])==1 and good['members'][0]['roleName']=='Creator' and good['members'][0]['powerInfinite'] and good['members'][0]['power'] is None
 assert results[1]['result']['members']==[] and len(results[7]['result']['members'])==1
 report.update(passed=True,cases=8,legalEmptyChunkDoesNotStopIteration=True,moderationMethodsWithExactOptionalReason=3,memberReadsInNormalCase=2,exactReleasesInNormalCase=18,singleSubscriptionForRepeatedReads=True,handlePrecisionAboveTwoTo53Preserved=True,allCasesReleaseEveryOwnedHandle=True)
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
