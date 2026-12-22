// Platform adapter to the pinned Matrix SDK UniFFI ABI and the OHOS verification extension.
// The SDK owns protocol, cryptography, persistence and authentication behavior.
#include <napi/native_api.h>
#include <dlfcn.h>
#include <stdint.h>
#include <string.h>
#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <map>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <string>
#include <vector>

struct Buffer { uint64_t capacity, len; uint8_t *data; };
struct Bytes { int32_t len; const uint8_t *data; };
struct Status { int8_t code; Buffer error; };
static void *library;
static bool library_verified=false;
static std::mutex operation_mutex;
static std::map<uint64_t, void *> clients;
static std::map<uint64_t, void *> sync_services;
static uint64_t next_handle = 1;

template<typename T> static T symbol(const char *name) {
    void *value = dlsym(library, name);
    if (!value) throw std::runtime_error(std::string("Missing Matrix SDK interface: ") + name);
    return reinterpret_cast<T>(value);
}
static void release_buffer(Buffer value) {
    Status ignored{};
    symbol<void(*)(Buffer,Status*)>("ffi_matrix_sdk_ffi_rustbuffer_free")(value,&ignored);
}
static void check(Status status) {
    if (!status.code) return;
    std::string message = "Matrix SDK operation failed";
    // Prefer readable UniFFI error payloads. RecoveryError variants:
    // 1 BackupExistsOnServer, 2 Client(ClientError), 3 SecretStorage(string).
    // ClientError's common first variant is also a big-endian string.
    if (status.error.len >= 4) {
        const uint8_t *p=status.error.data;
        uint32_t variant=(uint32_t(p[0])<<24)|(uint32_t(p[1])<<16)|(uint32_t(p[2])<<8)|p[3];
        if(variant==1&&status.error.len==4)message="Backup already exists on the homeserver; disable recovery first";
        else if(status.error.len>=8){
            const uint8_t *s=status.error.data+4;
            uint32_t size=(uint32_t(s[0])<<24)|(uint32_t(s[1])<<16)|(uint32_t(s[2])<<8)|s[3];
            if(size<=status.error.len-8&&size<=16384)message.assign(reinterpret_cast<char*>(status.error.data+8),size);
        }
    }
    release_buffer(status.error);
    throw std::runtime_error(message);
}
static Buffer lower(const uint8_t *data,size_t size) {
    if (size>1024*1024) throw std::runtime_error("Matrix argument exceeds size limit");
    Status status{};Buffer value=symbol<Buffer(*)(Bytes,Status*)>("ffi_matrix_sdk_ffi_rustbuffer_from_bytes")({int32_t(size),data},&status);
    check(status);return value;
}
static Buffer lower(const std::string &text) { return lower(reinterpret_cast<const uint8_t*>(text.data()),text.size()); }
static Buffer lower(const std::vector<uint8_t> &bytes) { return lower(bytes.data(),bytes.size()); }
static std::vector<uint8_t> lift(Buffer value) {
    if (value.len>16*1024*1024) {release_buffer(value);throw std::runtime_error("Matrix response exceeds size limit");}
    if (!value.len) {release_buffer(value);return {};}
    std::vector<uint8_t> result(value.data,value.data+value.len);release_buffer(value);return result;
}
static Buffer optional(const std::string &text,bool present) {
    std::vector<uint8_t> value{uint8_t(present)};
    if(present){uint32_t n=text.size();for(int shift:{24,16,8,0})value.push_back(uint8_t(n>>shift));value.insert(value.end(),text.begin(),text.end());}
    return lower(value.data(),value.size());
}
struct Wake {
    std::mutex mutex;std::condition_variable condition;bool ready=false;int8_t result=1;
};
static std::mutex wake_mutex;
static std::map<uint64_t,std::shared_ptr<Wake>> pending_wakes;
static uint64_t next_wake=1;
static void wake(uint64_t handle,int8_t result) {
    std::shared_ptr<Wake> value;
    {std::lock_guard<std::mutex> lock(wake_mutex);auto found=pending_wakes.find(handle);if(found==pending_wakes.end())return;value=found->second;pending_wakes.erase(found);}
    {std::lock_guard<std::mutex> lock(value->mutex);value->result=result;value->ready=true;}
    value->condition.notify_one();
}
struct Future {
    uint64_t value;std::string type;
    Future(uint64_t v,const char *t):value(v),type(t){}
    ~Future(){symbol<void(*)(uint64_t)>(("ffi_matrix_sdk_ffi_rust_future_free_"+type).c_str())(value);}
    void wait(){
        auto deadline=std::chrono::steady_clock::now()+std::chrono::seconds(120);
        for(;;){
            auto poll=symbol<void(*)(uint64_t,void(*)(uint64_t,int8_t),uint64_t)>(("ffi_matrix_sdk_ffi_rust_future_poll_"+type).c_str());
            auto state=std::make_shared<Wake>();uint64_t handle;
            {std::lock_guard<std::mutex> lock(wake_mutex);handle=next_wake++;pending_wakes.emplace(handle,state);}
            poll(value,wake,handle);
            std::unique_lock<std::mutex> lock(state->mutex);
            bool ready=state->condition.wait_until(lock,deadline,[&]{return state->ready;});int8_t result=state->result;
            lock.unlock();{std::lock_guard<std::mutex> cleanup(wake_mutex);pending_wakes.erase(handle);}
            if(!ready){symbol<void(*)(uint64_t)>(("ffi_matrix_sdk_ffi_rust_future_cancel_"+type).c_str())(value);throw std::runtime_error("Matrix request timed out");}
            if(result==0)return;
        }
    }
    void *pointer(){wait();Status status{};void *result=symbol<void*(*)(uint64_t,Status*)>("ffi_matrix_sdk_ffi_rust_future_complete_pointer")(value,&status);check(status);return result;}
    void done(){wait();Status status{};symbol<void(*)(uint64_t,Status*)>("ffi_matrix_sdk_ffi_rust_future_complete_void")(value,&status);check(status);}
    bool boolean(){wait();Status status{};int8_t result=symbol<int8_t(*)(uint64_t,Status*)>("ffi_matrix_sdk_ffi_rust_future_complete_i8")(value,&status);check(status);return result!=0;}
    Buffer buffer(){wait();Status status{};Buffer result=symbol<Buffer(*)(uint64_t,Status*)>("ffi_matrix_sdk_ffi_rust_future_complete_rust_buffer")(value,&status);check(status);return result;}
    std::string text(){auto bytes=lift(buffer());return std::string(bytes.begin(),bytes.end());}
};
static void *clone_client(uint64_t handle) {
    auto found=clients.find(handle);if(found==clients.end())throw std::runtime_error("Matrix session is closed");
    Status status{};void *value=symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_clone_client")(found->second,&status);check(status);return value;
}
static void free_object(void *value,const char *name){Status status{};symbol<void(*)(void*,Status*)>(name)(value,&status);check(status);}
static void *clone_object(void *value,const char *name){Status status{};void *copy=symbol<void*(*)(void*,Status*)>(name)(value,&status);check(status);return copy;}
struct Object {
    void *value=nullptr;std::string type;
    Object(void *v,const char *t):value(v),type(t){}
    Object(const Object&)=delete;Object&operator=(const Object&)=delete;
    ~Object(){if(value)try{free_object(value,("uniffi_matrix_sdk_ffi_fn_free_"+type).c_str());}catch(...){}}
    void *copy()const{return clone_object(value,("uniffi_matrix_sdk_ffi_fn_clone_"+type).c_str());}
    Buffer buffer(const char *method)const{Status s{};auto b=symbol<Buffer(*)(void*,Status*)>(("uniffi_matrix_sdk_ffi_fn_method_"+type+"_"+method).c_str())(copy(),&s);check(s);return b;}
    std::string text(const char *method)const{auto b=lift(buffer(method));return std::string(b.begin(),b.end());}
    bool boolean(const char *method)const{Status s{};auto value=symbol<int8_t(*)(void*,Status*)>(("uniffi_matrix_sdk_ffi_fn_method_"+type+"_"+method).c_str())(copy(),&s);check(s);return value!=0;}
};
struct OidcAuthorization {
    void *value;
    explicit OidcAuthorization(void *authorization):value(authorization){}
    OidcAuthorization(const OidcAuthorization&)=delete;
    OidcAuthorization&operator=(const OidcAuthorization&)=delete;
    ~OidcAuthorization(){if(value)try{free_object(value,"uniffi_matrix_sdk_fn_free_oidcauthorizationdata");}catch(...){}}
    void *copy()const{return clone_object(value,"uniffi_matrix_sdk_fn_clone_oidcauthorizationdata");}
};
static std::map<uint64_t,std::unique_ptr<OidcAuthorization>> oidc_logins;
static constexpr const char *oidc_callback="io.element.x.harmony://oidc/callback";
static void abort_oidc_login(uint64_t client){
    auto entry=oidc_logins.find(client);
    if(entry==oidc_logins.end())return;
    auto authorization=std::move(entry->second);oidc_logins.erase(entry);
    Future abort(symbol<uint64_t(*)(void*,void*)>("uniffi_matrix_sdk_ffi_fn_method_client_abort_oidc_login")(clone_client(client),authorization->copy()),"void");
    abort.done();
}
#if defined(LTB_MATRIX_SDK_0240)
struct IdentityReset {
    Object handle;
    uint64_t authentication;
    bool in_flight=false;
    IdentityReset(void *value,uint64_t mode):handle(value,"identityresethandle"),authentication(mode){}
};
static std::map<uint64_t,std::shared_ptr<IdentityReset>> identity_resets;
static bool cancel_identity_reset(uint64_t client){
    auto entry=identity_resets.find(client);
    if(entry==identity_resets.end())return false;
    Future cancel(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_identityresethandle_cancel")(entry->second->handle.copy()),"void");
    cancel.done();
    identity_resets.erase(entry);
    return true;
}
#endif
static std::string json_text(const std::string &value){
    static const char hex[]="0123456789abcdef";std::string result="\"";
    for(unsigned char c:value){if(c=='"'||c=='\\'){result+='\\';result+=char(c);}else if(c<32){result+="\\u00";result+=hex[c>>4];result+=hex[c&15];}else result+=char(c);}return result+'"';
}
static uint64_t read_number(const std::vector<uint8_t>&bytes,size_t &offset,size_t size){
    if(offset>bytes.size()||size>bytes.size()-offset)throw std::runtime_error("Invalid Matrix serialized response");
    uint64_t value=0;for(size_t i=0;i<size;i++)value=(value<<8)|bytes[offset++];return value;
}
static std::string optional_text(Buffer value){
    auto bytes=lift(value);size_t offset=0;auto present=read_number(bytes,offset,1);if(!present){if(bytes.size()!=1)throw std::runtime_error("Invalid Matrix optional text");return "";}
    if(present!=1)throw std::runtime_error("Invalid Matrix optional text");auto size=read_number(bytes,offset,4);
    if(size!=bytes.size()-offset)throw std::runtime_error("Invalid Matrix text length");return std::string(bytes.begin()+offset,bytes.end());
}
static void stop_sync(uint64_t handle){
    auto found=sync_services.find(handle);if(found==sync_services.end())return;
    Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_syncservice_stop")(clone_object(found->second,"uniffi_matrix_sdk_ffi_fn_clone_syncservice")),"void");future.done();
    free_object(found->second,"uniffi_matrix_sdk_ffi_fn_free_syncservice");sync_services.erase(found);
}
static void *optional_pointer(Buffer buffer){auto bytes=lift(buffer);size_t offset=0;auto present=read_number(bytes,offset,1);if(!present){if(bytes.size()!=1)throw std::runtime_error("Invalid optional object");return nullptr;}if(present!=1||bytes.size()!=9)throw std::runtime_error("Invalid optional object");return reinterpret_cast<void*>(read_number(bytes,offset,8));}
static std::string read_text(const std::vector<uint8_t>&bytes,size_t &offset){auto size=read_number(bytes,offset,4);if(size>bytes.size()-offset)throw std::runtime_error("Invalid serialized text");std::string text(bytes.begin()+offset,bytes.begin()+offset+size);offset+=size;return text;}
#if defined(LTB_MATRIX_SDK_0242)
// Android v0.5.3 restores an existing proxy as Proxy and an absent proxy as Native.
// The previous SDK stored this final field as Option<String>.
static void upgrade_session_sliding_sync(std::vector<uint8_t> &bytes){
    size_t offset=0;
    auto skip_text=[&](){
        auto size=read_number(bytes,offset,4);
        if(size>bytes.size()-offset)throw std::runtime_error("Invalid stored Matrix session");
        offset+=size;
    };
    auto skip_optional=[&](){
        auto present=read_number(bytes,offset,1);
        if(present>1)throw std::runtime_error("Invalid stored Matrix session");
        if(present)skip_text();
    };
    skip_text(); // Access token
    skip_optional(); // Refresh token
    skip_text(); // User ID
    skip_text(); // Device ID
    skip_text(); // Homeserver URL
    skip_optional(); // OIDC data
    const size_t version=offset;
    const auto tag=read_number(bytes,offset,1);
    const bool had_proxy=tag==1;
    if(had_proxy){
        skip_text();
        if(offset!=bytes.size())throw std::runtime_error("Invalid stored Matrix session");
    }else if(tag!=0||offset!=bytes.size())return; // Let the pinned SDK decode the current format.
    std::vector<uint8_t> migrated;
    migrated.reserve(bytes.size()+3);
    migrated.insert(migrated.end(),bytes.begin(),bytes.begin()+version);
    migrated.insert(migrated.end(),{0,0,0,uint8_t(had_proxy?2:3)}); // Proxy or Native
    if(had_proxy)migrated.insert(migrated.end(),bytes.begin()+version+1,bytes.end());
    std::fill(bytes.begin(),bytes.end(),0);
    bytes.swap(migrated);
}
#endif
struct TimelineState {
    std::mutex mutex;std::vector<void*> pending;std::vector<std::shared_ptr<Object>> items;
#if defined(LTB_MATRIX_SDK_0242)
    std::condition_variable initial_snapshot;
#endif
    // Keep MediaSource Arc clones keyed by timeline item id so encrypted m.image
    // download does not depend on JSON round-trips through ArkTS.
    std::map<std::string,std::shared_ptr<Object>> media;
    std::shared_ptr<Object> timeline,task,typing_task,typing_room;std::string room,error;
    std::vector<std::string> typing_users;
    bool sent_typing=false;
    ~TimelineState(){for(auto p:pending)try{free_object(p,"uniffi_matrix_sdk_ffi_fn_free_timelinediff");}catch(...){}}
};
static std::mutex listener_mutex;
using Timelines=std::map<uint64_t,std::shared_ptr<TimelineState>>;
static Timelines listeners,timelines;
static std::map<uint64_t,std::weak_ptr<TimelineState>> typing_listeners;
#if defined(LTB_MATRIX_SDK_0242)
static Timelines pinned_timelines,focused_timelines;
#endif
static uint64_t next_listener=1;
static void timeline_update(uint64_t handle,Buffer diff,void*,Status *status){
    std::vector<void*> pointers;
    try{
        auto bytes=lift(diff);size_t offset=0;auto count=read_number(bytes,offset,4);
        if(count>(bytes.size()-offset)/8)throw std::runtime_error("Invalid timeline updates");
        for(size_t i=0;i<count;++i)pointers.push_back(reinterpret_cast<void*>(read_number(bytes,offset,8)));
        std::shared_ptr<TimelineState> state;
        {std::lock_guard<std::mutex> lock(listener_mutex);auto found=listeners.find(handle);if(found!=listeners.end())state=found->second;}
        if(state){
            std::lock_guard<std::mutex> lock(state->mutex);state->pending.insert(state->pending.end(),pointers.begin(),pointers.end());pointers.clear();
#if defined(LTB_MATRIX_SDK_0242)
            state->initial_snapshot.notify_all();
#endif
        }
        for(auto p:pointers)free_object(p,"uniffi_matrix_sdk_ffi_fn_free_timelinediff");status->code=0;
    }catch(...){for(auto p:pointers)try{free_object(p,"uniffi_matrix_sdk_ffi_fn_free_timelinediff");}catch(...){}status->code=2;status->error=lower(std::string("Timeline callback failed"));}
}
static void timeline_free(uint64_t handle){std::lock_guard<std::mutex> lock(listener_mutex);listeners.erase(handle);}
struct TimelineVTable {void(*update)(uint64_t,Buffer,void*,Status*);void(*free)(uint64_t);};
static TimelineVTable timeline_vtable{timeline_update,timeline_free};
static void typing_update(uint64_t handle,Buffer payload,void*,Status *status){
    try{
        auto bytes=lift(payload);
        size_t offset=0;
        auto count=read_number(bytes,offset,4);
        if(count>(bytes.size()-offset)/4)throw std::runtime_error("Invalid typing user list");
        std::vector<std::string> users;
        for(uint64_t i=0;i<count;++i)users.push_back(read_text(bytes,offset));
        if(offset!=bytes.size())throw std::runtime_error("Invalid typing notification payload");
        std::shared_ptr<TimelineState> state;
        {
            std::lock_guard<std::mutex> lock(listener_mutex);
            auto found=typing_listeners.find(handle);
            if(found!=typing_listeners.end())state=found->second.lock();
        }
        if(state){
            std::lock_guard<std::mutex> lock(state->mutex);
            state->typing_users=std::move(users);
        }
        status->code=0;
    }catch(...){status->code=2;status->error=lower(std::string("Typing notification callback failed"));}
}
static void typing_free(uint64_t handle){
    std::lock_guard<std::mutex> lock(listener_mutex);
    typing_listeners.erase(handle);
}
struct TypingVTable {void(*on_update)(uint64_t,Buffer,void*,Status*);void(*free)(uint64_t);};
static TypingVTable typing_vtable{typing_update,typing_free};
// EnableRecoveryProgressListener: ignore progress payloads; free the UniFFI buffer.
static void recovery_progress_update(uint64_t,Buffer status,void*,Status *call_status){
    // lift() always frees the UniFFI buffer, including on size errors.
    try{lift(status);call_status->code=0;}catch(...){call_status->code=2;call_status->error=lower(std::string("Recovery progress callback failed"));}
}
static void recovery_progress_free(uint64_t){}
struct RecoveryProgressVTable{void(*on_update)(uint64_t,Buffer,void*,Status*);void(*free)(uint64_t);};
static RecoveryProgressVTable recovery_progress_vtable{recovery_progress_update,recovery_progress_free};
static uint64_t next_recovery_listener=1;
static std::string enum_label(Buffer buffer,const char *const *labels,size_t count,const char *unknown){
    auto bytes=lift(buffer);size_t offset=0;auto value=read_number(bytes,offset,4);
    if(offset!=bytes.size()||value<1||value>count)throw std::runtime_error(std::string("Invalid ")+unknown+" state");
    return labels[value-1];
}
static void cancel_listener(std::shared_ptr<Object> &task){
    if(task){Status status{};symbol<void(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_taskhandle_cancel")(task->copy(),&status);check(status);task.reset();}
}
static void send_typing_notice(TimelineState &state,bool typing){
    if(!state.typing_room||(!typing&&!state.sent_typing))return;
    Future notice(symbol<uint64_t(*)(void*,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_room_typing_notice")(state.typing_room->copy(),typing?1:0),"void");
    notice.done();
    state.sent_typing=typing;
}
static void cancel_timeline_listener(TimelineState &state){
    try{send_typing_notice(state,false);}catch(...){/* The server expires the room notice. */}
    cancel_listener(state.typing_task);
    cancel_listener(state.task);
}
static void remove_timeline(Timelines &entries,uint64_t handle){
    auto found=entries.find(handle);if(found==entries.end())return;
    cancel_timeline_listener(*found->second);
    entries.erase(found);
}
static void close_timeline(uint64_t handle){
#if defined(LTB_MATRIX_SDK_0242)
    remove_timeline(pinned_timelines,handle);
    remove_timeline(focused_timelines,handle);
#endif
    remove_timeline(timelines,handle);
}
static std::shared_ptr<TimelineState> current_timeline(uint64_t handle){auto found=timelines.find(handle);if(found==timelines.end())throw std::runtime_error("Open a conversation first");return found->second;}
static void apply_updates(TimelineState &state){
    std::vector<void*> pending;{std::lock_guard<std::mutex> lock(state.mutex);pending.swap(state.pending);}
    std::vector<std::shared_ptr<Object>> diffs;for(auto p:pending)diffs.push_back(std::make_shared<Object>(p,"timelinediff"));
    for(auto &diff:diffs){
        auto change=lift(diff->buffer("change"));size_t pos=0;auto kind=read_number(change,pos,4);
        if(kind==2){state.items.clear();continue;}
        if(kind==8||kind==9){if(state.items.empty())throw std::runtime_error("Invalid timeline removal");state.items.erase(kind==8?state.items.end()-1:state.items.begin());continue;}
        // SDK 0.2.34 has no truncate-length accessor. Re-subscribe to a complete
        // SDK snapshot instead of guessing the new length or dropping events.
        if(kind==10)throw std::runtime_error("Timeline snapshot needs refresh");
        const char *method=kind==1?"append":kind==3?"insert":kind==4?"set":kind==5?"remove":kind==6?"push_back":kind==7?"push_front":kind==11?"reset":nullptr;
        if(!method)throw std::runtime_error("Unknown timeline update");
        auto bytes=lift(diff->buffer(method));pos=0;if(read_number(bytes,pos,1)!=1)throw std::runtime_error("Missing timeline update");
        if(kind==1||kind==11){
            auto count=read_number(bytes,pos,4);if(count>(bytes.size()-pos)/8)throw std::runtime_error("Invalid timeline snapshot");
            std::vector<std::shared_ptr<Object>> values;for(size_t i=0;i<count;++i)values.push_back(std::make_shared<Object>(reinterpret_cast<void*>(read_number(bytes,pos,8)),"timelineitem"));
            if(kind==11)state.items.clear();state.items.insert(state.items.end(),values.begin(),values.end());
        }else if(kind==3||kind==4||kind==5){
            auto index=read_number(bytes,pos,4);
            std::shared_ptr<Object> item;if(kind!=5)item=std::make_shared<Object>(reinterpret_cast<void*>(read_number(bytes,pos,8)),"timelineitem");
            if(index>state.items.size()||(kind!=3&&index==state.items.size()))throw std::runtime_error("Invalid timeline index");
            if(kind==3)state.items.insert(state.items.begin()+index,item);else if(kind==4)state.items[index]=item;else state.items.erase(state.items.begin()+index);
        }else {auto item=std::make_shared<Object>(reinterpret_cast<void*>(read_number(bytes,pos,8)),"timelineitem");state.items.insert(kind==6?state.items.end():state.items.begin(),item);}
    }
}
// Decode the pinned UniFFI enum in full, including owned objects in stickers.
// Discarding only a RustBuffer does not release Arc pointers serialized into it.
struct ContentReader {
    std::vector<uint8_t> bytes;size_t offset=0;
    explicit ContentReader(Buffer buffer):bytes(lift(buffer)){}
    uint64_t number(size_t size=4){return read_number(bytes,offset,size);}
    std::string text(){return read_text(bytes,offset);}
    bool present(){auto value=number(1);if(value>1)throw std::runtime_error("Invalid Matrix optional value");return value==1;}
    std::string optional_string(){return present()?text():"";}
    void optional_number(){if(present())number(8);}
    void optional_byte(){if(present())number(1);}
    // UniFFI Duration is seconds(u64)+nanos(u32), not a single u64.
    void duration(){number(8);number(4);}
    void optional_duration(){if(present())duration();}
    void formatted_body(){auto format=number();if(format==2)text();else if(format!=1)throw std::runtime_error("Unknown formatted body");text();}
    void optional_formatted(){if(present())formatted_body();}
    // MessageFormat::Html=1, Unknown(name)=2; return the HTML/unknown body string when present.
    std::string optional_formatted_text(){if(!present())return "";auto format=number();if(format==2)text();else if(format!=1)throw std::runtime_error("Unknown formatted body");return text();}
    void image_dimensions(){optional_number();optional_number();optional_string();optional_number();}
    void media_source(){Object source(reinterpret_cast<void*>(number(8)),"mediasource");}
    void image_info(){image_dimensions();if(present())image_dimensions();if(present())media_source();optional_string();}
    void optional_image_info(){if(present())image_info();}
    void audio_info(){optional_duration();optional_number();optional_string();}
    void optional_audio_info(){if(present())audio_info();}
    void video_info(){optional_duration();optional_number();optional_number();optional_string();optional_number();if(present())image_dimensions();if(present())media_source();optional_string();}
    void optional_video_info(){if(present())video_info();}
    void file_info(){optional_string();optional_number();if(present())image_dimensions();if(present())media_source();}
    void optional_file_info(){if(present())file_info();}
    void unstable_audio(){duration();auto count=number();if(count>(bytes.size()-offset)/2)throw std::runtime_error("Invalid audio waveform");offset+=size_t(count)*2;}
    void optional_unstable_audio(){if(present())unstable_audio();}
    void optional_voice(){if(present()){}}
    void powers(){auto count=number();if(count>(bytes.size()-offset)/12)throw std::runtime_error("Invalid power level map");for(uint64_t i=0;i<count;i++){text();number(8);}}
    void strings(){auto count=number();if(count>(bytes.size()-offset)/4)throw std::runtime_error("Invalid Matrix string sequence");for(uint64_t i=0;i<count;i++)text();}
    void finish(){if(offset!=bytes.size())throw std::runtime_error("Unexpected Matrix content fields");}
};
struct RoomReadState { bool marked_unread; bool has_unread; bool matches_unread_filter; bool has_mentions; };
static RoomReadState read_room_read_state(Buffer buffer){
    ContentReader fields(buffer);
    fields.text(); // Room ID.
#if defined(LTB_MATRIX_SDK_0246)
    fields.optional_string(); // Room creator.
#endif
    for(int i=0;i<4;i++)fields.optional_string(); // Display name, raw name, topic, avatar.
    for(int i=0;i<5;i++)fields.present(); // Direct, public, space, tombstone, favourite.
    fields.optional_string(); // Canonical alias.
    fields.strings(); // Alternative aliases.
    fields.number(); // Membership.
    if(fields.present()) { // Inviting room member.
        fields.text();fields.optional_string();fields.optional_string();fields.number();
        fields.present();fields.number(8);fields.number(8);fields.present();fields.number();
    }
    const auto heroes=fields.number();
    if(heroes>(fields.bytes.size()-fields.offset)/6)throw std::runtime_error("Invalid Matrix room heroes");
    for(uint64_t i=0;i<heroes;i++){fields.text();fields.optional_string();fields.optional_string();}
    for(int i=0;i<3;i++)fields.number(8); // Active, invited, and joined member counts.
    fields.powers();
    fields.number(8);fields.number(8); // Highlight and notification counts.
    if(fields.present())fields.number(); // User-defined notification mode.
    fields.present();fields.strings(); // Active call and participants.
    const bool marked_unread=fields.present();
    const auto messages=fields.number(8),notifications=fields.number(8),mentions=fields.number(8);
#if defined(LTB_MATRIX_SDK_0240)
    fields.strings(); // Pinned event IDs.
#endif
    fields.finish();
    return {marked_unread,marked_unread||messages!=0||notifications!=0||mentions!=0,
            marked_unread||notifications!=0,mentions!=0};
}
struct MessageMedia {std::string msgtype="text",source,mime,formatted;};
static MessageMedia message_media(Buffer buffer,TimelineState *state=nullptr,const std::string &item_id=""){
    ContentReader r(buffer);MessageMedia media;auto tag=r.number();
    auto take_common=[&](const char *kind){
        media.msgtype=kind;r.text();media.formatted=r.optional_formatted_text();r.optional_string();
        Object source(reinterpret_cast<void*>(r.number(8)),"mediasource");
        media.source=source.text("to_json");
        if(state&&!item_id.empty())state->media[item_id]=std::make_shared<Object>(source.copy(),"mediasource");
    };
    switch(tag){
    case 1:media.msgtype="emote";r.text();media.formatted=r.optional_formatted_text();break;
    case 2:take_common("image");r.optional_image_info();break;
    case 3:take_common("audio");r.optional_audio_info();r.optional_unstable_audio();r.optional_voice();break;
    case 4:take_common("video");r.optional_video_info();break;
    case 5:take_common("file");r.optional_file_info();break;
    case 6:media.msgtype="notice";r.text();media.formatted=r.optional_formatted_text();break;
    case 7:media.msgtype="text";r.text();media.formatted=r.optional_formatted_text();break;
    case 8:{
        media.msgtype="location";r.text();r.text();r.optional_string();r.optional_byte();
        if(r.present()){auto asset=r.number();if(asset<1||asset>2)throw std::runtime_error("Unknown location asset");}
        break;
    }
    case 9:media.msgtype=r.text();r.text();break;
    default:throw std::runtime_error("Unknown message type");
    }
    r.finish();return media;
}
struct ContentLabel {std::string kind,body;};
static ContentLabel content_label(Buffer buffer){
    ContentReader r(buffer);auto tag=r.number();ContentLabel label;
    switch(tag){
    case 1:label={"message",""};break;
    case 2:label={"redacted","Message removed"};break;
    case 3:label={"sticker",r.text()};r.image_info();r.media_source();break;
    case 4:{
        label={"poll",r.text()};r.number();r.number(8);auto answers=r.number();
        for(uint64_t i=0;i<answers;i++){r.text();label.body+="\n"+r.text();}
        auto voters=r.number();for(uint64_t i=0;i<voters;i++){r.text();auto choices=r.number();for(uint64_t j=0;j<choices;j++)r.text();}
        bool ended=r.present();if(ended)r.number(8);r.number(1);if(ended)label.body+="\nPoll ended";break;
    }
    case 5:label={"call","Call invitation"};break;
    case 6:label={"call","Call started"};break;
    case 7:{
        label={"unable_to_decrypt","Unable to decrypt this message"};auto encryption=r.number();
        if(encryption==1)r.text();else if(encryption==2){r.text();r.number();}else if(encryption!=3)throw std::runtime_error("Unknown encryption content");break;
    }
    case 8:{
        auto user=r.text(),name=r.optional_string();auto change=r.present()?r.number():0;
        static const char *actions[]={"membership changed","membership unchanged","membership could not be read","joined the room","left the room","was banned","was unbanned","was removed from the room","was invited","was removed and banned","accepted the invitation","declined the invitation","had their invitation withdrawn","requested to join","had their join request accepted","withdrew their join request","had their join request denied","membership changed"};
        if(change>=sizeof(actions)/sizeof(actions[0]))throw std::runtime_error("Unknown membership change");
        label={"membership",(name.empty()?user:name)+" "+actions[change]};break;
    }
    case 9:{
        auto name=r.optional_string(),previous=r.optional_string(),avatar=r.optional_string(),old_avatar=r.optional_string();
        label={"profile",name!=previous?(name.empty()?"Removed their display name":"Changed display name to "+name):"Changed their profile picture"};break;
    }
    case 10:{
        r.text();auto state=r.number();
        static const char *labels[]={"","Room moderation rule changed","Server moderation rule changed","User moderation rule changed","Room aliases changed","Room picture changed","Main room address changed","Room created","Encryption enabled","Guest access changed","History visibility changed","Join rules changed","Room name changed","Pinned messages changed","Room permissions changed","Server access rules changed","Third-party invitation","Room upgraded","Room topic changed","Space child changed","Space parent changed",""};
        if(state<1||state>21)throw std::runtime_error("Unknown room state content");label={"state",labels[state]};
        if(state==5)r.optional_string();
        else if(state==12||state==16||state==18){auto value=r.optional_string();if(!value.empty())label.body+=": "+value;}
#if defined(LTB_MATRIX_SDK_0240)
        else if(state==13){
            const auto change=r.number();
            if(change==1)label.body="A message was pinned";
            else if(change==2)label.body="A message was unpinned";
            else if(change!=3)throw std::runtime_error("Unknown pinned message change");
        }
#endif
        else if(state==14){r.powers();if(r.present())r.powers();}
        else if(state==21)label.body="Room state changed: "+r.text();break;
    }
    case 11:case 12:{auto type=r.text();if(tag==12)r.text();r.text();label={"invalid","Could not read event: "+type};break;}
    default:throw std::runtime_error("Unknown timeline content");
    }
    r.finish();return label;
}
struct SendState {
    uint32_t state=0;
    bool retryable=false;
    std::string error;
};
static SendState send_status(Buffer buffer){
    ContentReader r(buffer);SendState result;
    if(r.present()){
        auto variant=r.number();
#if defined(LTB_MATRIX_SDK_0240)
        if(variant==2||variant==3){
            auto users=r.number();
            for(uint64_t i=0;i<users;++i){
                r.text();
                if(variant==2){auto devices=r.number();for(uint64_t j=0;j<devices;++j)r.text();}
            }
            result.state=variant==2?4:5;
            result.error=variant==2?"A verified user has an unverified device":"A verified user's identity changed";
            r.finish();return result;
        }
        if(variant>=4)variant-=2;
#endif
        result.state=variant;
        switch(variant){
            case 1:break;
            case 2:result.error=r.text();result.retryable=r.present();break;
            case 3:r.text();break;
            default:throw std::runtime_error("Unknown Matrix send state");
        }
    }
    r.finish();return result;
}
static std::string reaction_summary(Buffer buffer){
    ContentReader r(buffer);auto reactions=r.number();std::string result="[";
    for(uint64_t i=0;i<reactions;++i){
        auto key=r.text();
#if defined(LTB_MATRIX_SDK_0240)
        const auto senders=r.number(),count=senders;
#else
        const auto count=r.number(8),senders=r.number();
#endif
        for(uint64_t j=0;j<senders;++j){r.text();r.number(8);}
        if(i)result+=',';
        result+="{\"key\":"+json_text(key)+",\"count\":"+std::to_string(count)+"}";
    }
    r.finish();return result+']';
}
static std::string timeline_json(TimelineState &state){
    apply_updates(state);std::string result="[";bool first=true;
    for(auto &item:state.items){
        Object event(optional_pointer(item->buffer("as_event")),"eventtimelineitem");if(!event.value)continue;
        Status status{};Object content(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_eventtimelineitem_content")(event.copy(),&status),"timelineitemcontent");check(status);
        Object message(optional_pointer(content.buffer("as_message")),"message");
        auto label=content_label(content.buffer("kind"));MessageMedia media;auto item_id=item->text("unique_id");
        if(message.value){label.body=message.text("body");media=message_media(message.buffer("msgtype"),&state,item_id);}
        auto timestamp=symbol<uint64_t(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_eventtimelineitem_timestamp")(event.copy(),&status);check(status);
        auto own=symbol<int8_t(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_eventtimelineitem_is_own")(event.copy(),&status);check(status);
        auto send=send_status(event.buffer("local_send_state"));
        bool editable=event.boolean("is_editable"),reply=event.boolean("can_be_replied_to"),edited=message.value&&message.boolean("is_edited");
        ContentReader receipt_reader(event.buffer("read_receipts"));
        auto count=receipt_reader.number();
        std::vector<std::pair<std::string,uint64_t>> readers;
        for(uint64_t i=0;i<count;++i){
            auto user=receipt_reader.text();
            auto timestamp=receipt_reader.present()?receipt_reader.number(8):0;
            readers.emplace_back(std::move(user),timestamp);
        }
        receipt_reader.finish();
        std::sort(readers.begin(),readers.end(),[](const auto &left,const auto &right){
            return left.second!=right.second?left.second>right.second:left.first<right.first;
        });
        std::string receipts="[";
        for(const auto &reader:readers){
            if(receipts.size()>1)receipts+=',';
            receipts+="{\"userId\":"+json_text(reader.first)+",\"timestamp\":"+std::to_string(reader.second)+"}";
        }
        if(!first)result+=',';first=false;result+="{\"id\":"+json_text(item_id)+",\"eventId\":"+json_text(optional_text(event.buffer("event_id")))+",\"sender\":"+json_text(event.text("sender"))+",\"timestamp\":"+std::to_string(timestamp)+",\"own\":"+(own?"true":"false")+",\"kind\":"+json_text(label.kind)+",\"message\":"+(message.value?"true":"false")+",\"msgtype\":"+json_text(media.msgtype)+",\"mediaSource\":"+json_text(media.source)+",\"body\":"+json_text(label.body)+",\"formattedBody\":"+json_text(media.formatted)+",\"editable\":"+(editable?"true":"false")+",\"canReply\":"+(reply?"true":"false")+",\"edited\":"+(edited?"true":"false")+",\"sendState\":"+std::to_string(send.state)+",\"sendError\":"+json_text(send.error)+",\"sendRetryable\":"+(send.retryable?"true":"false")+",\"reactions\":"+reaction_summary(event.buffer("reactions"))+",\"readReceipts\":"+receipts+"]}";
    }return result+"]";
}
static void *resolve_media_source(uint64_t handle,const std::string &item_or_json){
    if(item_or_json.empty())throw std::runtime_error("Missing media source");
    for(const Timelines *source:{&timelines
#if defined(LTB_MATRIX_SDK_0242)
        ,&pinned_timelines,&focused_timelines
#endif
    }){
        auto timeline=source->find(handle);
        if(timeline==source->end())continue;
        auto found=timeline->second->media.find(item_or_json);
        if(found!=timeline->second->media.end())return found->second->copy();
    }
    if(item_or_json[0]!='{')throw std::runtime_error("Encrypted media source is unavailable for this timeline item");
    Status status{};void *value=symbol<void*(*)(Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_constructor_mediasource_from_json")(lower(item_or_json),&status);check(status);
    return value;
}
struct RoomReferences{
    std::vector<void*> values;
    ~RoomReferences(){for(void *value:values){try{free_object(value,"uniffi_matrix_sdk_ffi_fn_free_room");}catch(...){}}}
};
static void load_rooms(uint64_t handle,RoomReferences &rooms){
    Status status{};Buffer value=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_rooms")(clone_client(handle),&status);check(status);
    auto bytes=lift(value);size_t offset=0;auto count=read_number(bytes,offset,4);
    if(count>(bytes.size()-offset)/8||bytes.size()-offset!=count*8)throw std::runtime_error("Invalid Matrix room sequence");
    for(uint64_t i=0;i<count;i++)rooms.values.push_back(reinterpret_cast<void*>(read_number(bytes,offset,8)));
}
static void *room_pointer(uint64_t handle,const std::string &id){
    RoomReferences rooms;load_rooms(handle,rooms);
    for(void *room:rooms.values){Status status{};Buffer value=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_id")(clone_object(room,"uniffi_matrix_sdk_ffi_fn_clone_room"),&status);check(status);auto bytes=lift(value);
        if(std::string(bytes.begin(),bytes.end())==id)return clone_object(room,"uniffi_matrix_sdk_ffi_fn_clone_room");}
    throw std::runtime_error("Room is not available in this session. Refresh chats and try again.");
}
struct RecordWriter{
    std::vector<uint8_t> bytes;
    void number(uint32_t n){for(int shift:{24,16,8,0})bytes.push_back(uint8_t(n>>shift));}
    void u64(uint64_t n){for(int shift:{56,48,40,32,24,16,8,0})bytes.push_back(uint8_t(n>>shift));}
    void u16(uint16_t n){bytes.push_back(uint8_t(n>>8));bytes.push_back(uint8_t(n));}
    void text(const std::string &value){number(value.size());bytes.insert(bytes.end(),value.begin(),value.end());}
    void optional_text(const std::string &value){bytes.push_back(value.empty()?0:1);if(!value.empty())text(value);}
    void optional_u64(uint64_t value,bool present=true){bytes.push_back(present?1:0);if(present)u64(value);}
    void optional_duration(uint64_t seconds,uint32_t nanos=0,bool present=true){bytes.push_back(present?1:0);if(present){u64(seconds);number(nanos);}}
    void waveform(const std::vector<uint16_t> &values){number(uint32_t(values.size()));for(uint16_t value:values)u16(value);}
};
#if defined(LTB_MATRIX_SDK_0240)
static Buffer password_auth_input(const std::string &user,const std::string &password){
    RecordWriter auth;
    auth.bytes.push_back(1); // Option<AuthData>::Some
    auth.number(1); // AuthData.Password
    auth.text(user);
    auth.text(password);
    try{
        auto result=lower(auth.bytes);
        std::fill(auth.bytes.begin(),auth.bytes.end(),0);
        return result;
    }catch(...){
        std::fill(auth.bytes.begin(),auth.bytes.end(),0);
        throw;
    }
}
#endif
static std::string room_read_state_json(void *owned_room){
    Future info(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_room_room_info")(owned_room),"rust_buffer");
    const auto state=read_room_read_state(info.buffer());
    return std::string("{\"markedUnread\":")+(state.marked_unread?"true":"false")+
        ",\"hasUnread\":"+(state.has_unread?"true":"false")+
        ",\"matchesUnreadFilter\":"+(state.matches_unread_filter?"true":"false")+
        ",\"hasMentions\":"+(state.has_mentions?"true":"false")+"}";
}
static std::string room_list(uint64_t handle){
    Status status{};
    RoomReferences rooms;load_rooms(handle,rooms);
    std::string result="[";
    for(void *room:rooms.values){
        auto clone=[&]{return clone_object(room,"uniffi_matrix_sdk_ffi_fn_clone_room");};
        Buffer id=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_id")(clone(),&status);check(status);auto id_bytes=lift(id);
        Buffer name=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_display_name")(clone(),&status);check(status);std::string title=optional_text(name);
        Buffer topic=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_topic")(clone(),&status);check(status);std::string description=optional_text(topic);
        int8_t encrypted=symbol<int8_t(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_is_encrypted")(clone(),&status);check(status);
        Buffer membership=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_membership")(clone(),&status);check(status);auto member_bytes=lift(membership);size_t member_offset=0;auto member=read_number(member_bytes,member_offset,4);
        if(member_bytes.size()!=4)throw std::runtime_error("Invalid Matrix membership");
        std::string reading="null";
        // RoomInfo uses local sync data. A single failed read-state fetch must not hide the other chats.
        if(member==2){try{reading=room_read_state_json(clone());}catch(const std::exception &){}}
        if(result.size()>1)result+=",";
        result+="{\"id\":"+json_text(std::string(id_bytes.begin(),id_bytes.end()))+",\"name\":"+json_text(title)+",\"topic\":"+json_text(description)+",\"encrypted\":"+(encrypted?"true":"false")+",\"membership\":"+std::to_string(member)+",\"readState\":"+reading+"}";
    }return result+"]";
}
static void listen_to_timeline(const std::shared_ptr<TimelineState> &state){
    uint64_t listener;{std::lock_guard<std::mutex> lock(listener_mutex);listener=next_listener++;listeners.emplace(listener,state);}
    try{Future task(symbol<uint64_t(*)(void*,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_timeline_add_listener")(state->timeline->copy(),listener),"pointer");state->task=std::make_shared<Object>(task.pointer(),"taskhandle");}
    catch(...){std::lock_guard<std::mutex> lock(listener_mutex);listeners.erase(listener);throw;}
}
static std::shared_ptr<TimelineState> make_live_timeline(uint64_t handle,const std::string &room){
    auto state=std::make_shared<TimelineState>();state->room=room;
    // Match Android RoomSyncSubscriber and RoomListItem.fullRoomWithTimeline:
    // a bare Client.rooms() Room does not request a cold room's timeline.
    auto service=sync_services.find(handle);if(service==sync_services.end())throw std::runtime_error("Start chat synchronization before opening a room");
    Status status{};
    Object list(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_syncservice_room_list_service")(clone_object(service->second,"uniffi_matrix_sdk_ffi_fn_clone_syncservice"),&status),"roomlistservice");check(status);
    Object item(symbol<void*(*)(void*,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_roomlistservice_room")(list.copy(),lower(room),&status),"roomlistitem");check(status);
    RecordWriter subscription;subscription.bytes.push_back(1);subscription.bytes.push_back(1);
#if defined(LTB_MATRIX_SDK_0242)
    subscription.number(7);subscription.text("m.room.pinned_events");subscription.text("");
#else
    subscription.number(6);
#endif
    for(const char *key:{"m.room.name","m.room.topic","m.room.avatar","m.room.canonical_alias","m.room.join_rules","m.room.power_levels"}){subscription.text(key);subscription.text("");}
    subscription.bytes.push_back(1);subscription.number(20);subscription.bytes.push_back(1);subscription.bytes.push_back(0);
#if defined(LTB_MATRIX_SDK_0240)
    RecordWriter room_ids;room_ids.number(1);room_ids.text(room);
    symbol<void(*)(void*,Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_roomlistservice_subscribe_to_rooms")(list.copy(),lower(room_ids.bytes),lower(subscription.bytes),&status);check(status);
#else
    symbol<void(*)(void*,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_roomlistitem_subscribe")(item.copy(),lower(subscription.bytes),&status);check(status);
#endif
    int8_t initialized=symbol<int8_t(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_roomlistitem_is_timeline_initialized")(item.copy(),&status);check(status);
    if(!initialized){RecordWriter prefix;prefix.optional_text("live");Future init(symbol<uint64_t(*)(void*,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_roomlistitem_init_timeline")(item.copy(),lower(std::vector<uint8_t>{0}),lower(prefix.bytes)),"void");init.done();}
    Object full_room(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_roomlistitem_full_room")(item.copy(),&status),"room");check(status);
    Future timeline(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_room_timeline")(full_room.copy()),"pointer");state->timeline=std::make_shared<Object>(timeline.pointer(),"timeline");
    listen_to_timeline(state);
    state->typing_room=std::make_shared<Object>(full_room.copy(),"room");
    uint64_t typing_listener;
    {
        std::lock_guard<std::mutex> lock(listener_mutex);
        typing_listener=next_listener++;
        typing_listeners.emplace(typing_listener,state);
    }
    try{
        auto task=symbol<void*(*)(void*,uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_subscribe_to_typing_notifications")(full_room.copy(),typing_listener,&status);
        check(status);
        state->typing_task=std::make_shared<Object>(task,"taskhandle");
    }catch(...){
        typing_free(typing_listener);
        cancel_timeline_listener(*state);
        throw;
    }
    return state;
}
static void open_timeline(uint64_t handle,const std::string &room){
    remove_timeline(timelines,handle);
    timelines.emplace(handle,make_live_timeline(handle,room));
}
#if defined(LTB_MATRIX_SDK_0242)
static void wait_for_initial_timeline(Timelines &entries,uint64_t handle,const std::shared_ptr<TimelineState> &state){
    std::unique_lock<std::mutex> lock(state->mutex);
    if(state->initial_snapshot.wait_for(lock,std::chrono::seconds(12),[&]{return !state->pending.empty();}))return;
    lock.unlock();
    remove_timeline(entries,handle);
    throw std::runtime_error("The message timeline did not load. Try again.");
}
static void open_pinned_timeline(uint64_t handle){
    auto live=current_timeline(handle);
    remove_timeline(pinned_timelines,handle);
    auto pinned=std::make_shared<TimelineState>();pinned->room=live->room;
#if defined(LTB_MATRIX_SDK_0246)
    Future timeline(symbol<uint64_t(*)(void*,Buffer,uint16_t,uint16_t)>("uniffi_matrix_sdk_ffi_fn_method_room_pinned_events_timeline")(room_pointer(handle,live->room),optional("pinned_events",true),100,10),"pointer");
#else
    Future timeline(symbol<uint64_t(*)(void*,Buffer,uint16_t)>("uniffi_matrix_sdk_ffi_fn_method_room_pinned_events_timeline")(room_pointer(handle,live->room),optional("pinned_events",true),100),"pointer");
#endif
    pinned->timeline=std::make_shared<Object>(timeline.pointer(),"timeline");
    listen_to_timeline(pinned);
    pinned_timelines.emplace(handle,pinned);
    wait_for_initial_timeline(pinned_timelines,handle,pinned);
}
static bool can_pin_events(uint64_t handle,const std::string &room_id){
    Object client(clone_client(handle),"client");
    RecordWriter state_type;state_type.number(15); // StateEventType.ROOM_PINNED_EVENTS
    Future allowed(symbol<uint64_t(*)(void*,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_can_user_send_state")(room_pointer(handle,room_id),lower(client.text("user_id")),lower(state_type.bytes)),"i8");
    return allowed.boolean();
}
static bool can_redact_event(uint64_t handle,const std::string &room_id,bool own){
    Object client(clone_client(handle),"client");
    Object room(room_pointer(handle,room_id),"room");
    const auto user=client.text("user_id");
    if(own){
        Future allowed(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_can_user_redact_own")(room.copy(),lower(user)),"i8");
        return allowed.boolean();
    }
    Future allowed(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_can_user_redact_other")(room.copy(),lower(user)),"i8");
    return allowed.boolean();
}
static std::shared_ptr<TimelineState> current_pinned_timeline(uint64_t handle){
    auto pinned=pinned_timelines.find(handle);
    if(pinned==pinned_timelines.end())throw std::runtime_error("Open pinned messages first");
    return pinned->second;
}
static Object pinned_timeline_item(const TimelineState &state,const std::string &event_id){
    Future lookup(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_get_event_timeline_item_by_event_id")(state.timeline->copy(),lower(event_id)),"pointer");
    return Object(lookup.pointer(),"eventtimelineitem");
}
static void forward_pinned_message(uint64_t handle,const std::string &event_id,const std::string &target){
    auto pinned=current_pinned_timeline(handle);
    auto item=pinned_timeline_item(*pinned,event_id);
    Status status{};
    Object content(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_eventtimelineitem_content")(item.copy(),&status),"timelineitemcontent");check(status);
    Object message(optional_pointer(content.buffer("as_message")),"message");
    if(!message.value)throw std::runtime_error("This event cannot be forwarded");
    Object payload(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_message_content")(message.copy(),&status),"roommessageeventcontentwithoutrelation");check(status);
    auto live=current_timeline(handle);
    const bool temporary=target!=live->room;
    auto destination=temporary?make_live_timeline(handle,target):live;
    try{
        Future send(symbol<uint64_t(*)(void*,void*)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send")(destination->timeline->copy(),payload.copy()),"pointer");
        Object queued(send.pointer(),"sendhandle");
    }catch(...){
        if(temporary)try{cancel_timeline_listener(*destination);}catch(...){}
        throw;
    }
    // Once the SDK accepts the send, listener cleanup cannot make that send retryable.
    if(temporary)try{cancel_timeline_listener(*destination);}catch(...){}
}
static void focus_room_event(uint64_t handle,const std::string &event_id){
    auto live=current_timeline(handle);
    auto focused=std::make_shared<TimelineState>();focused->room=live->room;
    Future timeline(symbol<uint64_t(*)(void*,Buffer,uint16_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_timeline_focused_on_event")(room_pointer(handle,live->room),lower(event_id),20,optional("focused",true)),"pointer");
    focused->timeline=std::make_shared<Object>(timeline.pointer(),"timeline");
    remove_timeline(focused_timelines,handle);
    listen_to_timeline(focused);
    focused_timelines.emplace(handle,focused);
    wait_for_initial_timeline(focused_timelines,handle,focused);
}
#endif
enum class LoginMode : uint32_t { Restore, VersionDefault, DiscoverProxy, DiscoverNative };

#if defined(LTB_MATRIX_SDK_0242)
static constexpr LoginMode default_login_mode =
#if defined(LTB_MATRIX_SDK_0246)
    LoginMode::DiscoverNative;
#else
    LoginMode::DiscoverProxy;
#endif
#endif

struct Work {
    napi_async_work work=nullptr;napi_deferred deferred=nullptr;
    std::string operation,first,second,third,fourth,error,result;uint64_t handle=0,width=0,height=0,size=0;bool flag=false;
    std::vector<uint8_t> bytes;
    LoginMode login_mode=LoginMode::VersionDefault;
    ~Work(){std::fill(second.begin(),second.end(),'\0');std::fill(third.begin(),third.end(),'\0');std::fill(fourth.begin(),fourth.end(),'\0');std::fill(bytes.begin(),bytes.end(),0);}
};
static void execute(napi_env,void *data) {
    auto &w=*static_cast<Work*>(data);
    std::unique_lock<std::mutex> lock(operation_mutex);
    try {
        if(!library){library=dlopen("libmatrix_sdk_ffi.so",RTLD_NOW|RTLD_LOCAL);if(!library)throw std::runtime_error("Matrix SDK could not be loaded");}
        if(!library_verified){
            #include "matrix_contract.inc"
            Status status{};Buffer identity=symbol<Buffer(*)(Status*)>("uniffi_matrix_sdk_ffi_fn_func_sdk_git_sha")(&status);check(status);auto bytes=lift(identity);
#if defined(LTB_MATRIX_SDK_0240)
            const char *expected_sdk_commit="c769e32b419b712cf1d42cf6a2aaea8f5ba73dd1";
#else
            const char *expected_sdk_commit="d65e33ca6af52bbdb55e77f84bf650788486eb28";
#endif
#if defined(LTB_MATRIX_SDK_0242)
            expected_sdk_commit="1dd8c908c590ac1dc78815869d18ea79c3cd14ba";
#endif
#if defined(LTB_MATRIX_SDK_0246)
            expected_sdk_commit="f576c72ef8cf4d735e3f91e9ec52aba0278c643f";
#endif
#if defined(LTB_MATRIX_SDK_0247)
            expected_sdk_commit="746d7e13abc89951a368c658b68029f5a9a0dfcd";
#endif
            if(std::string(bytes.begin(),bytes.end())!=expected_sdk_commit)throw std::runtime_error("Matrix SDK version mismatch");
            symbol<void(*)(TimelineVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_timelinelistener")(&timeline_vtable);
            symbol<void(*)(TypingVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_typingnotificationslistener")(&typing_vtable);
            symbol<void(*)(RecoveryProgressVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_enablerecoveryprogresslistener")(&recovery_progress_vtable);
            library_verified=true;
        }
        Status status{};
        if(w.operation=="create"){
            if(w.first.empty()||w.first[0]!='/'||(w.second.rfind("https://",0)!=0&&w.second.rfind("http://127.0.0.1:",0)!=0))throw std::runtime_error("A private storage path and HTTPS homeserver are required");
            const bool fresh_login = w.login_mode != LoginMode::Restore;
            void *builder=symbol<void*(*)(Status*)>("uniffi_matrix_sdk_ffi_fn_constructor_clientbuilder_new")(&status);check(status);
            builder=symbol<void*(*)(void*,Buffer,Status*)>(fresh_login?"uniffi_matrix_sdk_ffi_fn_method_clientbuilder_server_name_or_homeserver_url":"uniffi_matrix_sdk_ffi_fn_method_clientbuilder_homeserver_url")(builder,lower(w.second),&status);check(status);
#if defined(LTB_MATRIX_SDK_0240)
            builder=symbol<void*(*)(void*,Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_session_paths")(builder,lower(w.first),lower(w.first),&status);check(status);
            const char *user_agent="Element X/0.5.1 (HarmonyOS)";
#else
            builder=symbol<void*(*)(void*,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_session_path")(builder,lower(w.first),&status);check(status);
            const char *user_agent="Element X/0.5.0 (HarmonyOS)";
#endif
#if defined(LTB_MATRIX_SDK_0242)
            user_agent="Element X/0.5.3 (HarmonyOS)";
#endif
#if defined(LTB_MATRIX_SDK_0246)
            user_agent="Element X/0.6.1 (HarmonyOS)";
#endif
#if defined(LTB_MATRIX_SDK_0247)
            user_agent="Element X/0.6.3 (HarmonyOS)";
#endif
            std::string passphrase;static const char hex[]="0123456789abcdef";for(uint8_t b:w.bytes){passphrase+=hex[b>>4];passphrase+=hex[b&15];}
            Buffer secret=optional(passphrase,true);std::fill(passphrase.begin(),passphrase.end(),'\0');
            builder=symbol<void*(*)(void*,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_passphrase")(builder,secret,&status);check(status);
            builder=symbol<void*(*)(void*,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_user_agent")(builder,lower(std::string(user_agent)),&status);check(status);
            builder=symbol<void*(*)(void*,int8_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_auto_enable_backups")(builder,1,&status);check(status);
            builder=symbol<void*(*)(void*,int8_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_auto_enable_cross_signing")(builder,1,&status);check(status);
#if defined(LTB_MATRIX_SDK_0242)
            if(fresh_login){
                const auto discovery = w.login_mode == LoginMode::VersionDefault ? default_login_mode : w.login_mode;
                // UniFFI SlidingSyncVersionBuilder tags in the pinned SDKs.
                RecordWriter sliding_sync;
                sliding_sync.number(discovery == LoginMode::DiscoverNative ? 5 : 4);
                builder=symbol<void*(*)(void*,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_sliding_sync_version_builder")(builder,lower(sliding_sync.bytes),&status);check(status);
            }
#else
            if(fresh_login){builder=symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_requires_sliding_sync")(builder,&status);check(status);}
#endif
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_build")(builder),"pointer");
            void *client=future.pointer();if(!client)throw std::runtime_error("Matrix client creation failed");
            w.handle=next_handle++;clients.emplace(w.handle,client);
        }else if(w.operation=="slidingSyncPreference"){
            (void)clients.at(w.handle);
#if defined(LTB_MATRIX_SDK_0242)
            w.result = default_login_mode == LoginMode::DiscoverNative ? "native" : "proxy";
#else
            w.result = "unsupported";
#endif
        }else if(w.operation=="discovery"||w.operation=="loginMethods"){
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_client_homeserver_login_details")(clone_client(w.handle)),"pointer");
            Object details(future.pointer(),"homeserverlogindetails");
            w.flag=details.boolean("supports_password_login");
            if(w.operation=="loginMethods"){
                bool oidc=details.boolean("supports_oidc_login");
                w.result=std::string("{\"password\":")+(w.flag?"true":"false")+",\"oidc\":"+(oidc?"true":"false")+"}";
            }
        }else if(w.operation=="startOidcLogin"){
            if(w.first.empty()||w.first.front()!='/')throw std::runtime_error("OIDC requires private application storage");
            abort_oidc_login(w.handle);
            RecordWriter config;config.optional_text("Element X on HarmonyOS");config.text(oidc_callback);
            config.optional_text("https://github.com/UESuperGate/Long-Term-Benchmark");
            config.optional_text("");config.optional_text("");config.optional_text("");
            config.bytes.push_back(0);config.number(0);
            config.text(w.first+"/matrix-oidc-registrations.json");
            Future start(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_url_for_oidc_login")(clone_client(w.handle),lower(config.bytes)),"pointer");
            auto authorization=std::make_unique<OidcAuthorization>(start.pointer());
            if(!authorization->value)throw std::runtime_error("The homeserver did not start browser sign-in");
            auto address=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_fn_method_oidcauthorizationdata_login_url")(authorization->copy(),&status);check(status);
            if(address.len<=8192&&address.len)w.result.assign(reinterpret_cast<const char*>(address.data),address.len);
            symbol<void(*)(Buffer,Status*)>("ffi_matrix_sdk_rustbuffer_free")(address,&status);check(status);
            oidc_logins.emplace(w.handle,std::move(authorization));
        }else if(w.operation=="finishOidcLogin"){
            auto entry=oidc_logins.find(w.handle);
            if(entry==oidc_logins.end())throw std::runtime_error("Start browser sign-in again");
            if(w.second.size()>8192||w.second.rfind(std::string(oidc_callback)+"?",0)!=0||
               w.second.find_first_of("# \r\n\t")!=std::string::npos)throw std::runtime_error("Invalid browser sign-in callback");
            try{
                Future login(symbol<uint64_t(*)(void*,void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_login_with_oidc_callback")(clone_client(w.handle),entry->second->copy(),lower(w.second)),"void");
                login.done();
            }catch(...){
                try{abort_oidc_login(w.handle);}catch(...){}
                throw std::runtime_error("Browser sign-in could not be completed. Start sign-in again.");
            }
            oidc_logins.erase(entry);
            Object client(clone_client(w.handle),"client");w.bytes=lift(client.buffer("session"));
        }else if(w.operation=="cancelOidcLogin"){
            abort_oidc_login(w.handle);
        }else if(w.operation=="login"){
            abort_oidc_login(w.handle);
            auto call=symbol<uint64_t(*)(void*,Buffer,Buffer,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_login");
            Future future(call(clone_client(w.handle),lower(w.first),lower(w.second),optional(w.third,true),optional("",false)),"void");future.done();
            Buffer session=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_session")(clone_client(w.handle),&status);check(status);w.bytes=lift(session);
        }else if(w.operation=="restore"){
#if defined(LTB_MATRIX_SDK_0242)
            upgrade_session_sliding_sync(w.bytes);
#endif
            Future future(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_restore_session")(clone_client(w.handle),lower(w.bytes.data(),w.bytes.size())),"void");future.done();
        }else if(w.operation=="userId"){
            Buffer value=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_user_id")(clone_client(w.handle),&status);check(status);auto bytes=lift(value);w.result.assign(bytes.begin(),bytes.end());
        }else if(w.operation=="startSync"){
            if(sync_services.find(w.handle)==sync_services.end()){
                void *builder=symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_sync_service")(clone_client(w.handle),&status);check(status);
                Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_syncservicebuilder_finish")(builder),"pointer");sync_services.emplace(w.handle,future.pointer());
            }
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_syncservice_start")(clone_object(sync_services.at(w.handle),"uniffi_matrix_sdk_ffi_fn_clone_syncservice")),"void");future.done();
        }else if(w.operation=="stopSync"){
            stop_sync(w.handle);
        }else if(w.operation=="rooms"){
            w.result=room_list(w.handle);
        }else if(w.operation=="roomReadState"){
            w.result=room_read_state_json(room_pointer(w.handle,w.first));
        }else if(w.operation=="setRoomUnread"||w.operation=="markRoomRead"){
            Object room(room_pointer(w.handle,w.first),"room");
            const bool unread=w.operation=="setRoomUnread"&&w.flag;
            Future flag(symbol<uint64_t(*)(void*,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_room_set_unread_flag")(room.copy(),unread?1:0),"void");
            flag.done();
            if(w.operation=="markRoomRead"){
                RecordWriter receipt;receipt.number(w.flag?1:2); // Read or ReadPrivate.
                Future read(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_mark_as_read")(room.copy(),lower(receipt.bytes)),"void");
                read.done();
            }
        }else if(w.operation=="timelineReadReceipt"){
            const auto timeline=current_timeline(w.handle);
            if(timeline->room!=w.first)throw std::runtime_error("The room for this read receipt is no longer open");
            RecordWriter receipt;receipt.number(w.flag?1:2);
            Future read(symbol<uint64_t(*)(void*,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send_read_receipt")(timeline->timeline->copy(),lower(receipt.bytes),lower(w.second)),"void");
            read.done();
        }else if(w.operation=="typingNotice"){
            const auto timeline=current_timeline(w.handle);
            if(timeline->room==w.first)send_typing_notice(*timeline,w.flag);
        }else if(w.operation=="typingUsers"){
            const auto timeline=current_timeline(w.handle);
            std::lock_guard<std::mutex> lock(timeline->mutex);
            w.result="[";
            for(const auto &user:timeline->typing_users){if(w.result.size()>1)w.result+=',';w.result+=json_text(user);}
            w.result+=']';
        }else if(w.operation=="members"){
            Object room(room_pointer(w.handle,w.first),"room");
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_room_members")(room.copy()),"pointer");Object iterator(future.pointer(),"roommembersiterator");
            std::string members="[";bool first=true;
            for(;;){
                auto chunk=symbol<Buffer(*)(void*,uint32_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_roommembersiterator_next_chunk")(iterator.copy(),100,&status);check(status);ContentReader r(chunk);
                if(!r.present()){r.finish();break;}auto count=r.number();
                for(uint64_t i=0;i<count;i++){
                    auto user=r.text(),name=r.optional_string(),avatar=r.optional_string();auto membership=r.number();bool ambiguous=r.number(1);int64_t power=static_cast<int64_t>(r.number(8));r.number(8);bool ignored=r.number(1);auto role=r.number();
                    if(!first)members+=',';first=false;members+="{\"id\":"+json_text(user)+",\"name\":"+json_text(name)+",\"avatar\":"+json_text(avatar)+",\"membership\":"+std::to_string(membership)+",\"power\":"+std::to_string(power)+",\"role\":"+std::to_string(role)+",\"ignored\":"+(ignored?"true":"false")+",\"ambiguous\":"+(ambiguous?"true":"false")+"}";
                }r.finish();
            }
            Object client(clone_client(w.handle),"client");auto user=client.text("user_id");
            Future can_kick(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_can_user_kick")(room.copy(),lower(user)),"i8");bool kick=can_kick.boolean();
            Future can_ban(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_can_user_ban")(room.copy(),lower(user)),"i8");bool ban=can_ban.boolean();
            w.result="{\"members\":"+members+"],\"canKick\":"+(kick?"true":"false")+",\"canBan\":"+(ban?"true":"false")+"}";
        }else if(w.operation=="kickMember"||w.operation=="banMember"||w.operation=="unbanMember"){
            Object room(room_pointer(w.handle,w.first),"room");
            if(w.operation=="kickMember"){Future future(symbol<uint64_t(*)(void*,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_kick_user")(room.copy(),lower(w.second),optional(w.third,!w.third.empty())),"void");future.done();}
            else if(w.operation=="banMember"){Future future(symbol<uint64_t(*)(void*,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_ban_user")(room.copy(),lower(w.second),optional(w.third,!w.third.empty())),"void");future.done();}
            else {Future future(symbol<uint64_t(*)(void*,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_unban_user")(room.copy(),lower(w.second),optional(w.third,!w.third.empty())),"void");future.done();}
        }else if(w.operation=="userProfile"){
            Future profile(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_get_profile")(clone_client(w.handle),lower(w.first)),"rust_buffer");
            ContentReader data(profile.buffer());
            auto id=data.text();
            auto name=data.optional_string();
            auto avatar=data.optional_string();
            data.finish();
            w.result="{\"id\":"+json_text(id)+",\"name\":"+json_text(name)+",\"avatar\":"+json_text(avatar)+"}";
        }else if(w.operation=="isUserBlocked"){
            Future ignored(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_client_ignored_users")(clone_client(w.handle)),"rust_buffer");
            ContentReader data(ignored.buffer());
            auto count=data.number();
            for(uint64_t i=0;i<count;++i){if(data.text()==w.first)w.flag=true;}
            data.finish();
        }else if(w.operation=="blockUser"||w.operation=="unblockUser"){
            Object client(clone_client(w.handle),"client");
            if(client.text("user_id")==w.first)throw std::runtime_error("You cannot block your own account");
            auto change_user=w.operation=="blockUser"?
                symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_ignore_user"):
                symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_unignore_user");
            Future change(change_user(client.copy(),lower(w.first)),"void");
            change.done();
        }else if(w.operation=="startDirectRoom"){
            Object client(clone_client(w.handle),"client");
            if(client.text("user_id")==w.first)throw std::runtime_error("Select another account to start a direct room");
            auto result=symbol<Buffer(*)(void*,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_get_dm_room")(client.copy(),lower(w.first),&status);
            check(status);
            Object existing(optional_pointer(result),"room");
            if(existing.value)w.result=existing.text("id");
            else{
                RecordWriter request;
                request.optional_text("");request.optional_text("");
                request.bytes.insert(request.bytes.end(),{1,1}); // Encrypted, direct.
                request.number(2);request.number(3); // Private, trusted private chat.
                request.bytes.push_back(1);request.number(1);request.text(w.first);
                request.bytes.insert(request.bytes.end(),{0,0}); // No avatar or power-level override.
                Future created(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_create_room")(client.copy(),lower(request.bytes)),"rust_buffer");
                w.result=created.text();
            }
        }else if(w.operation=="createRoom"){
            if(w.first.empty())throw std::runtime_error("Enter a room name");
            // Exact CreateRoomParameters field order from pinned UniFFI bindings.
            // Private, encrypted room; invitations are separate explicit actions.
            RecordWriter request;request.optional_text(w.first);request.optional_text(w.second);
            request.bytes.push_back(1);request.bytes.push_back(0);request.number(2);request.number(1);
            request.bytes.insert(request.bytes.end(),{0,0,0});
            Future future(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_create_room")(clone_client(w.handle),lower(request.bytes.data(),request.bytes.size())),"rust_buffer");w.result=future.text();
        }else if(w.operation=="joinRoom"){
            RecordWriter servers;servers.number(0);
            Future future(symbol<uint64_t(*)(void*,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_join_room_by_id_or_alias")(clone_client(w.handle),lower(w.first),lower(servers.bytes.data(),servers.bytes.size())),"pointer");
            free_object(future.pointer(),"uniffi_matrix_sdk_ffi_fn_free_room");
        }else if(w.operation=="leaveRoom"||w.operation=="roomName"||w.operation=="roomTopic"||w.operation=="inviteRoom"){
            void *room=room_pointer(w.handle,w.first);uint64_t result;
            if(w.operation=="leaveRoom")result=symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_room_leave")(room);
            else {const char *method=w.operation=="roomName"?"uniffi_matrix_sdk_ffi_fn_method_room_set_name":w.operation=="roomTopic"?"uniffi_matrix_sdk_ffi_fn_method_room_set_topic":"uniffi_matrix_sdk_ffi_fn_method_room_invite_user_by_id";
                result=symbol<uint64_t(*)(void*,Buffer)>(method)(room,lower(w.second));}
            Future future(result,"void");future.done();
        }else if(w.operation=="openTimeline"){
            close_timeline(w.handle);
            open_timeline(w.handle,w.first);
        }else if(w.operation=="closeTimeline"){
            close_timeline(w.handle);
        }else if(w.operation=="timeline"){
            auto state=current_timeline(w.handle);
            try{w.result=timeline_json(*state);}catch(const std::exception &error){if(std::string(error.what())!="Timeline snapshot needs refresh")throw;open_timeline(w.handle,state->room);w.result="[]";}
        }else if(w.operation=="supportsPinnedMessages"){
            w.flag=false;
#if defined(LTB_MATRIX_SDK_0242)
            w.flag=true;
        }else if(w.operation=="openPinnedTimeline"){
            open_pinned_timeline(w.handle);
        }else if(w.operation=="closePinnedTimeline"){
            remove_timeline(pinned_timelines,w.handle);
        }else if(w.operation=="pinnedTimeline"){
            w.result=timeline_json(*current_pinned_timeline(w.handle));
        }else if(w.operation=="canPinEvents"){
            w.flag=can_pin_events(w.handle,current_timeline(w.handle)->room);
        }else if(w.operation=="pinnedRedactionPermissions"){
            const auto room=current_timeline(w.handle)->room;
            const bool own=can_redact_event(w.handle,room,true),other=can_redact_event(w.handle,room,false);
            w.result=std::string("{\"own\":")+(own?"true":"false")+",\"other\":"+(other?"true":"false")+"}";
        }else if(w.operation=="pinnedEventSource"||w.operation=="redactPinnedEvent"){
            auto pinned=current_pinned_timeline(w.handle);
            auto item=pinned_timeline_item(*pinned,w.first);
            if(w.operation=="redactPinnedEvent"){
                if(!can_redact_event(w.handle,pinned->room,item.boolean("is_own")))throw std::runtime_error("You cannot remove this message");
                Future redact(symbol<uint64_t(*)(void*,void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_redact_event")(pinned->timeline->copy(),item.copy(),optional("",false)),"i8");
                w.flag=redact.boolean();
            }else{
                Buffer info=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_eventtimelineitem_debug_info")(item.copy(),&status);check(status);
                ContentReader fields(info);
                const auto model=fields.text(),original=fields.optional_string(),latest=fields.optional_string();fields.finish();
                w.result="{\"model\":"+json_text(model)+",\"originalJson\":"+json_text(original)+",\"latestEditJson\":"+json_text(latest)+"}";
            }
        }else if(w.operation=="forwardPinnedEvent"){
            forward_pinned_message(w.handle,w.first,w.second);
        }else if(w.operation=="focusTimelineEvent"){
            focus_room_event(w.handle,w.first);
        }else if(w.operation=="closeFocusedTimeline"){
            remove_timeline(focused_timelines,w.handle);
        }else if(w.operation=="focusedTimeline"||w.operation=="paginateFocused"){
            auto focused=focused_timelines.find(w.handle);
            if(focused==focused_timelines.end())throw std::runtime_error("No message is selected");
            if(w.operation=="focusedTimeline")w.result=timeline_json(*focused->second);
            else{
                Future page(symbol<uint64_t(*)(void*,uint16_t)>("uniffi_matrix_sdk_ffi_fn_method_timeline_paginate_backwards")(focused->second->timeline->copy(),30),"i8");
                w.flag=page.boolean();
            }
        }else if(w.operation=="pinEvent"||w.operation=="unpinEvent"){
            auto state=current_timeline(w.handle);
            if(!can_pin_events(w.handle,state->room))throw std::runtime_error("You cannot change this room's pinned messages");
            if(w.operation=="pinEvent"){
                Future pin(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_pin_event")(state->timeline->copy(),lower(w.first)),"i8");
                w.flag=pin.boolean();
            }else{
                Future unpin(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_unpin_event")(state->timeline->copy(),lower(w.first)),"i8");
                w.flag=unpin.boolean();
            }
#endif
        }else if(w.operation=="paginate"){
            auto state=current_timeline(w.handle);Future future(symbol<uint64_t(*)(void*,uint16_t)>("uniffi_matrix_sdk_ffi_fn_method_timeline_paginate_backwards")(state->timeline->copy(),30),"i8");w.flag=future.boolean();
        }else if(w.operation=="sendMessage"){
            if(w.first.empty())throw std::runtime_error("Enter a message");auto state=current_timeline(w.handle);
            void *content=symbol<void*(*)(Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_func_message_event_content_from_markdown")(lower(w.first),&status);check(status);
            Future future(symbol<uint64_t(*)(void*,void*)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send")(state->timeline->copy(),content),"pointer");Object send(future.pointer(),"sendhandle");
        }else if(w.operation=="sendHtml"){
            // Exact UniFFI message_event_content_from_html(body, htmlBody) from pinned Android 0.2.34.
            if(w.first.empty()||w.second.empty())throw std::runtime_error("Enter plaintext and HTML bodies");
            auto state=current_timeline(w.handle);
            void *content=symbol<void*(*)(Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_func_message_event_content_from_html")(lower(w.first),lower(w.second),&status);check(status);
            Future future(symbol<uint64_t(*)(void*,void*)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send")(state->timeline->copy(),content),"pointer");Object send(future.pointer(),"sendhandle");
        }else if(w.operation=="replyMessage"){
            auto state=current_timeline(w.handle);void *content=symbol<void*(*)(Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_func_message_event_content_from_markdown")(lower(w.second),&status);check(status);
            Future future(symbol<uint64_t(*)(void*,void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send_reply")(state->timeline->copy(),content,lower(w.first)),"void");future.done();
        }else if(w.operation=="editMessage"||w.operation=="redactMessage"){
            auto state=current_timeline(w.handle);Future lookup(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_get_event_timeline_item_by_event_id")(state->timeline->copy(),lower(w.first)),"pointer");Object item(lookup.pointer(),"eventtimelineitem");
            if(w.operation=="editMessage"){
                void *content=symbol<void*(*)(Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_func_message_event_content_from_markdown")(lower(w.second),&status);check(status);
#if defined(LTB_MATRIX_SDK_0246)
                RecordWriter edited;edited.number(1);edited.u64(reinterpret_cast<uint64_t>(content)); // EditedContent.RoomMessage
                Future future(symbol<uint64_t(*)(void*,void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_edit")(state->timeline->copy(),item.copy(),lower(edited.bytes)),"i8");w.flag=future.boolean();
#else
                Future future(symbol<uint64_t(*)(void*,void*,void*)>("uniffi_matrix_sdk_ffi_fn_method_timeline_edit")(state->timeline->copy(),item.copy(),content),"i8");w.flag=future.boolean();
#endif
            }else{Future future(symbol<uint64_t(*)(void*,void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_redact_event")(state->timeline->copy(),item.copy(),optional("",false)),"i8");w.flag=future.boolean();}
        }else if(w.operation=="reactMessage"){
            auto state=current_timeline(w.handle);Future future(symbol<uint64_t(*)(void*,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_toggle_reaction")(state->timeline->copy(),lower(w.first),lower(w.second)),"void");future.done();
        }else if(w.operation=="retryMessages"){
            auto state=current_timeline(w.handle);symbol<void(*)(void*,int8_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_enable_send_queue")(room_pointer(w.handle,state->room),1,&status);check(status);
        }else if(w.operation=="sendImage"){
            // Exact UniFFI ImageInfo / send_image lowering from pinned Android 0.2.34 bindings.
            if(w.first.empty()||w.first[0]!='/')throw std::runtime_error("Choose an image file in app storage");
            if(w.second.empty()||w.width==0||w.height==0||w.size==0)throw std::runtime_error("Image metadata is incomplete");
            auto state=current_timeline(w.handle);
            RecordWriter info;info.optional_u64(w.height);info.optional_u64(w.width);info.optional_text(w.second);info.optional_u64(w.size);
            info.bytes.push_back(0);info.bytes.push_back(0);info.optional_text(w.fourth.empty()?"K00000fQfQfQfQfQfQfQfQ":w.fourth);
            void *attachment=symbol<void*(*)(void*,Buffer,Buffer,Buffer,Buffer,Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send_image")(
                state->timeline->copy(),lower(w.first),optional("",false),lower(info.bytes),optional(w.third,!w.third.empty()),optional("",false),optional("",false),&status);
            check(status);Object handle(attachment,"sendattachmentjoinhandle");
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_sendattachmentjoinhandle_join")(handle.copy()),"void");future.done();
        }else if(w.operation=="sendFile"){
            // Exact UniFFI FileInfo / send_file lowering from pinned Android 0.2.34 bindings.
            // FileInfo requires mimetype + size; thumbnail fields stay None.
            if(w.first.empty()||w.first[0]!='/')throw std::runtime_error("Choose a file in app storage");
            if(w.second.empty()||w.size==0)throw std::runtime_error("File metadata is incomplete");
            auto state=current_timeline(w.handle);
            RecordWriter info;info.optional_text(w.second);info.optional_u64(w.size);info.bytes.push_back(0);info.bytes.push_back(0);
            void *attachment=symbol<void*(*)(void*,Buffer,Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send_file")(
                state->timeline->copy(),lower(w.first),lower(info.bytes),optional("",false),&status);
            check(status);Object handle(attachment,"sendattachmentjoinhandle");
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_sendattachmentjoinhandle_join")(handle.copy()),"void");future.done();
        }else if(w.operation=="sendVoiceMessage"){
            // Exact UniFFI AudioInfo / send_voice_message lowering from pinned Android 0.2.34 bindings.
            // AudioInfo requires duration+size+mimetype; waveform marks MSC3245 voice.
            if(w.first.empty()||w.first[0]!='/')throw std::runtime_error("Choose a voice file in app storage");
            if(w.second.empty()||w.size==0||w.width==0)throw std::runtime_error("Voice metadata is incomplete");
            auto state=current_timeline(w.handle);
            RecordWriter info;info.optional_duration(w.width);info.optional_u64(w.size);info.optional_text(w.second);
            RecordWriter wave;wave.waveform(std::vector<uint16_t>{0,400,900,1400,900,400,0});
            void *attachment=symbol<void*(*)(void*,Buffer,Buffer,Buffer,Buffer,Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send_voice_message")(
                state->timeline->copy(),lower(w.first),lower(info.bytes),lower(wave.bytes),optional("",false),optional("",false),optional("",false),&status);
            check(status);Object handle(attachment,"sendattachmentjoinhandle");
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_sendattachmentjoinhandle_join")(handle.copy()),"void");future.done();
        }else if(w.operation=="verificationStatus"||w.operation=="requestDeviceVerification"||
                 w.operation=="acceptDeviceVerification"||w.operation=="declineIncomingVerification"||
                 w.operation=="startDeviceSas"||w.operation=="approveDeviceSas"||
                 w.operation=="declineDeviceSas"||w.operation=="cancelDeviceVerification"){
            if(!dlsym(library,"uniffi_matrix_sdk_ffi_fn_method_sessionverificationcontroller_verification_snapshot")){
                if(w.operation!="verificationStatus")throw std::runtime_error("Device verification is unavailable");
                w.result="{\"available\":false}";
                return;
            }
            Future controller_future(symbol<uint64_t(*)(void*)>(
                "uniffi_matrix_sdk_ffi_fn_method_client_get_session_verification_controller")(clone_client(w.handle)),"pointer");
            Object controller(controller_future.pointer(),"sessionverificationcontroller");
            if(!controller.value)throw std::runtime_error("Matrix verification controller unavailable");
            if(w.operation=="verificationStatus"){
                auto snapshot=controller.text("verification_snapshot");
                w.result="{\"available\":true,\"state\":"+snapshot+"}";
            }else if(w.operation=="acceptDeviceVerification"||w.operation=="declineIncomingVerification"){
                if(w.first.empty()||w.first.size()>512)throw std::runtime_error("Invalid verification transaction");
                const char *name=w.operation=="acceptDeviceVerification"?"accept_incoming_verification":"decline_incoming_verification";
                const std::string method=std::string("uniffi_matrix_sdk_ffi_fn_method_sessionverificationcontroller_")+name;
                Future future(symbol<uint64_t(*)(void*,Buffer)>(method.c_str())(controller.copy(),lower(w.first)),"void");
                future.done();
            }else{
                const char *name=w.operation=="requestDeviceVerification"?"request_verification":
                    w.operation=="startDeviceSas"?"start_sas_verification":
                    w.operation=="approveDeviceSas"?"approve_verification":
                    w.operation=="declineDeviceSas"?"decline_verification":"cancel_verification";
                const std::string method=std::string("uniffi_matrix_sdk_ffi_fn_method_sessionverificationcontroller_")+name;
                Future future(symbol<uint64_t(*)(void*)>(method.c_str())(controller.copy()),"void");
                future.done();
            }
        }else if(w.operation=="encryptionStatus"){
            Object encryption(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_encryption")(clone_client(w.handle),&status),"encryption");check(status);
            Future ready(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_encryption_wait_for_e2ee_initialization_tasks")(encryption.copy()),"void");ready.done();
            static const char *recovery_labels[]={"UNKNOWN","ENABLED","DISABLED","INCOMPLETE"};
            static const char *verification_labels[]={"UNKNOWN","VERIFIED","UNVERIFIED"};
            static const char *backup_labels[]={"UNKNOWN","CREATING","ENABLING","RESUMING","ENABLED","DOWNLOADING","DISABLING"};
            auto recovery=enum_label(encryption.buffer("recovery_state"),recovery_labels,4,"recovery");
            auto verification=enum_label(encryption.buffer("verification_state"),verification_labels,3,"verification");
            auto backup=enum_label(encryption.buffer("backup_state"),backup_labels,7,"backup");
            Future ed(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_encryption_ed25519_key")(encryption.copy()),"rust_buffer");
            Future curve(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_encryption_curve25519_key")(encryption.copy()),"rust_buffer");
            Future last(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_encryption_is_last_device")(encryption.copy()),"i8");
            auto ed25519=optional_text(ed.buffer()),curve25519=optional_text(curve.buffer());bool last_device=last.boolean();
            w.result="{\"recoveryState\":"+json_text(recovery)+",\"verificationState\":"+json_text(verification)+",\"backupState\":"+json_text(backup)+",\"ed25519Key\":"+json_text(ed25519)+",\"curve25519Key\":"+json_text(curve25519)+",\"isLastDevice\":"+(last_device?"true":"false");
#if defined(LTB_MATRIX_SDK_0240)
            w.result+=",\"identityResetAvailable\":true";
#endif
            w.result+="}";
#if defined(LTB_MATRIX_SDK_0240)
        }else if(w.operation=="startIdentityReset"){
            if(identity_resets.count(w.handle))throw std::runtime_error("An identity reset is already awaiting authentication");
            Object encryption(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_encryption")(clone_client(w.handle),&status),"encryption");check(status);
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_encryption_reset_identity")(encryption.copy()),"rust_buffer");
            auto reset=std::make_shared<IdentityReset>(optional_pointer(future.buffer()),0);
            if(!reset->handle.value){w.result="{\"mode\":\"complete\"}";}
            else{
                auto auth=lift(reset->handle.buffer("auth_type"));size_t offset=0;
                reset->authentication=read_number(auth,offset,4);
                if(reset->authentication==1){w.result="{\"mode\":\"password\"}";}
                else if(reset->authentication==2){
                    read_text(auth,offset);
                    auto url=read_text(auth,offset);
                    if(url.rfind("https://",0)!=0&&url.rfind("http://127.0.0.1:",0)!=0)throw std::runtime_error("The homeserver returned an invalid approval address");
                    w.result="{\"mode\":\"browser\",\"url\":"+json_text(url)+"}";
                }else throw std::runtime_error("Unsupported identity reset authentication");
                identity_resets.emplace(w.handle,std::move(reset));
            }
        }else if(w.operation=="finishIdentityReset"){
            auto entry=identity_resets.find(w.handle);
            if(entry==identity_resets.end())throw std::runtime_error("Start a new identity reset first");
            auto pending=entry->second;
            if(pending->in_flight)throw std::runtime_error("Identity reset authentication is already in progress");
            const bool password_required=pending->authentication==1;
            if(password_required&&w.second.empty())throw std::runtime_error("Enter your account password");
            Object client(password_required?clone_client(w.handle):nullptr,"client");
            auto input=password_required?password_auth_input(client.text("user_id"),w.second):optional("",false);
            Future reset(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_identityresethandle_reset")(pending->handle.copy(),input),"void");
            std::fill(w.second.begin(),w.second.end(),'\0');
            pending->in_flight=true;
            lock.unlock();
            try{reset.done();}
            catch(...){lock.lock();pending->in_flight=false;throw;}
            lock.lock();
            auto current=identity_resets.find(w.handle);
            if(current==identity_resets.end()||current->second!=pending)throw std::runtime_error("Identity reset cancelled");
            identity_resets.erase(current);
        }else if(w.operation=="cancelIdentityReset"){
            w.flag=cancel_identity_reset(w.handle);
#endif
        }else if(w.operation=="enableRecovery"){
            Object encryption(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_encryption")(clone_client(w.handle),&status),"encryption");check(status);
            // Prior auto_enable_backups sessions can leave a server backup without recovery.
            // disableRecovery clears that so enableRecovery can create a recoverable backup.
            try{Future disable(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_encryption_disable_recovery")(encryption.copy()),"void");disable.done();}catch(...){}
            uint64_t listener=next_recovery_listener++;
            // waitForBackupsToUpload=false keeps the device test bounded; key still returned.
            Future future(symbol<uint64_t(*)(void*,int8_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_encryption_enable_recovery")(encryption.copy(),0,listener),"rust_buffer");
            w.result=future.text();
            if(w.result.empty())throw std::runtime_error("Recovery key was empty");
        }else if(w.operation=="recover"){
            if(w.first.empty())throw std::runtime_error("Enter a recovery key");
            Object encryption(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_encryption")(clone_client(w.handle),&status),"encryption");check(status);
            Future future(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_encryption_recover")(encryption.copy(),lower(w.first)),"void");future.done();
        }else if(w.operation=="callStatus"){
            // MatrixRTC active-call probe + participant list. Not RingRTC / Element Call media.
            Object room(room_pointer(w.handle,w.first),"room");
            int8_t active=symbol<int8_t(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_has_active_room_call")(room.copy(),&status);check(status);
            Buffer people=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_active_room_call_participants")(room.copy(),&status);check(status);
            ContentReader r(people);auto count=r.number();std::string list="[";
            for(uint64_t i=0;i<count;i++){if(i)list+=',';list+=json_text(r.text());}
            r.finish();w.result=std::string("{\"active\":")+(active?"true":"false")+",\"participants\":"+list+"]}";
        }else if(w.operation=="sendCallNotify"){
            // Sends m.call.notify when no MatrixRTC call is running. No VoIP/WebView/RingRTC.
            Object room(room_pointer(w.handle,w.first),"room");
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_room_send_call_notification_if_needed")(room.copy()),"void");
            future.done();
        }else if(w.operation=="deviceId"){
            Buffer value=symbol<Buffer(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_device_id")(clone_client(w.handle),&status);check(status);auto bytes=lift(value);w.result.assign(bytes.begin(),bytes.end());
        }else if(w.operation=="notificationRules"){
            // Default encrypted-room mode + mention/invite/call toggles from NotificationSettings.
            Object settings(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_get_notification_settings")(clone_client(w.handle),&status),"notificationsettings");check(status);
            static const char *modes[]={"","ALL_MESSAGES","MENTIONS_AND_KEYWORDS_ONLY","MUTE"};
            Future def(symbol<uint64_t(*)(void*,int8_t,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_get_default_room_notification_mode")(settings.copy(),1,0),"rust_buffer");
            auto mode_bytes=lift(def.buffer());size_t mode_off=0;auto mode=read_number(mode_bytes,mode_off,4);
            if(mode_off!=mode_bytes.size()||mode<1||mode>3)throw std::runtime_error("Invalid default notification mode");
            Future mention(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_is_room_mention_enabled")(settings.copy()),"i8");
            Future invite(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_is_invite_for_me_enabled")(settings.copy()),"i8");
            Future call(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_is_call_enabled")(settings.copy()),"i8");
            bool room_mention=mention.boolean(),invite_for_me=invite.boolean(),calls=call.boolean();
            w.result=std::string("{\"defaultEncryptedMode\":")+json_text(modes[mode])+",\"roomMentionEnabled\":"+(room_mention?"true":"false")+",\"inviteForMeEnabled\":"+(invite_for_me?"true":"false")+",\"callEnabled\":"+(calls?"true":"false")+"}";
        }else if(w.operation=="setRoomMentionEnabled"){
            Object settings(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_get_notification_settings")(clone_client(w.handle),&status),"notificationsettings");check(status);
            Future future(symbol<uint64_t(*)(void*,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_set_room_mention_enabled")(settings.copy(),w.flag?1:0),"void");
            future.done();
        }else if(w.operation=="setInviteForMeEnabled"){
            // .m.rule.invite_for_me exists on Dendrite; preferred mutation for local evidence.
            Object settings(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_get_notification_settings")(clone_client(w.handle),&status),"notificationsettings");check(status);
            Future future(symbol<uint64_t(*)(void*,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_set_invite_for_me_enabled")(settings.copy(),w.flag?1:0),"void");
            future.done();
        }else if(w.operation=="setDefaultEncryptedNotificationMode"){
            // RoomNotificationMode UniFFI enum: 1 AllMessages, 2 MentionsAndKeywordsOnly, 3 Mute.
            if(w.width<1||w.width>3)throw std::runtime_error("Invalid notification mode");
            Object settings(symbol<void*(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_get_notification_settings")(clone_client(w.handle),&status),"notificationsettings");check(status);
            RecordWriter mode;mode.number(uint32_t(w.width));
            Future future(symbol<uint64_t(*)(void*,int8_t,int8_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_set_default_room_notification_mode")(settings.copy(),1,0,lower(mode.bytes)),"void");
            future.done();
        }else if(w.operation=="displayName"){
            try{
                Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_client_display_name")(clone_client(w.handle)),"rust_buffer");
                w.result=future.text();
            }catch(...){w.result="";}
        }else if(w.operation=="setDisplayName"){
            if(w.first.empty())throw std::runtime_error("Enter a display name");
            Future future(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_set_display_name")(clone_client(w.handle),lower(w.first)),"void");
            future.done();
        }else if(w.operation=="setPusher"){
            // HttpPusherData lowering matches Element DefaultPusherSubscriber / UniFFI 0.2.34.
            if(w.first.empty()||w.second.empty()||w.third.empty())throw std::runtime_error("Push key, app id and gateway URL are required");
            if(w.third.rfind("http://",0)!=0&&w.third.rfind("https://",0)!=0)throw std::runtime_error("Push gateway must be an HTTP URL");
            RecordWriter identifiers;identifiers.text(w.first);identifiers.text(w.second);
            RecordWriter kind;kind.number(1);kind.text(w.third);kind.bytes.push_back(1);kind.number(1);kind.optional_text("{\"cs\":\"harmony-native\"}");
            std::string app_name=w.fourth.empty()?"Element X Harmony":w.fourth;
            Future future(symbol<uint64_t(*)(void*,Buffer,Buffer,Buffer,Buffer,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_set_pusher")(
                clone_client(w.handle),lower(identifiers.bytes),lower(kind.bytes),lower(app_name),lower(std::string("HarmonyOS device")),optional("",false),lower(std::string("en"))),"void");
            future.done();
        }else if(w.operation=="deletePusher"){
            if(w.first.empty()||w.second.empty())throw std::runtime_error("Push key and app id are required");
            RecordWriter identifiers;identifiers.text(w.first);identifiers.text(w.second);
            Future future(symbol<uint64_t(*)(void*,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_delete_pusher")(clone_client(w.handle),lower(identifiers.bytes)),"void");
            future.done();
        }else if(w.operation=="getMediaContent"||w.operation=="getMediaFile"){
            // Prefer the cached MediaSource captured by the item's SDK timeline.
            // Fall back to MediaSource.from_json like Element Android RustMediaLoader.
            Object source(resolve_media_source(w.handle,w.first),"mediasource");
            if(w.operation=="getMediaFile"){
                // MediaFileHandle deletes its temp file on drop unless persist() moves it.
                if(w.third.empty()||w.third[0]!='/')throw std::runtime_error("Media cache directory required");
                std::string mime=w.second.empty()?"application/octet-stream":w.second;
                std::string name=w.fourth.empty()?"media.bin":w.fourth;
                for(char &c:name){if(c=='/'||c=='\\'||c==':'||c<' '||c==127)c='_';}
                if(name.empty()||name[0]=='.')name="media.bin";
                std::string dest=w.third+"/"+name;
                // useCache=false: app owns the cache directory (Element voice/notif pattern).
                Future future(symbol<uint64_t(*)(void*,void*,Buffer,Buffer,int8_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_get_media_file")(
                    clone_client(w.handle),source.copy(),optional(w.fourth,!w.fourth.empty()),lower(mime),0,optional(w.third,true)),"pointer");
                Object file(future.pointer(),"mediafilehandle");
                int8_t kept=symbol<int8_t(*)(void*,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_mediafilehandle_persist")(file.copy(),lower(dest),&status);check(status);
                if(!kept)throw std::runtime_error("Failed to persist downloaded media file");
                w.result=dest;
            }else{
                Future future(symbol<uint64_t(*)(void*,void*)>("uniffi_matrix_sdk_ffi_fn_method_client_get_media_content")(clone_client(w.handle),source.copy()),"rust_buffer");
                w.bytes=lift(future.buffer());
                if(w.bytes.empty())throw std::runtime_error("Downloaded media content is empty");
            }
        }else if(w.operation=="canDeactivateAccount"){
            w.flag=false;
#if defined(LTB_MATRIX_SDK_0247)
            w.flag=symbol<int8_t(*)(void*,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_can_deactivate_account")(clone_client(w.handle),&status);check(status);
        }else if(w.operation=="deactivateAccount"){
            if(w.second.empty())throw std::runtime_error("Enter the account password");
            Object client(clone_client(w.handle),"client");
            if(!client.boolean("can_deactivate_account"))throw std::runtime_error("Deactivation is unavailable for this sign-in provider");
            auto auth_buffer=password_auth_input(client.text("user_id"),w.second);
            std::fill(w.second.begin(),w.second.end(),'\0');
            Future deactivation(symbol<uint64_t(*)(void*,Buffer,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_client_deactivate_account")(client.copy(),auth_buffer,w.flag),"void");
            deactivation.done();
#endif
        }else if(w.operation=="logout"){
#if defined(LTB_MATRIX_SDK_0240)
            cancel_identity_reset(w.handle);
#endif
            close_timeline(w.handle);
            stop_sync(w.handle);
            Future future(symbol<uint64_t(*)(void*)>("uniffi_matrix_sdk_ffi_fn_method_client_logout")(clone_client(w.handle)),"rust_buffer");w.result=optional_text(future.buffer());
        }else if(w.operation=="close"){
            try{abort_oidc_login(w.handle);}catch(...){}
#if defined(LTB_MATRIX_SDK_0240)
            cancel_identity_reset(w.handle);
#endif
            close_timeline(w.handle);
            stop_sync(w.handle);
            auto found=clients.find(w.handle);if(found!=clients.end()){free_object(found->second,"uniffi_matrix_sdk_ffi_fn_free_client");clients.erase(found);}
        }else throw std::runtime_error("Unknown Matrix operation");
    }catch(const std::exception &error){w.error=error.what();}
    std::fill(w.second.begin(),w.second.end(),'\0');
    if(w.operation=="enableRecovery"||w.operation=="recover")std::fill(w.first.begin(),w.first.end(),'\0');
}
static void complete(napi_env env,napi_status status,void *data){
    std::unique_ptr<Work> w(static_cast<Work*>(data));napi_value value;
    if(status!=napi_ok||!w->error.empty()){
        napi_value message;napi_create_string_utf8(env,w->error.empty()?"Matrix operation cancelled":w->error.c_str(),NAPI_AUTO_LENGTH,&message);napi_create_error(env,nullptr,message,&value);napi_reject_deferred(env,w->deferred,value);
    }else{
        if(w->operation=="create")napi_create_double(env,double(w->handle),&value);
        else if(w->operation=="discovery"||w->operation=="cancelIdentityReset"||w->operation=="canDeactivateAccount"||w->operation=="isUserBlocked")napi_get_boolean(env,w->flag,&value);
        else if(w->operation=="userId"||w->operation=="rooms"||w->operation=="members"||w->operation=="createRoom"||w->operation=="logout"||w->operation=="timeline"||w->operation=="getMediaFile"||w->operation=="encryptionStatus"||w->operation=="enableRecovery"||w->operation=="callStatus"||w->operation=="deviceId"||w->operation=="displayName"||w->operation=="notificationRules"||w->operation=="verificationStatus"||w->operation=="startIdentityReset"||w->operation=="loginMethods"||w->operation=="startOidcLogin")napi_create_string_utf8(env,w->result.data(),w->result.size(),&value);
        else if(w->operation=="pinnedTimeline"||w->operation=="focusedTimeline"||w->operation=="pinnedRedactionPermissions"||w->operation=="pinnedEventSource"||w->operation=="slidingSyncPreference"||w->operation=="roomReadState"||w->operation=="typingUsers")napi_create_string_utf8(env,w->result.data(),w->result.size(),&value);
        else if(w->operation=="userProfile"||w->operation=="startDirectRoom")napi_create_string_utf8(env,w->result.data(),w->result.size(),&value);
        else if(w->operation=="paginate"||w->operation=="editMessage"||w->operation=="redactMessage"||w->operation=="supportsPinnedMessages"||w->operation=="canPinEvents"||w->operation=="pinEvent"||w->operation=="unpinEvent"||w->operation=="redactPinnedEvent"||w->operation=="paginateFocused")napi_get_boolean(env,w->flag,&value);
        else if(w->operation=="login"||w->operation=="finishOidcLogin"||w->operation=="getMediaContent"){
            napi_value buffer;void *memory;napi_create_arraybuffer(env,w->bytes.size(),&memory,&buffer);memcpy(memory,w->bytes.data(),w->bytes.size());napi_create_typedarray(env,napi_uint8_array,w->bytes.size(),buffer,0,&value);
        }else napi_get_undefined(env,&value);
        napi_resolve_deferred(env,w->deferred,value);
    }
    if(w->operation=="enableRecovery")std::fill(w->result.begin(),w->result.end(),'\0');
    napi_delete_async_work(env,w->work);
}
static std::string string_arg(napi_env env,napi_value value){
    size_t size=0;if(napi_get_value_string_utf8(env,value,nullptr,0,&size)!=napi_ok||size>262144)throw std::runtime_error("Invalid text argument");
    std::vector<char> text(size+1);napi_get_value_string_utf8(env,value,text.data(),text.size(),&size);return std::string(text.data(),size);
}
static std::vector<uint8_t> byte_arg(napi_env env,napi_value value){
    napi_typedarray_type type;size_t size,offset;void *memory;napi_value buffer;
    if(napi_get_typedarray_info(env,value,&type,&size,&memory,&buffer,&offset)!=napi_ok||type!=napi_uint8_array||!size||size>1024*1024)throw std::runtime_error("Invalid Matrix binary argument");
    return std::vector<uint8_t>(static_cast<uint8_t*>(memory),static_cast<uint8_t*>(memory)+size);
}
static napi_value invoke(napi_env env,napi_callback_info info){
    size_t count=8;napi_value args[8];napi_get_cb_info(env,info,&count,args,nullptr,nullptr);
    std::unique_ptr<Work> w(new Work());
    try{
        if(count<2)throw std::runtime_error("Missing Matrix operation arguments");w->operation=string_arg(env,args[0]);
        if(w->operation=="create"){
            if(count!=5)throw std::runtime_error("Expected storage path, homeserver, database key and login mode");
            w->first=string_arg(env,args[1]);w->second=string_arg(env,args[2]);w->bytes=byte_arg(env,args[3]);
            if(w->bytes.size()!=32)throw std::runtime_error("Invalid database key length");
            double mode = 0;
            if(napi_get_value_double(env,args[4],&mode)!=napi_ok || !(mode>=0 && mode<=3) || mode!=uint32_t(mode))
                throw std::runtime_error("Invalid Matrix login mode");
            w->login_mode=static_cast<LoginMode>(uint32_t(mode));
        }
        else{
            double handle=0;if(napi_get_value_double(env,args[1],&handle)!=napi_ok||handle<1||handle>9007199254740991.0||handle!=uint64_t(handle))throw std::runtime_error("Invalid Matrix handle");w->handle=uint64_t(handle);
            if(w->operation=="login"||w->operation=="kickMember"||w->operation=="banMember"||w->operation=="unbanMember"){if(count!=5)throw std::runtime_error("Expected account or member arguments");w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);w->third=string_arg(env,args[4]);}
            else if(w->operation=="roomReadState"||w->operation=="setRoomUnread"||w->operation=="markRoomRead"||w->operation=="timelineReadReceipt"||w->operation=="typingNotice"){
                const bool status=w->operation=="roomReadState";
                const bool event=w->operation=="timelineReadReceipt";
                if(count!=(status?3:event?5:4))throw std::runtime_error("Expected room read status arguments");
                w->first=string_arg(env,args[2]);
                if(event)w->second=string_arg(env,args[3]);
                if(!status){
                    double flag=0;
                    if(napi_get_value_double(env,args[event?4:3],&flag)!=napi_ok||(flag!=0&&flag!=1))throw std::runtime_error("Invalid read receipt setting");
                    w->flag=flag==1;
                }
            }else if(w->operation=="restore"){
                if(count!=3)throw std::runtime_error("Expected serialized Matrix session");w->bytes=byte_arg(env,args[2]);
            }else if(w->operation=="sendImage"){
                if(count!=8)throw std::runtime_error("Expected image path, type, size and caption");w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);
                double width=0,height=0,size=0;
                if(napi_get_value_double(env,args[4],&width)!=napi_ok||napi_get_value_double(env,args[5],&height)!=napi_ok||napi_get_value_double(env,args[6],&size)!=napi_ok)throw std::runtime_error("Invalid image dimensions");
                if(width<1||height<1||size<1||width>65535||height>65535||size>16*1024*1024||width!=uint64_t(width)||height!=uint64_t(height)||size!=uint64_t(size))throw std::runtime_error("Invalid image dimensions");
                w->width=uint64_t(width);w->height=uint64_t(height);w->size=uint64_t(size);w->third=string_arg(env,args[7]);
            }else if(w->operation=="sendFile"){
                if(count!=5)throw std::runtime_error("Expected file path, mime type and size");
                w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);
                double size=0;
                if(napi_get_value_double(env,args[4],&size)!=napi_ok)throw std::runtime_error("Invalid file size");
                if(size<1||size>16*1024*1024||size!=uint64_t(size))throw std::runtime_error("Invalid file size");
                w->size=uint64_t(size);
            }else if(w->operation=="sendVoiceMessage"){
                if(count!=6)throw std::runtime_error("Expected voice path, mime type, duration seconds and size");
                w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);
                double duration=0,size=0;
                if(napi_get_value_double(env,args[4],&duration)!=napi_ok||napi_get_value_double(env,args[5],&size)!=napi_ok)throw std::runtime_error("Invalid voice metadata");
                if(duration<1||duration>3600||size<1||size>16*1024*1024||duration!=uint64_t(duration)||size!=uint64_t(size))throw std::runtime_error("Invalid voice metadata");
                w->width=uint64_t(duration);w->size=uint64_t(size);w->height=1;
            }else if(w->operation=="getMediaFile"){
                if(count!=6)throw std::runtime_error("Expected media item, mime type, cache directory and body");
                w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);w->third=string_arg(env,args[4]);w->fourth=string_arg(env,args[5]);
            }else if(w->operation=="setPusher"){
                if(count!=6)throw std::runtime_error("Expected push key, app id, gateway URL and app name");
                w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);w->third=string_arg(env,args[4]);w->fourth=string_arg(env,args[5]);
            }else if(w->operation=="createRoom"||w->operation=="roomName"||w->operation=="roomTopic"||w->operation=="inviteRoom"||w->operation=="editMessage"||w->operation=="replyMessage"||w->operation=="reactMessage"||w->operation=="deletePusher"||w->operation=="sendHtml"||w->operation=="forwardPinnedEvent"){
                if(count!=4)throw std::runtime_error("Expected room operation arguments");w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);
            }else if(w->operation=="setRoomMentionEnabled"||w->operation=="setInviteForMeEnabled"){
                if(count!=3)throw std::runtime_error("Expected notification rule enabled flag");
                // ArkTS/NAPI boolean lowering is unreliable here; accept 0/1 numbers.
                double enabled=0;if(napi_get_value_double(env,args[2],&enabled)!=napi_ok||(enabled!=0&&enabled!=1))throw std::runtime_error("Invalid notification rule flag");
                w->flag=enabled==1;
            }else if(w->operation=="setDefaultEncryptedNotificationMode"){
                if(count!=3)throw std::runtime_error("Expected notification mode");
                double mode=0;if(napi_get_value_double(env,args[2],&mode)!=napi_ok||mode<1||mode>3||mode!=uint64_t(mode))throw std::runtime_error("Invalid notification mode");
                w->width=uint64_t(mode);
            }else if(w->operation=="acceptDeviceVerification"||w->operation=="declineIncomingVerification"){
                if(count!=3)throw std::runtime_error("Expected verification transaction identifier");
                w->first=string_arg(env,args[2]);
            }else if(w->operation=="deactivateAccount"){
                double erase_data=0;
                if(count!=4||napi_get_value_double(env,args[3],&erase_data)!=napi_ok||(erase_data!=0&&erase_data!=1))throw std::runtime_error("Expected the password and erase choice");
                w->second=string_arg(env,args[2]);w->flag=erase_data==1;
            }else if(w->operation=="finishIdentityReset"){
                if(count!=3)throw std::runtime_error("Expected identity reset authentication");
                w->second=string_arg(env,args[2]);
            }else if(w->operation=="startOidcLogin"){
                if(count!=3)throw std::runtime_error("Expected OIDC registration directory");
                w->first=string_arg(env,args[2]);
            }else if(w->operation=="finishOidcLogin"){
                if(count!=3)throw std::runtime_error("Expected browser sign-in callback");
                w->second=string_arg(env,args[2]);
            }else if(w->operation=="pinEvent"||w->operation=="unpinEvent"||w->operation=="focusTimelineEvent"||w->operation=="pinnedEventSource"||w->operation=="redactPinnedEvent"){
                if(count!=3)throw std::runtime_error("Expected event identifier");w->first=string_arg(env,args[2]);
            }else if(w->operation=="userProfile"||w->operation=="isUserBlocked"||w->operation=="blockUser"||w->operation=="unblockUser"||w->operation=="startDirectRoom"){
                if(count!=3)throw std::runtime_error("Expected user identifier");w->first=string_arg(env,args[2]);
            }else if(w->operation=="members"||w->operation=="joinRoom"||w->operation=="leaveRoom"||w->operation=="openTimeline"||w->operation=="sendMessage"||w->operation=="redactMessage"||w->operation=="getMediaContent"||w->operation=="recover"||w->operation=="callStatus"||w->operation=="sendCallNotify"||w->operation=="setDisplayName"){
                if(count!=3)throw std::runtime_error("Expected room identifier");w->first=string_arg(env,args[2]);
            }else if(count!=2)throw std::runtime_error("Unexpected Matrix arguments");
        }
        napi_value promise,name;napi_create_promise(env,&w->deferred,&promise);napi_create_string_utf8(env,"Matrix SDK operation",NAPI_AUTO_LENGTH,&name);
        napi_create_async_work(env,nullptr,name,execute,complete,w.get(),&w->work);napi_queue_async_work(env,w->work);w.release();return promise;
    }catch(const std::exception &error){napi_throw_type_error(env,nullptr,error.what());return nullptr;}
}
static napi_value init(napi_env env,napi_value exports){napi_property_descriptor methods[]={{"invoke",nullptr,invoke,nullptr,nullptr,nullptr,napi_default,nullptr}};napi_define_properties(env,exports,1,methods);return exports;}
static napi_module module={1,0,nullptr,init,"matrixclient",nullptr,{0}};
__attribute__((constructor)) static void register_module(){napi_module_register(&module);}
