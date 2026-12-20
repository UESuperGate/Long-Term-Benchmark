"""Exercise actual member projection; synthetic SDK values, no device claim."""
from pathlib import Path
import argparse,hashlib,json,os,psutil,shutil,subprocess
ROOT=Path(__file__).resolve().parents[3]
CPP=r'''
#include "modern_member_render.hpp"
#include <iostream>
using namespace modern_timeline;
static Value member(){Value v=Value::record();v.fields["userId"]=Value::string("@owned:test");v.fields["displayName"]=Value::string("Member \\\"\n");v.fields["avatarUrl"]={};v.fields["membership"]=Value::variant("Join",3);v.fields["isNameAmbiguous"]=Value::flag(false);v.fields["powerLevel"]=Value::variant("Infinite",1);v.fields["isIgnored"]=Value::flag(true);v.fields["suggestedRoleForPowerLevel"]=Value::variant("CREATOR",1);v.fields["membershipChangeReason"]={};v.fields["isServiceMember"]=Value::flag(false);return v;}
int main(){try{
for(unsigned role=1;role<=4;role++)for(bool infinite:{true,false}){auto v=member();v.fields["suggestedRoleForPowerLevel"].unsigned_value=role;if(!infinite){v.fields["powerLevel"]=Value::variant("Value",2);v.fields["powerLevel"].fields["value"]=Value::signed_number(-37);}std::cout<<member_json(v)<<"\n";}
for(unsigned membership=1;membership<=6;membership++){auto v=member();v.fields["membership"]=Value::variant(membership==6?"Custom":"Other",membership);if(membership==6)v.fields["membership"].fields["value"]=Value::string("org.example.custom");std::cout<<member_json(v)<<"\n";}
unsigned rejected=0;
for(unsigned kind=0;kind<5;kind++){auto v=member();if(kind==0)v.fields["powerLevel"]=Value::variant("Unknown",3);if(kind==1){v.fields["powerLevel"]=Value::variant("Value",2);v.fields["powerLevel"].fields["value"]=Value::signed_number(9007199254740992LL);}if(kind==2)v.fields["suggestedRoleForPowerLevel"].unsigned_value=5;if(kind==3)v.fields["membership"].unsigned_value=7;if(kind==4)v.fields.erase("userId");try{member_json(v);}catch(const std::exception&){rejected++;}}
if(rejected!=5)throw std::runtime_error("Malformed member projection was accepted");std::cout<<"{\"rejected\":"<<rejected<<"}\n";return 0;
}catch(const std::exception&e){std::cerr<<e.what()<<"\n";return 1;}}
'''
p=argparse.ArgumentParser();p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
native=ROOT/'clients/element-x-android/native';files=['modern_member_render.hpp','modern_timeline_render.hpp','modern_timeline_value.hpp']
for name in files:shutil.copy2(native/name,out/name)
(out/'test.cpp').write_text(CPP,encoding='utf8');(out/'runner.py').write_bytes(Path(__file__).read_bytes());report={'passed':False,'kind':'actual-production-member-projection-host','syntheticSdkValues':True,'sdkPass':False,'devicePass':False,'completeTaskPass':False,'memberIteratorExecutionClaim':False,'sourceSha256':{name:hashlib.sha256((native/name).read_bytes()).hexdigest() for name in files}}
try:
 own=psutil.Process();allowed=own.cpu_affinity();own.cpu_affinity([2 if 2 in allowed else allowed[-1]])
 if os.name=='nt':own.nice(psutil.BELOW_NORMAL_PRIORITY_CLASS)
 report['availableMiBBeforeCompile']=psutil.virtual_memory().available//1048576;assert report['availableMiBBeforeCompile']>=2048
 with (out/'compile.log').open('w') as stream:r=subprocess.run([shutil.which('g++'),'-std=c++17','-O0','-static',str(out/'test.cpp'),'-o',str(out/'test.exe')],stdout=stream,stderr=subprocess.STDOUT)
 assert r.returncode==0;r=subprocess.run([str(out/'test.exe')],capture_output=True,text=True);assert r.returncode==0;rows=[json.loads(line) for line in r.stdout.splitlines()];assert len(rows)==15 and rows[-1]['rejected']==5
 for index,row in enumerate(rows[:8]):
  assert row['roleName']==['Creator','Administrator','Moderator','Member'][index//2]
  assert row['powerInfinite']==(index%2==0) and row['power']==(None if index%2==0 else -37) and row['name']=='Member \\"\n'
 for index,row in enumerate(rows[8:14]):assert row['membership']==index+1 and row['customMembership']==('org.example.custom' if index==5 else '')
 report.update(passed=True,validProjections=14,malformedValuesRejected=5,infinitePowerPreservedAsNull=True,fourRolesPreserved=True)
finally:(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
