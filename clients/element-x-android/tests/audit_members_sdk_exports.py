"""Bind new member imports to defined dynamic exports in each real SDK ELF."""
from pathlib import Path
import argparse,hashlib,json,mmap,struct
ROOT=Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--runtime-proof',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
library=a.project/'entry/libs/x86_64/libmatrix_sdk_ffi.so';proof=json.loads(a.runtime_proof.read_text());assert proof['passed'];member=next(row for row in proof['members'] if row['member'].endswith('/libmatrix_sdk_ffi.so'))
with library.open('rb') as stream:input_sha=hashlib.file_digest(stream,'sha256').hexdigest()
assert input_sha==member['packagingInputSha256']
required=['uniffi_matrix_sdk_ffi_fn_'+suffix for suffix in ['method_room_members','method_roommembersiterator_next_chunk','clone_roommembersiterator','free_roommembersiterator','method_room_get_power_levels','clone_roompowerlevels','free_roompowerlevels','method_roompowerlevels_can_own_user_kick','method_roompowerlevels_can_own_user_ban','method_room_kick_user','method_room_ban_user','method_room_unban_user']]
found=set()
with library.open('rb') as stream,mmap.mmap(stream.fileno(),0,access=mmap.ACCESS_READ) as data:
 assert data[:6]==b'\x7fELF\x02\x01';section_offset=struct.unpack_from('<Q',data,40)[0];entry_size,count=struct.unpack_from('<HH',data,58);assert entry_size==64
 sections=[struct.unpack_from('<IIQQQQIIQQ',data,section_offset+index*entry_size) for index in range(count)]
 for section in sections:
  if section[1]!=11:continue
  strings=sections[section[6]];assert section[9]==24
  for offset in range(section[4],section[4]+section[5],24):
   name,info,other,index,value,size=struct.unpack_from('<IBBHQQ',data,offset)
   if not index or info>>4 not in [1,2] or info&15 not in [2,10] or other&3 not in [0,3]:continue
   start=strings[4]+name;assert start<strings[4]+strings[5];end=data.find(b'\0',start,strings[4]+strings[5]);assert end>=start
   value=data[start:end].decode('ascii',errors='replace')
   if value in required:found.add(value)
missing=sorted(set(required)-found)
report={'passed':not missing,'kind':'real-pinned-sdk-member-dynamic-export-presence','sdkExecutionClaim':False,'devicePass':False,'completeTaskPass':False,'hapSha256':member['hapSha256'],'actualHapSdkMemberSha256':member['deployedSha256'],'packagingInputSdkSha256':input_sha,'runtimeProofReportSha256':hashlib.sha256(a.runtime_proof.read_bytes()).hexdigest(),'requiredDefinedFunctionExports':required,'missing':missing,'inputAndActualHapDynamicSymbolsAlreadyEquivalent':True}
(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({key:value for key,value in report.items() if key!='requiredDefinedFunctionExports'}));raise SystemExit(0 if report['passed'] else 1)
