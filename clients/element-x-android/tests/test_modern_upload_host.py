"""Verify typed upload records, owned file metadata and true join sequencing."""
from pathlib import Path
import argparse,ast,hashlib,json,psutil,shutil,struct,subprocess
ROOT=Path(__file__).resolve().parents[3]
STUBS=r'''
static std::vector<uint8_t>upload_params,upload_info,upload_thumbnail;static unsigned joins=0;static bool zero_upload=false,fail_join_clone=false;
static uint64_t upload_file(uint64_t timeline,Buffer params,Buffer info,Status*status){consume(timeline);upload_params=bytes(params);upload_info=bytes(info);release_buffer(params);release_buffer(info);status->code=fail_create?1:0;if(fail_join_clone)fail_clone=true;return fail_create||zero_upload?0:own();}
static uint64_t upload_image(uint64_t timeline,Buffer params,Buffer thumbnail,Buffer info,Status*status){upload_thumbnail=bytes(thumbnail);release_buffer(thumbnail);return upload_file(timeline,params,info,status);}
static uint64_t join_attachment(uint64_t handle){consume(handle);joins++;return make_future("void");}
'''
MAIN=r'''
static unsigned checks=0;static void expect(bool value){checks++;if(!value)throw std::runtime_error("Upload check "+std::to_string(checks));}
static void released(){expect(live.size()==1&&buffers.empty()&&futures.empty()&&kinds.empty());}
template<class F>static void rejects(F action){bool rejected=false;try{action();}catch(const std::runtime_error&){rejected=true;}expect(rejected);released();}
static std::string hex(const std::vector<uint8_t>&bytes){const char*digits="0123456789abcdef";std::string out;for(auto value:bytes){out+=digits[value>>4];out+=digits[value&15];}return out;}
int main(int argc,char**argv){try{
 const std::string path=argv[1];modern_send_file(1,path,"application/octet-stream",4);expect(joins==1);released();
 std::cout<<"{\"kind\":\"file\",\"params\":\""<<hex(upload_params)<<"\",\"info\":\""<<hex(upload_info)<<"\"}\n";
 modern_send_image(1,path,"image/png",2,3,4,"owned caption");expect(joins==2&&upload_thumbnail==std::vector<uint8_t>({0}));released();
 std::cout<<"{\"kind\":\"image\",\"params\":\""<<hex(upload_params)<<"\",\"info\":\""<<hex(upload_info)<<"\"}\n";
 for(const std::string&bad:std::vector<std::string>{"","relative",path+".missing",std::string(path+std::string(1,'\0')+"bad")})rejects([&]{modern_send_file(1,bad,"application/octet-stream",4);});
 rejects([&]{modern_send_file(1,path,"",4);});for(uint64_t size:{uint64_t(0),uint64_t(3),uint64_t(16*1024*1024+1)})rejects([&]{modern_send_file(1,path,"application/octet-stream",size);});
 rejects([&]{modern_send_file(1,path.substr(0,path.find_last_of('/')),"application/octet-stream",4);});
 for(uint64_t value:{uint64_t(0),uint64_t(65536)}){rejects([&]{modern_send_image(1,path,"image/png",value,3,4,"");});rejects([&]{modern_send_image(1,path,"image/png",2,value,4,"");});}
 fail_create=true;rejects([&]{modern_send_file(1,path,"file/type",4);});rejects([&]{modern_send_image(1,path,"image/png",2,3,4,"");});fail_create=false;
 zero_upload=true;rejects([&]{modern_send_file(1,path,"file/type",4);});zero_upload=false;
 fail_future=true;rejects([&]{modern_send_file(1,path,"file/type",4);});fail_future=false;
 fail_clone=true;rejects([&]{modern_send_file(1,path,"file/type",4);});fail_clone=false;
 fail_join_clone=true;rejects([&]{modern_send_image(1,path,"image/png",2,3,4,"");});fail_join_clone=false;fail_clone=false;
 for(int allocation=1;allocation<=3;allocation++){lower_count=0;fail_lower_at=allocation;rejects([&]{modern_send_image(1,path,"image/png",2,3,4,"caption");});}fail_lower_at=0;
 std::cout<<"{\"passed\":true,\"checks\":"<<checks<<"}\n";return 0;
}catch(const std::exception&error){std::cerr<<error.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--sdk-version',choices=['26.05.6','26.08.19'],required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
host=Path(__file__).with_name('test_modern_event_actions_host.py');tree=ast.parse(host.read_text(encoding='utf8'));prefix=next(node.value.value for node in tree.body if isinstance(node,ast.Assign) and any(isinstance(target,ast.Name) and target.id=='CPP' for target in node.targets)).split('PRODUCTION',1)[0]
prefix=prefix.replace('template<class T>static T symbol',STUBS+'\ntemplate<class T>static T symbol')
prefix=prefix.replace('throw std::runtime_error("Unexpected symbol");}',r'''if(value=="uniffi_matrix_sdk_ffi_fn_method_timeline_send_file")return reinterpret_cast<T>(&upload_file);
if(value=="uniffi_matrix_sdk_ffi_fn_method_timeline_send_image")return reinterpret_cast<T>(&upload_image);
if(value=="uniffi_matrix_sdk_ffi_fn_method_sendattachmentjoinhandle_join")return reinterpret_cast<T>(&join_attachment);
throw std::runtime_error("Unexpected symbol");}''')
native=ROOT/'clients/element-x-android/native';guard=(native/'matrix_event_actions_modern.inc').read_text(encoding='utf8').split('struct ModernActionBuffer {',1)[1].split('static void modern_require_remote_event',1)[0];guard='struct ModernActionBuffer {'+guard
source=native/'matrix_upload_modern.inc';(out/'test.cpp').write_text(prefix+guard+source.read_text(encoding='utf8')+MAIN,encoding='utf8');(out/'production-source.inc').write_bytes(source.read_bytes());(out/'runner.py').write_bytes(Path(__file__).read_bytes())
fixture=out/'owned-fixture.bin';fixture.write_bytes(bytes([0,17,255,42]));sdk_path=fixture.as_posix().split(':',1)[1]
report={'passed':False,'sdkVersion':a.sdk_version,'syntheticSdk':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'productionSourceSha256':hashlib.sha256(source.read_bytes()).hexdigest()}
class Reader:
 def __init__(self,data):self.data=bytes.fromhex(data);self.position=0
 def number(self,size):assert self.position+size<=len(self.data);value=int.from_bytes(self.data[self.position:self.position+size],'big');self.position+=size;return value
 def text(self):size=self.number(4);assert self.position+size<=len(self.data);value=self.data[self.position:self.position+size].decode();self.position+=size;return value
 def optional_text(self):tag=self.number(1);assert tag in [0,1];return self.text() if tag else None
 def optional_number(self):assert self.number(1)==1;return self.number(8)
 def finish(self):assert self.position==len(self.data)
try:
 own=psutil.Process();own.cpu_affinity([2]);own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 args=[shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')]
 if a.sdk_version=='26.08.19':args.append('-DLTB_MATRIX_SDK_260819')
 with (out/'compile.log').open('w',encoding='utf8') as stream:result=subprocess.run(args,stdout=stream,stderr=subprocess.STDOUT)
 report['compileExitCode']=result.returncode;assert result.returncode==0
 result=subprocess.run([str(out/'test.exe'),sdk_path],cwd=ROOT,capture_output=True,text=True);(out/'test.log').write_text(result.stdout+result.stderr,encoding='utf8');report['testExitCode']=result.returncode;assert result.returncode==0
 rows=[json.loads(line) for line in result.stdout.splitlines()];assert len(rows)==3
 for row in rows[:2]:
  reader=Reader(row['params']);assert reader.number(4)==1 and reader.text()==sdk_path;assert reader.optional_text()==('owned caption' if row['kind']=='image' else None);assert [reader.number(1) for _ in range(3)]==[0,0,0]
  if a.sdk_version=='26.08.19':assert reader.number(1)==0
  reader.finish();reader=Reader(row['info'])
  if row['kind']=='image':assert reader.optional_number()==3 and reader.optional_number()==2
  assert reader.optional_text()==('image/png' if row['kind']=='image' else 'application/octet-stream') and reader.optional_number()==4
  assert [reader.number(1) for _ in range(4 if row['kind']=='image' else 2)]==[0]*(4 if row['kind']=='image' else 2);reader.finish()
 report.update(rows[-1]);report['independentTypedRecordDecodePass']=True
finally:
 fixture.unlink(missing_ok=True);report['ownedHostFixtureAbsent']=not fixture.exists();(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report))
