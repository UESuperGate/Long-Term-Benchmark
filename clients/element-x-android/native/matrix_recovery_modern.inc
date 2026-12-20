// Recovery initialization and import execute entirely inside the pinned SDK.
struct RecoveryProgress {std::mutex mutex;uint32_t stage=0,backed_up=0,total=0;};
static std::mutex recovery_callback_mutex;
static std::map<uint64_t,std::shared_ptr<RecoveryProgress>> recovery_callbacks;
static std::map<uint64_t,std::shared_ptr<RecoveryProgress>> recovery_progress;
static uint64_t next_recovery_callback=1;
static void recovery_free(uint64_t id){std::lock_guard<std::mutex> lock(recovery_callback_mutex);recovery_callbacks.erase(id);}
static uint64_t recovery_clone(uint64_t id){std::lock_guard<std::mutex> lock(recovery_callback_mutex);auto it=recovery_callbacks.find(id);if(it==recovery_callbacks.end())return 0;auto next=next_recovery_callback++;recovery_callbacks.emplace(next,it->second);return next;}
static void recovery_update(uint64_t id,Buffer buffer,void*,Status *status){
    *status=Status{};std::vector<uint8_t> bytes;size_t offset=0;
    try{
        bytes=lift(buffer);
        auto stage=record_number(bytes,offset,4);uint32_t backed=0,total=0;
        if(stage==4){backed=record_number(bytes,offset,4);total=record_number(bytes,offset,4);}
        else if(stage==6){auto key=record_text(bytes,offset);std::fill(key.begin(),key.end(),'\0');}
        if(stage<1||stage>6||offset!=bytes.size())throw std::runtime_error("Invalid SDK recovery progress");
        std::shared_ptr<RecoveryProgress> state;{std::lock_guard<std::mutex> lock(recovery_callback_mutex);auto it=recovery_callbacks.find(id);if(it!=recovery_callbacks.end())state=it->second;}
        if(state){std::lock_guard<std::mutex> lock(state->mutex);state->stage=stage;state->backed_up=backed;state->total=total;}
    }catch(...){/* No foreign exception may cross the callback boundary. */}
    std::fill(bytes.begin(),bytes.end(),0);
}
static std::string enable_recovery(uint64_t client){
    static LinkVTable vtable{recovery_free,recovery_clone,recovery_update};static bool initialized=false;
    if(!initialized){symbol<void(*)(LinkVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_enablerecoveryprogresslistener")(&vtable);initialized=true;}
    Status s{};Object encryption(symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_encryption")(clone_client(client),&s),"encryption");check(s);
    auto state=std::make_shared<RecoveryProgress>();uint64_t callback;
    {std::lock_guard<std::mutex> lock(recovery_callback_mutex);callback=next_recovery_callback++;recovery_callbacks.emplace(callback,state);}
    recovery_progress[client]=state;
    Future f(symbol<uint64_t(*)(uint64_t,int8_t,Buffer,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_encryption_enable_recovery")(encryption.copy(),0,optional("",false),callback),"rust_buffer");
    auto key=f.text();if(key.empty())throw std::runtime_error("SDK returned an empty recovery key");return key;
}
static void recover_secrets(uint64_t client,const std::string &key){
    Status s{};Object encryption(symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_encryption")(clone_client(client),&s),"encryption");check(s);
    Future f(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_encryption_recover")(encryption.copy(),lower(key)),"void");f.done();
}
static std::string recovery_status(uint64_t client){
    Status s{};Object encryption(symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_encryption")(clone_client(client),&s),"encryption");check(s);
    auto read=[&](const char *name,const std::vector<std::string>&names){auto buffer=symbol<Buffer(*)(uint64_t,Status*)>(name)(encryption.copy(),&s);check(s);auto bytes=lift(buffer);size_t offset=0;auto tag=record_number(bytes,offset,4);if(offset!=bytes.size()||!tag||tag>names.size())throw std::runtime_error("Invalid SDK recovery status");return names[tag-1];};
    auto recovery=read("uniffi_matrix_sdk_ffi_fn_method_encryption_recovery_state",{"UNKNOWN","ENABLED","DISABLED","INCOMPLETE"});
    auto backup=read("uniffi_matrix_sdk_ffi_fn_method_encryption_backup_state",{"UNKNOWN","CREATING","ENABLING","RESUMING","ENABLED","DOWNLOADING","DISABLING"});
    auto verification=read("uniffi_matrix_sdk_ffi_fn_method_encryption_verification_state",{"UNKNOWN","VERIFIED","UNVERIFIED"});
    return "{\"recoveryState\":"+json_escape(recovery)+",\"backupState\":"+json_escape(backup)+",\"verificationState\":"+json_escape(verification)+"}";
}

static std::string modern_encryption_status(uint64_t client){
    auto result=recovery_status(client);if(result.empty()||result.back()!='}')throw std::runtime_error("Invalid SDK recovery status");result.pop_back();
    Status status{};Object encryption(symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_encryption")(clone_client(client),&status),"encryption");check(status);
    auto optional_key=[](Buffer buffer){auto bytes=lift(buffer);size_t offset=0;auto present=record_number(bytes,offset,1);if(present>1)throw std::runtime_error("Invalid SDK optional identity key");auto value=present?record_text(bytes,offset):std::string{};if(offset!=bytes.size())throw std::runtime_error("Unexpected SDK identity key fields");return value;};
    Future fingerprint(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_encryption_ed25519_key")(encryption.copy()),"rust_buffer");auto ed25519=optional_key(fingerprint.buffer());
    Future identity(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_encryption_curve25519_key")(encryption.copy()),"rust_buffer");auto curve25519=optional_key(identity.buffer());
    Future last_device(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_encryption_is_last_device")(encryption.copy()),"i8");bool last=last_device.boolean();
    return result+",\"ed25519Key\":"+json_escape(ed25519)+",\"curve25519Key\":"+json_escape(curve25519)+",\"isLastDevice\":"+(last?"true":"false")+"}";
}
