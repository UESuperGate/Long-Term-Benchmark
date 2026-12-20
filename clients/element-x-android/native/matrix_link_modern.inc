// MSC4108 state and secrets come exclusively from the pinned Matrix SDK.
static std::string qr_error_name(bool login,uint32_t variant){
    static const char *grant_errors[]={"UnknownSdkError","DeviceIdAlreadyInUse","InvalidCheckCode","UnsupportedProtocol","MissingSecretsBackup","NotFound","Unknown","DeviceNotFound","OtherDeviceAlreadySignedIn","Cancelled","Expired","ConnectionInsecure","UnsupportedQrCodeType"};
    static const char *login_errors[]={"UnknownSdkError","LinkingNotSupported","Cancelled","Expired","ConnectionInsecure","Declined","Unknown","SlidingSyncNotAvailable","OAuthMetadataInvalid","OtherDeviceNotSignedIn","CheckCodeAlreadySent","CheckCodeCannotBeSent",
#if defined(LTB_MATRIX_SDK_260819)
    "ContinuationAlreadySent","ContinuationCannotBeSent",
#endif
    "NotFound","UnsupportedQrCodeType"};
    if(login)return variant<sizeof(login_errors)/sizeof(*login_errors)?login_errors[variant]:"UnknownSdkError";
    return variant<sizeof(grant_errors)/sizeof(*grant_errors)?grant_errors[variant]:"UnknownSdkError";
}
struct LinkState {
    std::mutex mutex;
    uint64_t future=0,attempt=0;
    bool cancelled=false,finished=false;
    std::string step="starting",qr_hex,check_code,verification_uri,user_code,error,error_type;
    uint32_t error_variant=0;
    std::unique_ptr<Object> check_sender,continuation;
};
static std::mutex link_callback_mutex;
static std::map<uint64_t,std::shared_ptr<LinkState>> link_callbacks;
static std::map<uint64_t,std::shared_ptr<LinkState>> link_flows;
static uint64_t next_link_callback=1;
static uint64_t record_number(const std::vector<uint8_t>&b,size_t &p,size_t n){if(p>b.size()||n>b.size()-p)throw std::runtime_error("Truncated SDK link state");uint64_t v=0;while(n--)v=(v<<8)|b[p++];return v;}
static std::string record_text(const std::vector<uint8_t>&b,size_t &p){auto n=record_number(b,p,4);if(n>b.size()-p)throw std::runtime_error("Truncated SDK link text");std::string v(b.begin()+p,b.begin()+p+n);p+=n;return v;}
static std::string json_escape(const std::string &s){std::string out="\"";const char *h="0123456789abcdef";for(uint8_t c:s){if(c=='"'||c=='\\'){out+='\\';out+=char(c);}else if(c<32){out+="\\u00";out+=h[c>>4];out+=h[c&15];}else out+=char(c);}return out+'"';}
static void link_callback_free(uint64_t id){std::lock_guard<std::mutex> lock(link_callback_mutex);link_callbacks.erase(id);}
static uint64_t link_callback_clone(uint64_t id){std::lock_guard<std::mutex> lock(link_callback_mutex);auto it=link_callbacks.find(id);if(it==link_callbacks.end())return 0;auto next=next_link_callback++;link_callbacks.emplace(next,it->second);return next;}
static void link_update(uint64_t id,Buffer buffer,void*,Status *status,bool generated,bool grant=true){
    *status=Status{};std::shared_ptr<LinkState> state;
    {std::lock_guard<std::mutex> lock(link_callback_mutex);auto it=link_callbacks.find(id);if(it!=link_callbacks.end())state=it->second;}
    // Callback IDs remain live until Rust invokes uniffiFree.
    try{
        auto b=lift(buffer);size_t offset=0;auto tag=record_number(b,offset,4);
        std::string step,qr,code,uri,user_code;std::unique_ptr<Object> check_sender,continuation;
        if(tag==1)step="starting";
        else if(generated&&tag==2){
            Object data(record_number(b,offset,8),"qrcodedata");Status s{};
            auto encoded=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_qrcodedata_to_bytes")(data.copy(),&s);
            check(s);auto bytes=lift(encoded);size_t pos=0;auto length=record_number(bytes,pos,4);if(length!=bytes.size()-pos)throw std::runtime_error("Invalid SDK QR bytes");
            static const char hex[]="0123456789abcdef";for(;pos<bytes.size();pos++){qr+=hex[bytes[pos]>>4];qr+=hex[bytes[pos]&15];}step="qr_ready";
        }else if(generated&&tag==3){check_sender=std::make_unique<Object>(record_number(b,offset,8),"checkcodesender");step="enter_check_code";}
        else if(!generated&&tag==2){record_number(b,offset,1);code=record_text(b,offset);step="confirm_check_code";}
        else if(tag==(generated?4:3)){
            if(grant)uri=record_text(b,offset);else user_code=record_text(b,offset);
#if defined(LTB_MATRIX_SDK_260819)
            if(grant)continuation=std::make_unique<Object>(record_number(b,offset,8),"continuationmessagesender");
#endif
            step=grant?"waiting_for_auth":"waiting_for_token";
        }else if(tag==(generated?5:4))step="syncing_secrets";
        else if(tag==(generated?6:5))step="sdk_done";
        else throw std::runtime_error("Unknown SDK linking state");
        if(offset!=b.size())throw std::runtime_error("Unexpected SDK linking state fields");
        if(state){std::lock_guard<std::mutex> lock(state->mutex);if(!state->cancelled){state->step=step;if(!qr.empty())state->qr_hex=qr;if(!code.empty())state->check_code=code;if(!uri.empty())state->verification_uri=uri;if(!user_code.empty())state->user_code=user_code;if(check_sender)state->check_sender=std::move(check_sender);if(continuation)state->continuation=std::move(continuation);}}
    }catch(const std::exception &e){if(state){std::lock_guard<std::mutex> lock(state->mutex);state->error=e.what();state->step="error";}}
}
static void link_generated_update(uint64_t id,Buffer b,void *out,Status *s){link_update(id,b,out,s,true);}
static void link_scanned_update(uint64_t id,Buffer b,void *out,Status *s){link_update(id,b,out,s,false);}
static void login_generated_update(uint64_t id,Buffer b,void *out,Status *s){link_update(id,b,out,s,true,false);}
static void login_scanned_update(uint64_t id,Buffer b,void *out,Status *s){link_update(id,b,out,s,false,false);}
struct LinkVTable {void(*free)(uint64_t);uint64_t(*clone)(uint64_t);void(*update)(uint64_t,Buffer,void*,Status*);};
static void init_link_callbacks(){
    static bool initialized=false;if(initialized)return;
    static LinkVTable generated{link_callback_free,link_callback_clone,link_generated_update};
    static LinkVTable scanned{link_callback_free,link_callback_clone,link_scanned_update};
    symbol<void(*)(LinkVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_grantgeneratedqrloginprogresslistener")(&generated);
    symbol<void(*)(LinkVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_grantqrloginprogresslistener")(&scanned);
    static LinkVTable login_generated{link_callback_free,link_callback_clone,login_generated_update};
    static LinkVTable login_scanned{link_callback_free,link_callback_clone,login_scanned_update};
    symbol<void(*)(LinkVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_generatedqrloginprogresslistener")(&login_generated);
    symbol<void(*)(LinkVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_qrloginprogresslistener")(&login_scanned);
    initialized=true;
}
static void cancel_link(uint64_t client){
    auto it=link_flows.find(client);if(it==link_flows.end())return;auto state=it->second;link_flows.erase(it);
    std::lock_guard<std::mutex> lock(state->mutex);state->cancelled=true;state->step="cancelled";state->qr_hex.clear();state->check_code.clear();state->user_code.clear();state->verification_uri.clear();state->check_sender.reset();state->continuation.reset();
    if(state->future)symbol<void(*)(uint64_t)>("ffi_matrix_sdk_ffi_rust_future_cancel_void")(state->future);
}
static uint64_t start_link(uint64_t client,const std::vector<uint8_t>*scan,bool login=false){
    cancel_link(client);init_link_callbacks();Status s{};
    uint64_t handler_value;
    if(login)handler_value=symbol<uint64_t(*)(uint64_t,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_new_login_with_qr_code_handler")(clone_client(client),lower(oauth_configuration()),&s);
    else handler_value=symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_new_grant_login_with_qr_code_handler")(clone_client(client),&s);
    check(s);Object handler(handler_value,login?"loginwithqrcodehandler":"grantloginwithqrcodehandler");
    auto state=std::make_shared<LinkState>();uint64_t callback;
    {std::lock_guard<std::mutex> lock(link_callback_mutex);callback=next_link_callback++;link_callbacks.emplace(callback,state);}
    uint64_t future;
    if(scan){
        std::vector<uint8_t> record;uint32_t size=scan->size();for(int shift:{24,16,8,0})record.push_back(uint8_t(size>>shift));record.insert(record.end(),scan->begin(),scan->end());
        Object data(symbol<uint64_t(*)(Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_constructor_qrcodedata_from_bytes")(lower(record),&s),"qrcodedata");
        if(s.code){
            link_callback_free(callback);
            try{check(s);}catch(const SdkFailure &error){
                // Both pinned SDKs expose the constructor's flat
                // QrCodeDecodeError::Crypto as variant 1. Preserve this actual
                // SDK parse rejection as the original scanner failure state;
                // it is separate from asynchronous grant/login failures.
                if(error.status_code!=1||error.variant!=1)throw;
                state->attempt=callback;state->finished=true;state->step="scan_failed";
                state->error=error.what();state->error_type="QrCodeDecodeError";state->error_variant=error.variant;
                link_flows[client]=state;return callback;
            }
        }
        if(login)future=symbol<uint64_t(*)(uint64_t,uint64_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_loginwithqrcodehandler_scan")(handler.take(),data.take(),callback);
        else future=symbol<uint64_t(*)(uint64_t,uint64_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_grantloginwithqrcodehandler_scan")(handler.take(),data.take(),callback);
    }else if(login)future=symbol<uint64_t(*)(uint64_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_loginwithqrcodehandler_generate")(handler.take(),callback);
    else future=symbol<uint64_t(*)(uint64_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_grantloginwithqrcodehandler_generate")(handler.take(),callback);
    state->attempt=callback;state->future=future;link_flows[client]=state;
    std::thread([state,future,login]{
        Future f(future,"void",600);std::string error,error_type;uint32_t variant=0;
        try{f.done();}catch(const SdkFailure &e){error=e.what();variant=e.variant;error_type=e.status_code==1?qr_error_name(login,variant):"SdkRuntimeFailure";}catch(const std::exception &e){error=e.what();error_type="BridgeError";}
        std::lock_guard<std::mutex> lock(state->mutex);state->future=0;state->finished=true;
        if(!state->cancelled){if(error.empty()&&state->error.empty())state->step="done";else{state->step="error";if(!error.empty()){state->error=error;state->error_type=error_type;state->error_variant=variant;}}}
    }).detach();
    return state->attempt;
}
static std::shared_ptr<LinkState> require_link(uint64_t client,const std::string &attempt){auto it=link_flows.find(client);if(it==link_flows.end()||std::to_string(it->second->attempt)!=attempt)throw std::runtime_error("Stale device linking attempt");return it->second;}
static std::string link_state(uint64_t client,const std::string &attempt){auto it=link_flows.find(client);if(it==link_flows.end())throw std::runtime_error("No device linking attempt");auto state=require_link(client,attempt);std::lock_guard<std::mutex> lock(state->mutex);
    return "{\"step\":"+json_escape(state->step)+",\"qrCodeHex\":"+json_escape(state->qr_hex)+",\"checkCode\":"+json_escape(state->check_code)+",\"verificationUri\":"+json_escape(state->verification_uri)+",\"userCode\":"+json_escape(state->user_code)+",\"error\":"+json_escape(state->error)+",\"errorType\":"+json_escape(state->error_type)+",\"errorVariant\":"+std::to_string(state->error_variant)+"}";
}
