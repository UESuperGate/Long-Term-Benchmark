"""Check native call signatures against the pinned generated Android bindings."""
import argparse,hashlib,json,pathlib,re,sys
ROOT=pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
from sdk_versions import SDK_ABI_VERSIONS
parser=argparse.ArgumentParser()
parser.add_argument('--sdk-version', choices=SDK_ABI_VERSIONS, default='0.2.34')
sdk_version=parser.parse_args().sdk_version
binding=ROOT/f'_sources/matrix-components-{sdk_version}/sdk/sdk-android/src/main/kotlin/org/matrix/rustcomponents/sdk/matrix_sdk_ffi.kt'
core_binding=binding.parents[4]/'uniffi/matrix_sdk/matrix_sdk.kt'
source=ROOT/'clients/element-x-android/native/matrix_bridge.cpp'
kotlin=binding.read_text(encoding='utf8');cpp=source.read_text(encoding='utf8')
enabled_versions=SDK_ABI_VERSIONS[sdk_version]
active_paths=[]
active_cpp=[]
for line in cpp.splitlines(keepends=True):
    version=re.fullmatch(r'#if defined\(LTB_MATRIX_SDK_(\d+)\)\s*',line)
    directive=line.strip()
    if version:active_paths.append(version[1] in enabled_versions)
    elif directive=='#else':active_paths[-1]=not active_paths[-1]
    elif directive=='#endif':active_paths.pop()
    elif all(active_paths):active_cpp.append(line)
assert not active_paths
cpp=''.join(active_cpp)
receipt_type=re.search(r'enum class ReceiptType\s*\{(.*?)companion object',kotlin,re.S)
assert receipt_type and re.findall(r'\b(READ_PRIVATE|READ|FULLY_READ)\s*[,;]',receipt_type[1])==['READ','READ_PRIVATE','FULLY_READ']
if '0242' in enabled_versions:
    assert re.search(r'4\s*->\s*SlidingSyncVersionBuilder\.DiscoverProxy\b',kotlin)
    assert re.search(r'5\s*->\s*SlidingSyncVersionBuilder\.DiscoverNative\b',kotlin)
native_symbol=r'uniffi_matrix_sdk_(?:ffi_)?\w+|ffi_matrix_sdk_rustbuffer_free'
declarations={name:(args,result) for name,args,result in re.findall(r'fun ('+native_symbol+r')\((.*?)\)\s*:\s*([\w.]+)',kotlin+'\n'+core_binding.read_text(encoding='utf8'),re.S)}
receipt_record=re.search(r'data class Receipt\s*\(([^)]*)\)',kotlin)
assert receipt_record and re.findall(r'var `([^`]+)`: ([\w.?]+)',receipt_record[1])==[('timestamp','kotlin.ULong?')]
receipt_args,receipt_result=declarations['uniffi_matrix_sdk_ffi_fn_method_eventtimelineitem_read_receipts']
assert re.findall(r':\s*([\w.]+)',receipt_args)==['Pointer','UniffiRustCallStatus'] and receipt_result=='RustBuffer.ByValue'
assert re.search(r'@Structure.FieldOrder\("call", "uniffiFree"\)\s*internal open class UniffiVTableCallbackInterfaceTypingNotificationsListener',kotlin)
profile_record=re.search(r'data class UserProfile\s*\(([^)]*)\)',kotlin)
assert profile_record and re.findall(r'var `([^`]+)`: ([\w.?]+)',profile_record[1])==[
    ('userId','kotlin.String'),('displayName','kotlin.String?'),('avatarUrl','kotlin.String?')]
direct_room_record=re.search(r'data class CreateRoomParameters\s*\((.*?)\)\s*\{',kotlin,re.S)
assert direct_room_record and re.findall(r'var `([^`]+)`:',direct_room_record[1])==[
    'name','topic','isEncrypted','isDirect','visibility','preset','invite','avatar','powerLevelContentOverride']
for enum,variants in [('RoomPreset',['PRIVATE_CHAT','PUBLIC_CHAT','TRUSTED_PRIVATE_CHAT']),('RoomVisibility',['PUBLIC','PRIVATE'])]:
    declaration=re.search(r'enum class '+enum+r'\s*\{(.*?)companion object',kotlin,re.S)
    converter=re.search(r'object FfiConverterType'+enum+r'\b(.*?buf\.putInt\(value\.ordinal \+ 1\))',kotlin,re.S)
    assert declaration and re.findall(r'^\s*([A-Z_]+)\s*[,;]',declaration[1],re.M)==variants
    assert converter and enum+'.values()[buf.getInt() - 1]' in converter[1]
types={'void':'Unit','void*':'Pointer','Buffer':'RustBuffer.ByValue','Status*':'UniffiRustCallStatus','int8_t':'Byte','uint16_t':'Short','uint32_t':'Int','uint64_t':'Long','TimelineVTable*':'UniffiVTableCallbackInterfaceTimelineListener','RecoveryProgressVTable*':'UniffiVTableCallbackInterfaceEnableRecoveryProgressListener','TypingVTable*':'UniffiVTableCallbackInterfaceTypingNotificationsListener'}
checked=[]
for result,args,name in re.findall(r'symbol<([\w*]+)\(\*\)\(([^)]*)\)>\("('+native_symbol+r')"\)',cpp):
    assert name in declarations,name
    expected_args,expected_result=declarations[name]
    expected_args=re.findall(r':\s*([\w.]+)',expected_args)
    actual_args=[] if args in ['', 'void'] else [types[x] for x in args.split(',')]
    assert (actual_args,types[result])==(expected_args,expected_result),(name,actual_args,result,expected_args,expected_result)
    checked.append(name)
async_types={}
for block in re.split(r'override suspend fun ',kotlin)[1:]:
    call=re.search(r'UniffiLib.INSTANCE.(uniffi_matrix_sdk_ffi_fn_\w+)\(',block)
    complete=re.search(r'ffi_matrix_sdk_ffi_rust_future_complete_(\w+)\(',block)
    if call and complete:async_types[call[1]]=complete[1]
def future_errors(text):
    errors=[];count=0
    for expression,kind in re.findall(r'Future \w+\((.*?),"(pointer|void|rust_buffer|i8)"\)',text):
        names=re.findall(r'"(uniffi_matrix_sdk_ffi_fn_\w+)"',expression)
        for name in names:
            if name in async_types:
                count+=1
                if kind!=async_types[name]:errors.append((name,kind,async_types[name]))
    return errors,count
errors,count=future_errors(cpp);assert not errors,errors
assert count>=12,count
# UniFFI retains a pointer, not a copied vtable. Its storage must outlive callbacks.
macro=ROOT.parent/'.tools/rust-ohos/cargo/registry/src/index.crates.io-1949cf8c6b5b557f/uniffi_macros-0.28.0/src/export/callback_interface.rs'
assert 'vtable: ::std::ptr::NonNull<#vtable_type>' in macro.read_text(encoding='utf8')
assert 'static TimelineVTable timeline_vtable' in cpp
assert 'symbol<void(*)(TimelineVTable*)>' in cpp and '(&timeline_vtable)' in cpp
assert 'static TypingVTable typing_vtable' in cpp
assert 'symbol<void(*)(TypingVTable*)>' in cpp and '(&typing_vtable)' in cpp
assert re.search(r'w->operation=="typingUsers"[^\n]*napi_create_string_utf8',cpp)
# The exact previously crashing logout signature must be rejected by this check.
old=cpp.replace('"uniffi_matrix_sdk_ffi_fn_method_client_logout")(clone_client(w.handle)),"rust_buffer"','"uniffi_matrix_sdk_ffi_fn_method_client_logout")(clone_client(w.handle)),"void"')
assert old!=cpp and any('client_logout' in row[0] for row in future_errors(old)[0])
print(json.dumps({'passed':True,'agentResult':False,'sdkVersion':sdk_version,'staticCalls':len(checked),'asyncCalls':count,'logoutRegressionDetected':True,'adapterSha256':hashlib.sha256(source.read_bytes()).hexdigest(),'bindingsSha256':hashlib.sha256(binding.read_bytes()).hexdigest(),'coreBindingsSha256':hashlib.sha256(core_binding.read_bytes()).hexdigest(),'limitations':'Dynamically selected symbols require source review and native device regression.'},indent=2))
