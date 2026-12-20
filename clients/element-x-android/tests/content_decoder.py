"""Run the actual C++ content decoder against pinned UniFFI wire fixtures."""
import argparse,hashlib,json,pathlib,struct,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
from sdk_versions import SDK_ABI_VERSIONS,native_sdk_defines
p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);p.add_argument('--sdk-version',choices=SDK_ABI_VERSIONS,default='0.2.34');a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
source=ROOT/'clients/element-x-android/native/matrix_bridge.cpp';cpp=source.read_text(encoding='utf8')
def section(begin,end):return cpp[cpp.index(begin):cpp.index(end,cpp.index(begin))]
prelude='''#include <stdint.h>
#include <algorithm>
#include <string>
#include <vector>
#include <stdexcept>
#include <iostream>
using Buffer=std::vector<uint8_t>;
static Buffer lift(Buffer value){return value;}
static Buffer lower(const Buffer &value){return value;}
static std::vector<uint64_t> released;
struct Object {void *value;Object(void *v,const char*):value(v){}~Object(){released.push_back(reinterpret_cast<uint64_t>(value));}};
'''
code=prelude+section('static std::string json_text(','static std::string optional_text(')+section('static std::string read_text(','struct TimelineState')+section('struct ContentReader {','struct MessageMedia')+section('struct ContentLabel','static std::string timeline_json(')+section('struct RecordWriter{','static std::string room_read_state_json(')
u=lambda value:struct.pack('>I',value)
q=lambda value:struct.pack('>Q',value)
text=lambda value:u(len(value.encode()))+value.encode()
opt=lambda value:b'\0' if value is None else b'\1'+text(value)
fixtures=[]
def case(name,data,kind,body,releases=0):fixtures.append((name,data,kind,body,releases))
case('redaction',u(2),'redacted','Message removed')
case('joined',u(8)+text('@bob:example.org')+opt('Bob')+b'\1'+u(3),'membership','Bob joined the room')
case('invited',u(8)+text('@bob:example.org')+opt(None)+b'\1'+u(8),'membership','@bob:example.org was invited')
case('room name',u(10)+text('')+u(12)+opt('Project'),'state','Room name changed: Project')
case('room topic',u(10)+text('')+u(18)+opt('Discussion'),'state','Room topic changed: Discussion')
case('power levels',u(10)+text('')+u(14)+u(1)+text('@alice:example.org')+q(100)+b'\1'+u(0),'state','Room permissions changed')
case('profile',u(9)+opt('Bob')+opt('Robert')+opt(None)+opt(None),'profile','Changed display name to Bob')
case('undecryptable',u(7)+u(2)+text('session-id')+u(2),'unable_to_decrypt','Unable to decrypt this message')
case('poll',u(4)+text('Lunch?')+u(1)+q(1)+u(2)+text('a')+text('Rice')+text('b')+text('Pasta')+u(1)+text('@bob:example.org')+u(1)+text('a')+b'\1'+q(1)+b'\0','poll','Lunch?\nRice\nPasta\nPoll ended')
# Image dimensions, optional thumbnail dimensions/source, blurhash, sticker source.
case('sticker ownership',u(3)+text('Wave')+b'\0'*4+b'\1'+b'\0'*4+b'\1'+q(17)+opt(None)+q(18),'sticker','Wave',2)
case('call',u(5),'call','Call invitation')
case('invalid state',u(12)+text('m.room.custom')+text('')+text('invalid field'),'invalid','Could not read event: m.room.custom')
new_sdk='0240' in SDK_ABI_VERSIONS[a.sdk_version]
pinned_state=u(10)+text('')+u(13)
if new_sdk:
 case('pinned state added',pinned_state+u(1),'state','A message was pinned')
 case('pinned state removed',pinned_state+u(2),'state','A message was unpinned')
 case('pinned state changed',pinned_state+u(3),'state','Pinned messages changed')
else:
 case('legacy pinned state',pinned_state,'state','Pinned messages changed')
code+='int main(){\n'
for name,data,kind,body,count in fixtures:
 code+=' {released.clear();Buffer bytes={'+','.join(map(str,data))+'};auto result=content_label(bytes);if(result.kind!='+json.dumps(kind)+'||result.body!='+json.dumps(body)+'||released.size()!='+str(count)+')throw std::runtime_error('+json.dumps(name)+');}\n'
def buffer(data):return 'Buffer{'+','.join(map(str,data))+'}'
def room_read_record(marked, messages, notifications, mentions):
 identity=text('!room:example.org')
 if '0246' in SDK_ABI_VERSIONS[a.sdk_version]:identity+=opt('@creator:example.org')
 names=opt('Display')+opt('Room')+opt(None)+opt('mxc://example.org/avatar')
 kind=b'\1\0\0\0\1'
 aliases=opt('#room:example.org')+u(1)+text('#alternate:example.org')
 inviter=b'\1'+text('@inviter:example.org')+opt('Inviter')+opt(None)+u(3)+b'\0'+q(50)+q(50)+b'\0'+u(2)
 heroes=u(1)+text('@hero:example.org')+opt('Hero')+opt(None)
 counts=q(2)+q(0)+q(2)+u(1)+text('@creator:example.org')+q(100)+q(0)+q(1)
 settings=b'\1'+u(2)+b'\1'+u(1)+text('@hero:example.org')
 flags=bytes([marked])+q(messages)+q(notifications)+q(mentions)
 pinned=u(1)+text('$pin') if new_sdk else b''
 return identity+names+kind+aliases+u(2)+inviter+heroes+counts+settings+flags+pinned
room_read_cases=[('explicit unread',True,0,0,0),('unread message',False,2,0,0),
                 ('unread notification',False,0,1,0),('unread mention',False,0,0,3),('read room',False,0,0,0)]
for name,marked,messages,notifications,mentions in room_read_cases:
 encoded=buffer(room_read_record(marked,messages,notifications,mentions))
 has_unread=bool(marked or messages or notifications or mentions)
 code+=(' {auto state=read_room_read_state('+encoded+');if(state.marked_unread!='+str(marked).lower()+
        '||state.has_unread!='+str(has_unread).lower()+
        '||state.matches_unread_filter!='+str(bool(marked or notifications)).lower()+
        '||state.has_mentions!='+str(bool(mentions)).lower()+')throw std::runtime_error('+json.dumps(name)+');}\n')
truncated=buffer(room_read_record(True,0,0,0)[:-1])
code+=' {bool rejected=false;try{read_room_read_state('+truncated+');}catch(...){rejected=true;}if(!rejected)throw std::runtime_error("truncated room info accepted");}\n'
sender=text('@alice:example.org')+q(123)
reaction=u(1)+text('thumbs-up')+(b'' if new_sdk else q(1))+u(1)+sender
code+=' if(reaction_summary('+buffer(reaction)+')!='+json.dumps('[{"key":"thumbs-up","count":1}]')+')throw std::runtime_error("reaction count");\n'
failure_tag=4 if new_sdk else 2
send_cases=[('retryable failure',b'\1'+u(failure_tag)+text('temporary')+b'\1',2,True),
            ('terminal failure',b'\1'+u(failure_tag)+text('denied')+b'\0',2,False),
            ('committed send',b'\1'+u(5 if new_sdk else 3)+text('$event'),3,False)]
if new_sdk:
 send_cases.extend([('unsigned device',b'\1'+u(2)+u(1)+text('@alice:example.org')+u(1)+text('DEVICE'),4,False),
                    ('identity change',b'\1'+u(3)+u(1)+text('@alice:example.org'),5,False)])
for name,data,state,retryable in send_cases:
 code+=' {auto result=send_status('+buffer(data)+');if(result.state!='+str(state)+'||result.retryable!='+str(retryable).lower()+')throw std::runtime_error('+json.dumps(name)+');}\n'
code+=' {bool rejected=false;try{content_label(Buffer{0,0,0,2,1});}catch(...){rejected=true;}if(!rejected)throw std::runtime_error("trailing bytes accepted");}\n'
code+=' {bool rejected=false;try{content_label(Buffer{0,0,0,8});}catch(...){rejected=true;}if(!rejected)throw std::runtime_error("truncated membership accepted");}\n'
session_cases=[]
if '0242' in SDK_ABI_VERSIONS[a.sdk_version]:
 fields=text('fixture-token')+opt('fixture-refresh')+text('@alice:example.org')+text('DEVICE')+text('https://example.org')+opt(None)
 proxy=text('https://sync.example.org')
 session_cases=[('legacy without proxy',fields+opt(None),fields+u(3)),
                ('legacy with proxy',fields+opt('https://sync.example.org'),fields+u(2)+proxy),
                ('current native',fields+u(3),fields+u(3)),
                ('current proxy',fields+u(2)+proxy,fields+u(2)+proxy)]
 for label,before,after in session_cases:
  code+=' {auto session='+buffer(before)+';upgrade_session_sliding_sync(session);if(session!='+buffer(after)+')throw std::runtime_error('+json.dumps(label)+');}\n'
 code+=' {bool rejected=false;try{auto session='+buffer(fields+b'\1'+u(12)+b'x')+';upgrade_session_sliding_sync(session);}catch(...){rejected=true;}if(!rejected)throw std::runtime_error("truncated legacy proxy accepted");}\n'
auth_cases=[]
if new_sdk:
 auth_cases=[('ASCII password','@fixture:example.org','fixture-only-password'),
             ('UTF-8 password','@fixture:example.org','fixture-密码')]
 for label,user,password in auth_cases:
  expected=b'\1'+u(1)+text(user)+text(password)
  code+=' if(password_auth_input('+json.dumps(user)+',u8'+json.dumps(password)+')!='+buffer(expected)+')throw std::runtime_error('+json.dumps(label)+');\n'
code+='std::cout<<"passed";return 0;}\n'
(out/'content_decoder.cpp').write_text(code,encoding='utf8')
compiler=ROOT.parent/'.tools/llvm-mingw-20250305-msvcrt-x86_64/bin/clang++.exe'
defines=native_sdk_defines(a.sdk_version)
r=subprocess.run([str(compiler),'-std=c++17','-static',*defines,str(out/'content_decoder.cpp'),'-o',str(out/'content_decoder.exe')],capture_output=True,text=True);(out/'compile.log').write_text(r.stdout+r.stderr);assert r.returncode==0,r.stderr
r=subprocess.run([str(out/'content_decoder.exe')],capture_output=True,text=True);assert r.returncode==0,r.stdout+r.stderr
session_case_count=len(session_cases)+1 if session_cases else 0
room_read_case_count=len(room_read_cases)+1
report={'passed':True,'agentResult':False,'sdkVersion':a.sdk_version,'cases':len(fixtures)+len(send_cases)+3+session_case_count+len(auth_cases)+room_read_case_count,'sessionFormatCases':session_case_count,'passwordAuthFormatCases':len(auth_cases),'roomReadStateCases':room_read_case_count,'stickerSourcesReleased':True,'adapterSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'nativeDevice':False}
(out/'report.json').write_text(json.dumps(report,indent=2));(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes());print(json.dumps(report))
