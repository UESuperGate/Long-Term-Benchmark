"""Validate every explicit modern bridge call against official generated bindings."""
import argparse,hashlib,json,pathlib,re,sys
ROOT=pathlib.Path(__file__).resolve().parents[3]
p=argparse.ArgumentParser();p.add_argument('--sdk-version',choices=['26.05.6','26.08.19'],required=True);a=p.parse_args()
binding=ROOT/f'_sources/matrix-components-{a.sdk_version}/sdk/sdk-android/src/main/kotlin/org/matrix/rustcomponents/sdk/matrix_sdk_ffi.kt'
kotlin=binding.read_text(encoding='utf8')+'\n'+(binding.parents[4]/'uniffi/matrix_sdk/matrix_sdk.kt').read_text(encoding='utf8');source=ROOT/'clients/element-x-android/native/matrix_bridge_modern.cpp';cpp=source.read_text(encoding='utf8').replace('#include "matrix_link_modern.inc"',(source.parent/'matrix_link_modern.inc').read_text(encoding='utf8')).replace('#include "matrix_oauth_modern.inc"',(source.parent/'matrix_oauth_modern.inc').read_text(encoding='utf8')).replace('#include "matrix_recovery_modern.inc"',(source.parent/'matrix_recovery_modern.inc').read_text(encoding='utf8'))
cpp=cpp.replace('#include \"matrix_rooms_modern.inc\"',(source.parent/'matrix_rooms_modern.inc').read_text(encoding='utf8'))
cpp=cpp.replace('#include "matrix_timeline_modern.inc"',(source.parent/'matrix_timeline_modern.inc').read_text(encoding='utf8'))
cpp=cpp.replace('#include "matrix_typing_modern.inc"',(source.parent/'matrix_typing_modern.inc').read_text(encoding='utf8'))
cpp=cpp.replace('#include "matrix_event_actions_modern.inc"',(source.parent/'matrix_event_actions_modern.inc').read_text(encoding='utf8'))
cpp=cpp.replace('#include "matrix_media_modern.inc"',(source.parent/'matrix_media_modern.inc').read_text(encoding='utf8'))
cpp=cpp.replace('#include "matrix_upload_modern.inc"',(source.parent/'matrix_upload_modern.inc').read_text(encoding='utf8'))
cpp=cpp.replace('#include "matrix_members_modern.inc"',(source.parent/'matrix_members_modern.inc').read_text(encoding='utf8'))
active=[];lines=[]
for line in cpp.splitlines():
 if line.startswith('#if defined(LTB_MATRIX_SDK_260819)'):active.append(a.sdk_version=='26.08.19')
 elif line=='#else':active[-1]=not active[-1]
 elif line=='#endif':active.pop()
 elif all(active):lines.append(line)
cpp='\n'.join(lines)
declarations={n:(re.findall(r':\s*([\w.]+)',args),result) for n,args,result in re.findall(r'(?:external )?fun (\w+)\((.*?)\)\s*:\s*([\w.]+)',kotlin,re.S)}
types={'uint64_t':'Long','uint16_t':'Short','uint32_t':'Int','int8_t':'Byte','void':'Unit','Buffer':'RustBuffer','Status*':'UniffiRustCallStatus'}
def normalize(t):return t.replace('.ByValue','')
checked=[]
for result,args,name in re.findall(r'symbol<([\w*]+)\(\*\)\(([^)]*)\)>\("(uniffi_matrix_sdk_(?:ffi_)?fn_\w+)"\)',cpp):
 assert name in declarations,name
 expected,ret=declarations[name]
 if args in ['LinkVTable*','TimelineVTable*','TypingVTable*']:
  callback=('TypingNotificationsListener' if args=='TypingVTable*' else 'TimelineListener' if args=='TimelineVTable*' else 'EnableRecoveryProgressListener' if 'enablerecovery' in name else 'GrantGeneratedQrLoginProgressListener' if 'grantgenerated' in name else 'GrantQrLoginProgressListener' if 'grantqr' in name else 'GeneratedQrLoginProgressListener' if 'generatedqr' in name else 'QrLoginProgressListener')
  assert expected==['UniffiVTableCallbackInterface'+callback] and ret=='Unit',(name,expected,ret)
  field_order='call' if args=='TypingVTable*' else 'onUpdate'
  assert '@Structure.FieldOrder("uniffiFree", "uniffiClone", "'+field_order+'")' in kotlin
  checked.append(name);continue
 actual=[] if not args else [types[t] for t in args.split(',')]
 assert (actual,types[result])==([normalize(t) for t in expected],normalize(ret)),(name,actual,result,expected,ret)
 checked.append(name)
# Both string-selected accessors must have the same signature.
for name in ['user_id','device_id']:
 assert tuple(map(normalize,declarations['uniffi_matrix_sdk_ffi_fn_method_client_'+name][0]))==('Long','UniffiRustCallStatus')
 assert normalize(declarations['uniffi_matrix_sdk_ffi_fn_method_client_'+name][1])=='RustBuffer'
async_kinds={}
for block in re.split(r'override suspend fun ',kotlin)[1:]:
 call=re.search(r'UniffiLib\.(uniffi_matrix_sdk_(?:ffi_)?fn_\w+)\(',block)
 future=re.search(r'ffi_matrix_sdk_ffi_rust_future_complete_(\w+)\(',block)
 if call and future:async_kinds[call[1]]=future[1]
async_checked=[]
for name,kind in re.findall(r'Future \w+\(symbol<.*?>\("(uniffi_matrix_sdk_(?:ffi_)?fn_\w+)"\).*?,"(u64|void|i8|rust_buffer)"\);',cpp):
 assert async_kinds[name]==kind,(name,kind,async_kinds[name]);async_checked.append(name)
for block in cpp.split('\nstatic ')[1:]:
 alias=re.search(r'auto method=symbol<.*?>\("(uniffi_matrix_sdk_ffi_fn_\w+)"\)',block)
 future=re.search(r'Future request\(method\(.*?,"(u64|void|i8|rust_buffer)"\);',block)
 if alias and future:
  assert async_kinds[alias[1]]==future[1],(alias[1],future[1],async_kinds[alias[1]])
  async_checked.append(alias[1])
assert len(async_checked)==(67 if a.sdk_version=='26.08.19' else 66),async_checked
for method in ['generate','scan']:
 assert async_kinds['uniffi_matrix_sdk_ffi_fn_method_grantloginwithqrcodehandler_'+method]=='void'
 assert async_kinds['uniffi_matrix_sdk_ffi_fn_method_loginwithqrcodehandler_'+method]=='void'
for converter in ['GrantGeneratedQrLoginProgress','GrantQrLoginProgress']:
 block=re.search(r'public object FfiConverterType'+converter+r'\s*:.*?override fun allocationSize',kotlin,re.S)
 assert block
 assert ('FfiConverterTypeContinuationMessageSender.read(buf)' in block[0])==(a.sdk_version=='26.08.19')
for enum_name,variants in [('RecoveryState',['UNKNOWN','ENABLED','DISABLED','INCOMPLETE']),('BackupState',['UNKNOWN','CREATING','ENABLING','RESUMING','ENABLED','DOWNLOADING','DISABLING']),('VerificationState',['UNKNOWN','VERIFIED','UNVERIFIED'])]:
 declaration=re.search(r'enum class '+enum_name+r'\s*\{(.*?)companion object',kotlin,re.S)
 assert declaration and re.findall(r'^\s*([A-Z_]+)\s*[,;]',declaration[1],re.M)==variants
notification_mode=re.search(r'enum class RoomNotificationMode\s*\{(.*?)companion object',kotlin,re.S)
assert notification_mode and re.findall(r'^\s*([A-Z_]+)\s*[,;]',notification_mode[1],re.M)==['ALL_MESSAGES','MENTIONS_AND_KEYWORDS_ONLY','MUTE']
member_role=re.search(r'enum class RoomMemberRole\s*\{(.*?)companion object',kotlin,re.S)
assert member_role and re.findall(r'^\s*([A-Z_]+)\s*[,;]',member_role[1],re.M)==['CREATOR','ADMINISTRATOR','MODERATOR','USER']
for method in ['recovery_state','backup_state','verification_state']:
 args,ret=declarations['uniffi_matrix_sdk_ffi_fn_method_encryption_'+method]
 assert args==['Long','UniffiRustCallStatus'] and normalize(ret)=='RustBuffer'
session_record=re.search(r'data class Session\s*\((.*?)\)\s*\{',kotlin,re.S)
assert session_record and re.findall(r'var `([^`]+)`:',session_record[1])==['accessToken','refreshToken','userId','deviceId','homeserverUrl','oauthData','slidingSyncVersion']
oauth_record=re.search(r'data class OAuthConfiguration\s*\((.*?)\)\s*\{',kotlin,re.S)
assert oauth_record and re.findall(r'var `([^`]+)`:',oauth_record[1])==['clientName','redirectUri','clientUri','logoUri','tosUri','policyUri','staticRegistrations']
enum=re.search(r'enum class SlidingSyncVersionBuilder\s*\{(.*?)companion object',kotlin,re.S)
assert enum and re.findall(r'^\s*([A-Z_]+)\s*[,;]',enum[1],re.M)==['NONE','NATIVE','DISCOVER_NATIVE']
version_enum=re.search(r'enum class SlidingSyncVersion\s*\{(.*?)companion object',kotlin,re.S)
assert version_enum and re.findall(r'^\s*([A-Z_]+)\s*[,;]',version_enum[1],re.M)==['NONE','NATIVE']
assert len(checked)==(138 if a.sdk_version=='26.08.19' else 136),checked
for converter,variant,field in [('EventOrTransactionId','EventId','eventId'),('EditedContent','RoomMessage','content')]:
 block=re.search(r'public object FfiConverterType'+converter+r'\s*:.*?override fun allocationSize',kotlin,re.S)
 assert block and re.search(r'\b1 -> '+converter+r'\.'+variant+r'\(',block[0]),converter
 declaration=re.search(r'sealed class '+converter+r'.*?data class '+variant+r'\((.*?)\)',kotlin,re.S)
 assert declaration and re.findall(r'val `([^`]+)`:',declaration[1])==[field]
receipt=re.search(r'enum class ReceiptType\s*\{(.*?)companion object',kotlin,re.S)
assert receipt and re.findall(r'^\s*([A-Z_]+)\s*[,;]',receipt[1],re.M)==['READ','READ_PRIVATE','FULLY_READ']
receipt_converter=re.search(r'public object FfiConverterTypeReceiptType\s*:.*?\n\}',kotlin,re.S)
assert receipt_converter and 'buf.putInt(value.ordinal + 1)' in receipt_converter[0]
typing_table=re.search(r'@Structure.FieldOrder\(([^)]*)\)\s*internal open class UniffiVTableCallbackInterfaceTypingNotificationsListener\(',kotlin)
assert typing_table and re.findall(r'"([^"]+)"',typing_table[1])==['uniffiFree','uniffiClone','call']
typing_callback=re.search(r'interface UniffiCallbackInterfaceTypingNotificationsListenerMethod0\s*:[^{]+\{\s*fun callback\((.*?)\)',kotlin,re.S)
assert typing_callback and re.findall(r':\s*([\w.]+)',typing_callback[1])==['Long','RustBuffer.ByValue','Pointer','UniffiRustCallStatus']
assert 'void(*call)(uint64_t,Buffer,void*,Status*)' in cpp
objects=['clientbuilder','sqlitestorebuilder','client','homeserverlogindetails','qrcodedata','grantloginwithqrcodehandler','checkcodesender','encryption','loginwithqrcodehandler','room','timelineevent','syncservicebuilder','syncservice']
objects+=['timeline','taskhandle','sendhandle','roomlistservice','roommessageeventcontentwithoutrelation']
objects+=['notificationsettings']
objects+=['roommembersiterator','roompowerlevels']
objects+=['mediasource','mediafilehandle']
objects+=['sendattachmentjoinhandle']
upload_fields=['source','caption','formattedCaption','mentions','inReplyTo']+(['extraContentJson'] if a.sdk_version=='26.08.19' else [])
for name,fields in [('UploadParameters',upload_fields),('FileInfo',['mimetype','size','thumbnailInfo','thumbnailSource']),('ImageInfo',['height','width','mimetype','size','thumbnailInfo','thumbnailSource','blurhash','isAnimated'])]:
 declaration=re.search(r'data class '+name+r'\s*\((.*?)\)\s*:',kotlin,re.S) if name!='UploadParameters' else re.search(r'data class '+name+r'\s*\((.*?)\)\s*\{',kotlin,re.S)
 assert declaration and re.findall(r'var `([^`]+)`:',declaration[1])==fields,(name,fields)
upload_converter=re.search(r'public object FfiConverterTypeUploadSource\s*:.*?override fun allocationSize',kotlin,re.S)
assert upload_converter and re.search(r'\b1 -> UploadSource\.File\(\s*FfiConverterString.read\(buf\)',upload_converter[0])
byte_array=re.search(r'public object FfiConverterByteArray\s*:.*?\n\}',kotlin,re.S)
assert byte_array and 'val len = buf.getInt()' in byte_array[0] and '4UL + value.size.toULong()' in byte_array[0] and 'buf.putInt(value.size)' in byte_array[0]
media_file=kotlin.split('override suspend fun `getMediaFile`(',1)[1].split('override suspend fun ',1)[0]
assert 'FfiConverterOptionalString.lower(`filename`)' in media_file and 'FfiConverterOptionalString.lower(`tempDir`)' in media_file
if a.sdk_version=='26.08.19':objects.append('continuationmessagesender')
for obj in objects:
 for action,result in [('clone','Long'),('free','Unit')]:
  args,ret=declarations[f'uniffi_matrix_sdk_ffi_fn_{action}_{obj}']
  assert args==['Long','UniffiRustCallStatus'] and ret==result,(obj,action,args,ret)
for record_name,fields in [('SyncSettingsV2',['timeoutMs','fullState']),('SyncResponseV2',['nextBatch','rooms']),('SyncResponseRoomsV2',['invited','joined','left','knocked'])]:
 declaration=re.search(r'data class '+record_name+r'\s*\((.*?)\)\s*\{',kotlin,re.S)
 assert declaration and re.findall(r'var `([^`]+)`:',declaration[1])==fields,(record_name,fields)
for converter,tag,variant in [('TimelineEventContent',1,'MessageLike'),('MessageLikeEventContent',16,'RoomMessage'),('MessageType',8,'Text')]:
 block=re.search(r'public object FfiConverterType'+converter+r'\s*:.*?override fun allocationSize',kotlin,re.S)
 assert block and re.search(r'\b'+str(tag)+r' -> '+converter+r'\.'+variant+r'\(',block[0]),converter
for record_name,fields in [('TextMessageContent',['body','formatted']),('FormattedBody',['format','body'])]:
 declaration=re.search(r'data class '+record_name+r'\s*\((.*?)\)\s*\{',kotlin,re.S)
 assert declaration and re.findall(r'var `([^`]+)`:',declaration[1])==fields,(record_name,fields)
block=kotlin.split('sealed class MessageLikeEventContent:')[1]
room_message=re.search(r'data class RoomMessage\s*\((.*?)\)\s*:',block,re.S)
assert room_message and re.findall(r'val `([^`]+)`:',room_message[1])==['messageType','inReplyToEventId']
block=re.search(r'public object FfiConverterTypeMessageFormat\s*:.*?override fun allocationSize',kotlin,re.S)
assert block and '1 -> MessageFormat.Html' in block[0]
profile_fields=['userId','displayName','avatarUrl']+(['status','call'] if a.sdk_version=='26.08.19' else [])
profile=re.search(r'data class UserProfile\s*\((.*?)\)\s*\{',kotlin,re.S)
assert profile and re.findall(r'var `([^`]+)`:',profile[1])==profile_fields
if a.sdk_version=='26.08.19':
 for name,fields in [('UserStatus',['emoji','text']),('UserCall',['callJoinedTs'])]:
  declaration=re.search(r'data class '+name+r'\s*\((.*?)\)\s*\{',kotlin,re.S)
  assert declaration and re.findall(r'var `([^`]+)`:',declaration[1])==fields
parameters=re.search(r'data class CreateRoomParameters\s*\((.*?)\)\s*\{',kotlin,re.S)
assert parameters and re.findall(r'var `([^`]+)`:',parameters[1])==['name','topic','isEncrypted','isDirect','visibility','preset','invite','avatar','powerLevelContentOverride','joinRuleOverride','historyVisibilityOverride','canonicalAlias','isSpace']
preset=re.search(r'enum class RoomPreset\s*\{(.*?)companion object',kotlin,re.S)
assert preset and re.findall(r'^\s*([A-Z_]+)\s*[,;]',preset[1],re.M)==['PRIVATE_CHAT','PUBLIC_CHAT','TRUSTED_PRIVATE_CHAT']
visibility=re.search(r'public object FfiConverterTypeRoomVisibility\s*:.*?override fun allocationSize',kotlin,re.S)
assert visibility and '2 -> RoomVisibility.Private' in visibility[0]
# Error discriminants are ABI data: final inserts continuation errors before NotFound.
for converter,array in [('HumanQrGrantLoginError','grant_errors'),('HumanQrLoginError','login_errors')]:
 block=kotlin.split('public object FfiConverterType'+converter+' ')[1].split('override fun allocationSize')[0]
 declared=re.findall(r'(\d+) -> HumanQr\w+Exception\.(\w+)\(',block)
 table=re.search(r'static const char \*'+array+r'\[\]=\{(.*?)\};',cpp,re.S)
 assert table,array
 names=re.findall(r'"(\w+)"',table[1]);assert names[0]=='UnknownSdkError'
 assert [(str(index),name) for index,name in enumerate(names) if index]==declared,(converter,names,declared)
print(json.dumps({'passed':True,'kind':'modern-product-bridge-signatures','sdkVersion':a.sdk_version,'explicitCalls':len(checked),'asyncCalls':len(async_checked),'symbols':checked,'sourceSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'roomsAdapterSha256':hashlib.sha256((source.parent/'matrix_rooms_modern.inc').read_bytes()).hexdigest(),'recoveryAdapterSha256':hashlib.sha256((source.parent/'matrix_recovery_modern.inc').read_bytes()).hexdigest(),'oauthAdapterSha256':hashlib.sha256((source.parent/'matrix_oauth_modern.inc').read_bytes()).hexdigest(),'linkAdapterSha256':hashlib.sha256((source.parent/'matrix_link_modern.inc').read_bytes()).hexdigest(),'bindingSha256':hashlib.sha256(binding.read_bytes()).hexdigest(),'fullClientParity':False},indent=2))
