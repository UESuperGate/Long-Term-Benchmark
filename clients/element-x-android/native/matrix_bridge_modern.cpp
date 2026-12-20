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
#include <exception>
#include <map>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <string>
#include <vector>
#include <thread>

struct Buffer { uint64_t capacity, len; uint8_t *data; };
struct Bytes { int32_t len; const uint8_t *data; };
struct Status { int8_t code; Buffer error; };
static void *library;
static bool library_verified=false;
static std::mutex operation_mutex;
static std::map<uint64_t, uint64_t> clients;
static std::map<uint64_t, uint64_t> sync_services;
static std::map<uint64_t, uint64_t> notification_settings;
static std::map<uint64_t, std::vector<std::string>> member_subscriptions;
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
struct SdkFailure : std::runtime_error {
    int8_t status_code;uint32_t variant;
    SdkFailure(int8_t code,uint32_t tag,const std::string &message):std::runtime_error(message),status_code(code),variant(tag){}
};
static void check(Status status) {
    if (!status.code) return;
    std::string message = "Matrix SDK operation failed";uint32_t error_variant=0;
    // Prefer readable UniFFI error payloads. RecoveryError variants:
    // 1 BackupExistsOnServer, 2 Client(ClientError), 3 SecretStorage(string).
    // ClientError's common first variant is also a big-endian string.
    if (status.error.len >= 4) {
        const uint8_t *p=status.error.data;
        uint32_t variant=(uint32_t(p[0])<<24)|(uint32_t(p[1])<<16)|(uint32_t(p[2])<<8)|p[3];
        if(status.code==1)error_variant=variant;
        if(status.error.len==4)message+=" (SDK variant "+std::to_string(variant)+")";
        else if(status.error.len>=8){
            const uint8_t *s=status.error.data+4;
            uint32_t size=(uint32_t(s[0])<<24)|(uint32_t(s[1])<<16)|(uint32_t(s[2])<<8)|s[3];
            if(size<=status.error.len-8&&size<=16384)message.assign(reinterpret_cast<char*>(status.error.data+8),size);
        }
    }
    release_buffer(status.error);
    throw SdkFailure(status.code,error_variant,message);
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
    uint64_t value;std::string type;int timeout_seconds;
    Future(uint64_t v,const char *t,int timeout=120):value(v),type(t),timeout_seconds(timeout){}
    ~Future(){symbol<void(*)(uint64_t)>(("ffi_matrix_sdk_ffi_rust_future_free_"+type).c_str())(value);}
    void wait(){
        auto deadline=std::chrono::steady_clock::now()+std::chrono::seconds(timeout_seconds);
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
    uint64_t handle(){wait();Status status{};uint64_t result=symbol<uint64_t(*)(uint64_t,Status*)>("ffi_matrix_sdk_ffi_rust_future_complete_u64")(value,&status);check(status);return result;}
    void done(){wait();Status status{};symbol<void(*)(uint64_t,Status*)>("ffi_matrix_sdk_ffi_rust_future_complete_void")(value,&status);check(status);}
    bool boolean(){wait();Status status{};int8_t result=symbol<int8_t(*)(uint64_t,Status*)>("ffi_matrix_sdk_ffi_rust_future_complete_i8")(value,&status);check(status);return result!=0;}
    Buffer buffer(){wait();Status status{};Buffer result=symbol<Buffer(*)(uint64_t,Status*)>("ffi_matrix_sdk_ffi_rust_future_complete_rust_buffer")(value,&status);check(status);return result;}
    std::string text(){auto bytes=lift(buffer());return std::string(bytes.begin(),bytes.end());}
};

// Modern UniFFI objects are opaque u64 handles, never C pointers.
struct Object {
    uint64_t value; std::string type;
    Object(uint64_t v,const char *t):value(v),type(t){}
    Object(const Object&)=delete;
    ~Object(){if(value){Status s{};try{symbol<void(*)(uint64_t,Status*)>(("uniffi_matrix_sdk_ffi_fn_free_"+type).c_str())(value,&s);if(s.code)release_buffer(s.error);}catch(...){}}}
    uint64_t take(){auto v=value;value=0;return v;}
    uint64_t copy()const{Status s{};auto v=symbol<uint64_t(*)(uint64_t,Status*)>(("uniffi_matrix_sdk_ffi_fn_clone_"+type).c_str())(value,&s);check(s);return v;}
};
static uint64_t clone_client(uint64_t h){auto it=clients.find(h);if(it==clients.end())throw std::runtime_error("Matrix session is closed");Status s{};auto v=symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_clone_client")(it->second,&s);check(s);return v;}
#include "matrix_extra_roots.inc"
static std::vector<uint8_t> oauth_configuration();
static bool permitted_homeserver(const std::string&url);
#include "matrix_link_modern.inc"
#include "matrix_oauth_modern.inc"
#include "matrix_recovery_modern.inc"
static std::string modern_room_read_state_from_room(const Object&,const std::string&);
#include "matrix_rooms_modern.inc"
#include "matrix_timeline_modern.inc"
#include "matrix_event_actions_modern.inc"
#include "matrix_media_modern.inc"
#include "matrix_upload_modern.inc"
#include "matrix_members_modern.inc"
// Match the original SDK/app's explicit loopback HTTP development path.
// HTTPS still uses the genuine SDK certificate and hostname verification.
static bool permitted_homeserver(const std::string&url){
    if(url.rfind("https://",0)==0)return true;
    const std::string prefix="http://127.0.0.1:";
    if(url.rfind(prefix,0)!=0)return false;
    auto port=url.substr(prefix.size());if(!port.empty()&&port.back()=='/')port.pop_back();
    if(port.empty()||port.size()>5)return false;uint32_t value=0;
    for(char digit:port){if(digit<'0'||digit>'9')return false;value=value*10+uint32_t(digit-'0');}
    return value>0&&value<=65535;
}
struct Work {
    napi_async_work work; napi_deferred deferred;
    std::string operation,first,second,third,fourth,result,error;
    std::vector<uint8_t> bytes; uint64_t handle=0;bool flag=false;int mode=0;
    uint64_t width=0,height=0,size=0;
    ~Work(){std::fill(bytes.begin(),bytes.end(),0);std::fill(second.begin(),second.end(),'\0');std::fill(first.begin(),first.end(),'\0');std::fill(fourth.begin(),fourth.end(),'\0');std::fill(result.begin(),result.end(),'\0');}
};
static void execute(napi_env,void *data){auto &w=*static_cast<Work*>(data);try{
    std::lock_guard<std::mutex> lock(operation_mutex);
    if(!library){library=dlopen("libmatrix_sdk_ffi.so",RTLD_NOW|RTLD_LOCAL);if(!library)throw std::runtime_error("Matrix SDK load failed");}
    if(!library_verified){
#include "matrix_contract.inc"
        library_verified=true;
    }
    Status s{};
    if(w.operation=="create"){
        if(w.first.empty()||w.first[0]!='/'||!permitted_homeserver(w.second))throw std::runtime_error("A private storage path and HTTPS or explicit loopback HTTP origin are required");
        Object builder(symbol<uint64_t(*)(Status*)>("uniffi_matrix_sdk_ffi_fn_constructor_clientbuilder_new")(&s),"clientbuilder");check(s);
        builder.value=symbol<uint64_t(*)(uint64_t,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_homeserver_url")(builder.take(),lower(w.second),&s);check(s);
        if(w.second==configured_extra_roots_origin){
            auto roots=configured_extra_roots();
            if(!roots.empty()){builder.value=symbol<uint64_t(*)(uint64_t,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_add_root_certificates")(builder.take(),lower(roots),&s);check(s);}
        }
        std::string passphrase;static const char hex[]="0123456789abcdef";for(auto b:w.bytes){passphrase+=hex[b>>4];passphrase+=hex[b&15];}
        auto secret=optional(passphrase,true);std::fill(passphrase.begin(),passphrase.end(),'\0');
        Object store(symbol<uint64_t(*)(Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_constructor_sqlitestorebuilder_new")(lower(w.first),lower(w.first),&s),"sqlitestorebuilder");check(s);
        store.value=symbol<uint64_t(*)(uint64_t,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_sqlitestorebuilder_passphrase")(store.take(),secret,&s);check(s);
        builder.value=symbol<uint64_t(*)(uint64_t,uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_sqlite_store")(builder.take(),store.take(),&s);check(s);

        builder.value=symbol<uint64_t(*)(uint64_t,int8_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_auto_enable_backups")(builder.take(),1,&s);check(s);
        builder.value=symbol<uint64_t(*)(uint64_t,int8_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_auto_enable_cross_signing")(builder.take(),1,&s);check(s);
        if(w.mode==1||w.mode==3){
            // Product default/discovery modes follow the original Android factory.
            // Restore(0) retains the session version; isolated component(4)
            // deliberately has no Sliding Sync and cannot imply product parity.
            // Both pinned modern releases serialize DISCOVER_NATIVE as tag 3.
            std::vector<uint8_t> discovery{0,0,0,3};
            builder.value=symbol<uint64_t(*)(uint64_t,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_sliding_sync_version_builder")(builder.take(),lower(discovery),&s);check(s);
        }
        Future f(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_clientbuilder_build")(builder.take()),"u64");
        auto client=f.handle();if(!client)throw std::runtime_error("Matrix client creation failed");w.handle=next_handle++;clients.emplace(w.handle,client);
    }else if(w.operation=="startSync"){
        modern_start_sync(w.handle);
    }else if(w.operation=="stopSync"){
        modern_stop_sync(w.handle);
     }else if(w.operation=="displayName"){
        w.result=modern_display_name(w.handle);
    }else if(w.operation=="setDisplayName"){
        modern_set_display_name(w.handle,w.first);
    }else if(w.operation=="notificationRules"){
        w.result=modern_notification_rules(w.handle);
    }else if(w.operation=="canDeactivateAccount"){
        auto supported=symbol<int8_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_can_deactivate_account")(clone_client(w.handle),&s);check(s);
        if(supported!=0&&supported!=1)throw std::runtime_error("Invalid SDK account-deactivation capability");w.flag=supported==1;
    }else if(w.operation=="setRoomMentionEnabled"){
        modern_room_mentions(w.handle,w.flag);
    }else if(w.operation=="setInviteForMeEnabled"){
        modern_invite_notifications(w.handle,w.flag);
    }else if(w.operation=="setDefaultEncryptedNotificationMode"){
        modern_default_notifications(w.handle,uint32_t(w.mode));
    }else if(w.operation=="isUserBlocked"){
        w.flag=modern_is_user_blocked(w.handle,w.first);
    }else if(w.operation=="blockUser"||w.operation=="unblockUser"){
        modern_change_user_block(w.handle,w.first,w.operation=="blockUser");
    }else if(w.operation=="userProfile"){
        w.result=modern_profile(w.handle,w.first);
    }else if(w.operation=="startDirectRoom"){
        w.result=modern_start_direct_room(w.handle,w.first);
    }else if(w.operation=="createRoom"){
        w.result=modern_create_room(w.handle,w.first,w.second);
    }else if(w.operation=="inviteRoom"){
        modern_invite_room(w.handle,w.first,w.second);
    }else if(w.operation=="joinRoom"){
        modern_join_room(w.handle,w.first);
    }else if(w.operation=="leaveRoom"){
        modern_leave_room(w.handle,w.first);
    }else if(w.operation=="roomName"){
        modern_room_name(w.handle,w.first,w.second);
    }else if(w.operation=="roomTopic"){
        modern_room_topic(w.handle,w.first,w.second);
    }else if(w.operation=="rooms"){
        w.result=modern_room_list(w.handle);
    }else if(w.operation=="roomReadState"){
        w.result=modern_room_read_state(w.handle,w.first);
    }else if(w.operation=="callStatus"){
        w.result=modern_room_call_status(w.handle,w.first);
    }else if(w.operation=="openTimeline"){
        modern_open_timeline(w.handle,w.first);
    }else if(w.operation=="closeTimeline"){
        modern_close_timeline(w.handle);
    }else if(w.operation=="timeline"){
        w.result=modern_timeline_json(w.handle);
    }else if(w.operation=="sendMessage"){
        modern_timeline_send(w.handle,w.first);
    }else if(w.operation=="replyMessage"){
        modern_reply_message(w.handle,w.first,w.second);
    }else if(w.operation=="sendHtml"){
        modern_send_html_message(w.handle,w.first,w.second);
    }else if(w.operation=="getMediaContent"){
        w.bytes=modern_get_media_content(w.handle,w.first);
    }else if(w.operation=="getMediaFile"){
        w.result=modern_get_media_file(w.handle,w.first,w.second,w.third,w.fourth);
    }else if(w.operation=="sendFile"){
        modern_send_file(w.handle,w.first,w.second,w.size);
    }else if(w.operation=="sendImage"){
        modern_send_image(w.handle,w.first,w.second,w.width,w.height,w.size,w.third);
    }else if(w.operation=="editMessage"){
        modern_edit_message(w.handle,w.first,w.second);w.flag=true;
    }else if(w.operation=="redactMessage"){
        modern_redact_message(w.handle,w.first);w.flag=true;
    }else if(w.operation=="reactMessage"){
        w.flag=modern_react_message(w.handle,w.first,w.second);
    }else if(w.operation=="setRoomUnread"){
        modern_set_room_unread(w.handle,w.first,w.flag);
    }else if(w.operation=="markRoomRead"){
        modern_mark_room_read(w.handle,w.first,w.flag);
    }else if(w.operation=="timelineReadReceipt"){
        modern_send_timeline_receipt(w.handle,w.first,w.second,w.flag);
    }else if(w.operation=="typingNotice"){
        modern_send_typing_notice(w.handle,w.first,w.flag);
    }else if(w.operation=="typingUsers"){
        w.result=modern_typing_users(w.handle,modern_current_timeline(w.handle)->room);
    }else if(w.operation=="retryMessages"){
        modern_retry_messages(w.handle);
    }else if(w.operation=="paginate"){
        w.flag=modern_timeline_paginate(w.handle);
    }else if(w.operation=="fetchText"){
        w.result=modern_fetch_text(w.handle,w.first,w.second);
    }else if(w.operation=="members"){
        w.result=modern_members(w.handle,w.first);
    }else if(w.operation=="kickMember"||w.operation=="banMember"||w.operation=="unbanMember"){
        modern_moderate(w.handle,w.first,w.second,w.operation,w.third);
    }else if(w.operation=="sendRaw"){
        modern_send_raw(w.handle,w.first,w.second,w.third);
    }else if(w.operation=="syncOnceLegacy"){
        w.result=modern_sync_once_v2(w.handle);
    }else if(w.operation=="sessionAuthKind"){
        w.result=session_auth_kind(w.handle);
    }else if(w.operation=="enableRecovery"){
        w.result=enable_recovery(w.handle);
    }else if(w.operation=="recover"){
        recover_secrets(w.handle,w.first);
    }else if(w.operation=="encryptionStatus"){
        w.result=modern_encryption_status(w.handle);
    }else if(w.operation=="sdkRecoveryStatus"){
        w.result=recovery_status(w.handle);
    }else if(w.operation=="startOidcLogin"){
        if(w.first.empty()||w.first[0]!='/')throw std::runtime_error("OAuth requires private application storage");w.result=start_oauth(w.handle);
    }else if(w.operation=="finishOidcLogin"){
        w.bytes=finish_oauth(w.handle,w.second);
    }else if(w.operation=="cancelOidcLogin"){
        abort_oauth(w.handle);
    }else if(w.operation=="exportSession"){
        auto buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_session")(clone_client(w.handle),&s);check(s);w.bytes=lift(buffer);
    }else if(w.operation=="startLoginQr"){
        w.result=std::to_string(start_link(w.handle,nullptr,true));
    }else if(w.operation=="scanLoginQr"){
        w.result=std::to_string(start_link(w.handle,&w.bytes,true));
    }else if(w.operation=="startLinkMobile"){
        w.result=std::to_string(start_link(w.handle,nullptr));
    }else if(w.operation=="scanLinkDesktop"){
        w.result=std::to_string(start_link(w.handle,&w.bytes));
    }else if(w.operation=="linkDeviceState"){
        w.result=link_state(w.handle,w.first);
    }else if(w.operation=="cancelLinkDevice"){
        (void)require_link(w.handle,w.first);cancel_link(w.handle);
    }else if(w.operation=="sendLinkCheckCode"||w.operation=="confirmLinkAuthorization"){
        auto state=require_link(w.handle,w.first);uint64_t sender;
        {std::lock_guard<std::mutex> lock(state->mutex);if(state->cancelled)throw std::runtime_error("Linking cancelled");
            auto &object=w.operation=="sendLinkCheckCode"?state->check_sender:state->continuation;
            if(!object)throw std::runtime_error("SDK is not waiting for this confirmation");sender=object->copy();}
        if(w.operation=="sendLinkCheckCode"){
            Future f(symbol<uint64_t(*)(uint64_t,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_checkcodesender_send")(sender,int8_t(w.mode)),"void");f.done();
        }else{
#if defined(LTB_MATRIX_SDK_260819)
            Future f(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_continuationmessagesender_confirm")(sender),"void");f.done();
#else
            throw std::runtime_error("This SDK does not expose a resume confirmation sender");
#endif
        }
    }else if(w.operation=="slidingSyncPreference"){
        auto buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_sliding_sync_version")(clone_client(w.handle),&s);check(s);auto bytes=lift(buffer);size_t offset=0;auto version=record_number(bytes,offset,4);if(offset!=bytes.size()||(version!=1&&version!=2))throw std::runtime_error("Invalid SDK Sliding Sync version");w.result=version==2?"native":"unsupported";
    }else if(w.operation=="close"){
        cancel_link(w.handle);try{abort_oauth(w.handle);}catch(...){}
        modern_close_timeline(w.handle);
        modern_stop_sync(w.handle);
        modern_close_notification_settings(w.handle);
        auto it=clients.find(w.handle);if(it!=clients.end()){Object client(it->second,"client");clients.erase(it);}
    }else if(w.operation=="loginMethods"||w.operation=="discovery"){
        Future f(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_client_homeserver_login_details")(clone_client(w.handle)),"u64");Object details(f.handle(),"homeserverlogindetails");
        w.flag=symbol<int8_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_homeserverlogindetails_supports_password_login")(details.copy(),&s);check(s);
        auto oauth=symbol<int8_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_homeserverlogindetails_supports_oauth_login")(details.copy(),&s);check(s);
        w.result=std::string("{\"password\":")+(w.flag?"true":"false")+",\"oidc\":"+(oauth?"true":"false")+"}";
    }else if(w.operation=="login"){
        Future f(symbol<uint64_t(*)(uint64_t,Buffer,Buffer,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_login")(clone_client(w.handle),lower(w.first),lower(w.second),lower(w.third),optional("",false)),"void");f.done();
        auto session=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_session")(clone_client(w.handle),&s);check(s);w.bytes=lift(session);
    }else if(w.operation=="restore"){
        Future f(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_restore_session")(clone_client(w.handle),lower(w.bytes)),"void");f.done();
    }else if(w.operation=="userId"||w.operation=="deviceId"){
        auto name=w.operation=="userId"?"uniffi_matrix_sdk_ffi_fn_method_client_user_id":"uniffi_matrix_sdk_ffi_fn_method_client_device_id";
        auto b=symbol<Buffer(*)(uint64_t,Status*)>(name)(clone_client(w.handle),&s);check(s);auto bytes=lift(b);w.result.assign(bytes.begin(),bytes.end());
    }else if(w.operation=="canLinkNewDevice"){
        Future f(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_client_is_login_with_qr_code_supported")(clone_client(w.handle)),"i8");w.flag=f.boolean();
    }else if(w.operation=="logout"){
        modern_close_timeline(w.handle);
        modern_stop_sync(w.handle);
        Future f(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_client_logout")(clone_client(w.handle)),"void");f.done();
        modern_close_notification_settings(w.handle);
    }else throw std::runtime_error("Operation is not yet migrated to the modern Matrix SDK: "+w.operation);
}catch(const std::exception &e){w.error=e.what();}}
static void complete(napi_env env,napi_status status,void *data){std::unique_ptr<Work>w(static_cast<Work*>(data));napi_value value;
    if(status!=napi_ok||!w->error.empty()){napi_value msg;napi_create_string_utf8(env,w->error.empty()?"Matrix operation cancelled":w->error.c_str(),NAPI_AUTO_LENGTH,&msg);napi_create_error(env,nullptr,msg,&value);napi_reject_deferred(env,w->deferred,value);}
    else{if(w->operation=="create")napi_create_double(env,double(w->handle),&value);
        else if(w->operation=="paginate"||w->operation=="discovery"||w->operation=="isUserBlocked"||w->operation=="canLinkNewDevice"||w->operation=="canDeactivateAccount"||w->operation=="editMessage"||w->operation=="redactMessage"||w->operation=="reactMessage")napi_get_boolean(env,w->flag,&value);
        else if(w->operation=="timeline"||w->operation=="roomReadState"||w->operation=="callStatus"||w->operation=="notificationRules"||w->operation=="members"||w->operation=="typingUsers")napi_create_string_utf8(env,w->result.data(),w->result.size(),&value);
        else if(w->operation=="login"||w->operation=="finishOidcLogin"||w->operation=="exportSession"||w->operation=="getMediaContent"){napi_value b;void *memory;napi_create_arraybuffer(env,w->bytes.size(),&memory,&b);memcpy(memory,w->bytes.data(),w->bytes.size());napi_create_typedarray(env,napi_uint8_array,w->bytes.size(),b,0,&value);}
        else if(w->operation=="startDirectRoom"||w->operation=="encryptionStatus"||w->operation=="createRoom"||w->operation=="displayName"||w->operation=="userProfile"||w->operation=="fetchText"||w->operation=="rooms"||w->operation=="syncOnceLegacy"||w->operation=="sessionAuthKind"||w->operation=="enableRecovery"||w->operation=="sdkRecoveryStatus"||w->operation=="startOidcLogin"||w->operation=="startLoginQr"||w->operation=="scanLoginQr"||w->operation=="startLinkMobile"||w->operation=="scanLinkDesktop"||w->operation=="linkDeviceState"||w->operation=="slidingSyncPreference"||w->operation=="loginMethods"||w->operation=="userId"||w->operation=="deviceId"||w->operation=="logout"||w->operation=="getMediaFile")napi_create_string_utf8(env,w->result.data(),w->result.size(),&value);
        else napi_get_undefined(env,&value);napi_resolve_deferred(env,w->deferred,value);}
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

static napi_value invoke(napi_env env,napi_callback_info info){size_t count=8;napi_value args[8];napi_get_cb_info(env,info,&count,args,nullptr,nullptr);auto w=std::make_unique<Work>();try{
    if(count<2)throw std::runtime_error("Missing Matrix operation arguments");w->operation=string_arg(env,args[0]);
    if(w->operation=="create"){if(count!=5)throw std::runtime_error("Expected storage, server, key and mode");w->first=string_arg(env,args[1]);w->second=string_arg(env,args[2]);w->bytes=byte_arg(env,args[3]);if(w->bytes.size()!=32)throw std::runtime_error("Invalid database key length");double mode=0;if(napi_get_value_double(env,args[4],&mode)!=napi_ok||!(mode>=0&&mode<=4)||mode!=int(mode))throw std::runtime_error("Invalid Matrix login mode");if(mode==2)throw std::runtime_error("Proxy sliding sync is unavailable in this Matrix SDK");w->mode=int(mode);}
    else{double h=0;if(napi_get_value_double(env,args[1],&h)!=napi_ok||h<1||h>9007199254740991.0||h!=uint64_t(h))throw std::runtime_error("Invalid Matrix handle");w->handle=uint64_t(h);
        if(w->operation=="login"||w->operation=="sendRaw"){if(count!=5)throw std::runtime_error("Expected login arguments");w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);w->third=string_arg(env,args[4]);}
        else if(w->operation=="sendFile"||w->operation=="sendImage"){
            const bool image=w->operation=="sendImage";if(count!=(image?8:5))throw std::runtime_error("Expected attachment path, MIME type and exact metadata");w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);
            double size=0,width=0,height=0;if(napi_get_value_double(env,args[image?6:4],&size)!=napi_ok||!(size>=1&&size<=16*1024*1024)||size!=uint64_t(size))throw std::runtime_error("Invalid attachment size");w->size=uint64_t(size);
            if(image){if(napi_get_value_double(env,args[4],&width)!=napi_ok||napi_get_value_double(env,args[5],&height)!=napi_ok||!(width>=1&&width<=65535&&height>=1&&height<=65535)||width!=uint64_t(width)||height!=uint64_t(height))throw std::runtime_error("Invalid image dimensions");w->width=uint64_t(width);w->height=uint64_t(height);w->third=string_arg(env,args[7]);}
        }
        else if(w->operation=="getMediaFile"){if(count!=6)throw std::runtime_error("Expected media source, mime, cache directory and filename");w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);w->third=string_arg(env,args[4]);w->fourth=string_arg(env,args[5]);}
        else if(w->operation=="createRoom"||w->operation=="inviteRoom"||w->operation=="roomName"||w->operation=="roomTopic"||w->operation=="fetchText"||w->operation=="replyMessage"||w->operation=="editMessage"||w->operation=="reactMessage"||w->operation=="sendHtml"){if(count!=4)throw std::runtime_error("Expected room and event ID");w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);}
        else if(w->operation=="kickMember"||w->operation=="banMember"||w->operation=="unbanMember"){if(count!=5)throw std::runtime_error("Expected room, member and optional reason");w->first=string_arg(env,args[2]);w->second=string_arg(env,args[3]);w->third=string_arg(env,args[4]);}
        else if(w->operation=="setRoomUnread"||w->operation=="markRoomRead"||w->operation=="typingNotice"||w->operation=="timelineReadReceipt"){const bool receipt=w->operation=="timelineReadReceipt";if(count!=(receipt?5:4))throw std::runtime_error("Expected room and strict 0 or 1 setting");w->first=string_arg(env,args[2]);if(receipt)w->second=string_arg(env,args[3]);double enabled=0;if(napi_get_value_double(env,args[receipt?4:3],&enabled)!=napi_ok||(enabled!=0&&enabled!=1))throw std::runtime_error("Expected room setting 0 or 1");w->flag=enabled==1;}
        else if(w->operation=="roomReadState"||w->operation=="callStatus"||w->operation=="openTimeline"||w->operation=="sendMessage"||w->operation=="members"||w->operation=="redactMessage"||w->operation=="getMediaContent"){if(count!=3)throw std::runtime_error("Expected conversation argument");w->first=string_arg(env,args[2]);}
        else if(w->operation=="startDirectRoom"||w->operation=="isUserBlocked"||w->operation=="blockUser"||w->operation=="unblockUser"||w->operation=="userProfile"||w->operation=="setDisplayName"||w->operation=="joinRoom"||w->operation=="leaveRoom"||w->operation=="recover"){if(count!=3)throw std::runtime_error("Expected SDK recovery key");w->first=string_arg(env,args[2]);}
        else if(w->operation=="startOidcLogin"){if(count!=3)throw std::runtime_error("Expected private OAuth storage directory");w->first=string_arg(env,args[2]);}
        else if(w->operation=="finishOidcLogin"){if(count!=3)throw std::runtime_error("Expected OAuth callback");w->second=string_arg(env,args[2]);}
        else if(w->operation=="scanLinkDesktop"||w->operation=="scanLoginQr"){if(count!=3)throw std::runtime_error("Expected scanned QR bytes");w->bytes=byte_arg(env,args[2]);}
        else if(w->operation=="linkDeviceState"||w->operation=="cancelLinkDevice"||w->operation=="confirmLinkAuthorization"){if(count!=3)throw std::runtime_error("Expected linking attempt");w->first=string_arg(env,args[2]);}
        else if(w->operation=="sendLinkCheckCode"){if(count!=4)throw std::runtime_error("Expected two digit code");w->first=string_arg(env,args[2]);auto code=string_arg(env,args[3]);if(code.size()!=2||code[0]<'0'||code[0]>'9'||code[1]<'0'||code[1]>'9')throw std::runtime_error("Expected two digit code");w->mode=(code[0]-'0')*10+code[1]-'0';}
        else if(w->operation=="setRoomMentionEnabled"||w->operation=="setInviteForMeEnabled"){double enabled=0;if(count!=3||napi_get_value_double(env,args[2],&enabled)!=napi_ok||(enabled!=0&&enabled!=1))throw std::runtime_error("Expected notification setting 0 or 1");w->flag=enabled==1;}
        else if(w->operation=="setDefaultEncryptedNotificationMode"){double mode=0;if(count!=3||napi_get_value_double(env,args[2],&mode)!=napi_ok||mode<1||mode>3||mode!=int(mode))throw std::runtime_error("Expected notification mode");w->mode=int(mode);}
        else if(w->operation=="restore"){if(count!=3)throw std::runtime_error("Expected session");w->bytes=byte_arg(env,args[2]);}}
    napi_value promise,name;napi_create_promise(env,&w->deferred,&promise);napi_create_string_utf8(env,"MatrixSdkModern",NAPI_AUTO_LENGTH,&name);napi_create_async_work(env,nullptr,name,execute,complete,w.get(),&w->work);napi_queue_async_work(env,w->work);w.release();return promise;
}catch(const std::exception &e){napi_throw_error(env,nullptr,e.what());return nullptr;}}
static napi_value init(napi_env env,napi_value exports){napi_property_descriptor descriptor={"invoke",nullptr,invoke,nullptr,nullptr,nullptr,napi_default,nullptr};napi_define_properties(env,exports,1,&descriptor);return exports;}
static napi_module module={1,0,nullptr,init,"matrixclient",nullptr,{0}};
extern "C" __attribute__((constructor)) void register_module(){napi_module_register(&module);}
