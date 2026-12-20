"""Check newly used conversation symbols in the actual pinned SDK ELF."""
from pathlib import Path
import argparse,hashlib,json,mmap,struct
p=argparse.ArgumentParser();p.add_argument('--sdk-report',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--include-event-actions',action='store_true');p.add_argument('--include-media',action='store_true');p.add_argument('--include-uploads',action='store_true');a=p.parse_args()
out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
record=json.loads(a.sdk_report.read_text(encoding='utf8'));library=Path(record['artifact']['path'])
with library.open('rb') as stream:sha=hashlib.file_digest(stream,'sha256').hexdigest()
assert sha==record['artifact']['sha256']
required={'uniffi_matrix_sdk_ffi_fn_'+suffix for suffix in ['method_room_set_unread_flag','method_room_mark_as_read','method_timeline_send_read_receipt','method_room_typing_notice','method_room_enable_send_queue','init_callback_vtable_typingnotificationslistener','method_room_subscribe_to_typing_notifications','method_taskhandle_cancel','clone_taskhandle','free_taskhandle','method_room_room_info','clone_room','free_room']}
if a.include_event_actions:required.update('uniffi_matrix_sdk_ffi_fn_'+suffix for suffix in ['func_message_event_content_from_markdown','func_message_event_content_from_html','method_timeline_send','method_timeline_edit','method_timeline_send_reply','method_timeline_redact_event','method_timeline_toggle_reaction'])
if a.include_media:required.update('uniffi_matrix_sdk_ffi_fn_'+suffix for suffix in ['clone_mediasource','free_mediasource','constructor_mediasource_from_json','method_client_get_media_content','method_client_get_media_file','method_mediafilehandle_persist','clone_mediafilehandle','free_mediafilehandle'])
if a.include_uploads:required.update('uniffi_matrix_sdk_ffi_fn_'+suffix for suffix in ['method_timeline_send_file','method_timeline_send_image','method_sendattachmentjoinhandle_join','clone_sendattachmentjoinhandle','free_sendattachmentjoinhandle'])
found=set()
with library.open('rb') as stream,mmap.mmap(stream.fileno(),0,access=mmap.ACCESS_READ) as data:
 assert data[:6]==b'\x7fELF\x02\x01';section_offset=struct.unpack_from('<Q',data,40)[0];entry_size,count=struct.unpack_from('<HH',data,58);assert entry_size==64
 sections=[struct.unpack_from('<IIQQQQIIQQ',data,section_offset+i*entry_size) for i in range(count)]
 for section in sections:
  if section[1]!=11:continue
  strings=sections[section[6]];assert section[9]==24
  for offset in range(section[4],section[4]+section[5],24):
   name,info,other,index,value,size=struct.unpack_from('<IBBHQQ',data,offset)
   if not index or info>>4 not in [1,2] or info&15 not in [2,10] or other&3 not in [0,3]:continue
   start=strings[4]+name;end=data.find(b'\0',start,strings[4]+strings[5]);assert end>=start
   symbol=data[start:end].decode('ascii',errors='replace')
   if symbol in required:found.add(symbol)
report={'passed':required==found,'sdkExecutionClaim':False,'devicePass':False,'completeTaskPass':False,'sdkVersion':record['mavenSdk'],'sdkSha256':sha,'requiredDefinedFunctionExports':sorted(required),'missing':sorted(required-found)}
(out/'runner.py').write_bytes(Path(__file__).read_bytes());(out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf8');print(json.dumps(report));raise SystemExit(0 if report['passed'] else 1)
