// Modern OAuth uses SDK-owned PKCE/state and OAuth session restoration.
struct OAuthAuthorization {
    uint64_t value;
    explicit OAuthAuthorization(uint64_t v):value(v){}
    ~OAuthAuthorization(){if(value){Status s{};symbol<void(*)(uint64_t,Status*)>("uniffi_matrix_sdk_fn_free_oauthauthorizationdata")(value,&s);if(s.code)release_buffer(s.error);}}
    uint64_t copy()const{Status s{};auto v=symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_fn_clone_oauthauthorizationdata")(value,&s);check(s);return v;}
};
static std::map<uint64_t,std::unique_ptr<OAuthAuthorization>> oauth_authorizations;
static constexpr const char *oauth_callback=LTB_MATRIX_OAUTH_CALLBACK;
static void abort_oauth(uint64_t client){auto it=oauth_authorizations.find(client);if(it==oauth_authorizations.end())return;auto auth=std::move(it->second);oauth_authorizations.erase(it);
    Future f(symbol<uint64_t(*)(uint64_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_client_abort_oauth_auth")(clone_client(client),auth->copy()),"void");f.done();
}
static void write_record_text(std::vector<uint8_t>&record,const std::string &text){uint32_t n=text.size();for(int shift:{24,16,8,0})record.push_back(uint8_t(n>>shift));record.insert(record.end(),text.begin(),text.end());}
static std::vector<uint8_t> oauth_configuration(){
    std::vector<uint8_t> config{1};write_record_text(config,"Element X on HarmonyOS");write_record_text(config,oauth_callback);write_record_text(config,"https://element.io/");
    config.insert(config.end(),{0,0,0,0,0,0,0}); // absent logo/TOS/policy, empty static registration map.
    return config;
}
static bool permitted_oauth_authorization_url(const std::string&url){
    if(url.find_first_of("# \r\n\t")!=std::string::npos)return false;
    if(url.rfind("https://",0)==0)return true;
    // The original SDK explicitly permits HTTP when the homeserver is HTTP.
    // Keep this platform development path confined to numeric loopback only.
    const std::string prefix="http://127.0.0.1:";
    if(url.rfind(prefix,0)!=0)return false;
    auto path=url.find('/',prefix.size());
    return path!=std::string::npos&&permitted_homeserver(url.substr(0,path));
}
static std::string start_oauth(uint64_t client){
    abort_oauth(client);auto config=oauth_configuration();
    Future f(symbol<uint64_t(*)(uint64_t,Buffer,Buffer,Buffer,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_url_for_oauth")(clone_client(client),lower(config),optional("",false),optional("",false),optional("",false),optional("",false)),"u64");
    auto auth=std::make_unique<OAuthAuthorization>(f.handle());Status s{};
    auto buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_fn_method_oauthauthorizationdata_login_url")(auth->copy(),&s);check(s);
    std::string url(reinterpret_cast<const char*>(buffer.data),buffer.len);
    symbol<void(*)(Buffer,Status*)>("ffi_matrix_sdk_rustbuffer_free")(buffer,&s);check(s);
    if(!permitted_oauth_authorization_url(url))throw std::runtime_error("OAuth authorization requires HTTPS or an explicit loopback HTTP browser URL");
    oauth_authorizations.emplace(client,std::move(auth));return url;
}
static std::vector<uint8_t> finish_oauth(uint64_t client,const std::string &callback){
    if(!oauth_authorizations.count(client))throw std::runtime_error("Start browser sign-in again");
    if(callback.size()>8192||callback.rfind(std::string(oauth_callback)+"?",0)!=0||callback.find_first_of("# \r\n\t")!=std::string::npos)throw std::runtime_error("Invalid browser sign-in callback");
    try{
        Future f(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_login_with_oauth_callback")(clone_client(client),lower(callback)),"void");f.done();
        oauth_authorizations.erase(client);Status s{};auto session=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_session")(clone_client(client),&s);check(s);return lift(session);
    }catch(...){try{abort_oauth(client);}catch(...){}throw;}
}

static std::string session_auth_kind(uint64_t client){
    Status s{};auto buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_session")(clone_client(client),&s);check(s);
    struct Secret {std::vector<uint8_t> bytes;~Secret(){std::fill(bytes.begin(),bytes.end(),0);}} record{lift(buffer)};
    auto &bytes=record.bytes;size_t offset=0;
    auto skip=[&]{auto n=record_number(bytes,offset,4);if(n>bytes.size()-offset)throw std::runtime_error("Invalid SDK session field");offset+=n;};
    auto optional_text=[&]{auto present=record_number(bytes,offset,1);if(present>1)throw std::runtime_error("Invalid SDK session optional field");if(present)skip();return present!=0;};
    skip();optional_text();skip();skip();skip();bool oauth=optional_text();record_number(bytes,offset,4);
    if(offset!=bytes.size())throw std::runtime_error("Unexpected SDK session fields");
    return oauth?"oauth":"matrix";
}
