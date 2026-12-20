// Genuine SDK media decryption/download. Cached timeline MediaSource handles
// retain encrypted-file keys; JSON fallback matches Android's media loader.
static uint64_t modern_media_source(uint64_t client,const std::string&key){
    if(key.empty())throw std::runtime_error("Missing media source");std::shared_ptr<modern_timeline::OwnedHandle>cached;
    auto timeline=modern_timelines.find(client);
    if(timeline!=modern_timelines.end()){std::lock_guard<std::mutex>lock(timeline->second->mutex);auto found=timeline->second->media.find(key);if(found!=timeline->second->media.end())cached=found->second;}
    Status status{};
    if(cached){
        if(cached->free_symbol!="uniffi_matrix_sdk_ffi_fn_free_mediasource")throw std::runtime_error("Invalid SDK media source type");
        auto handle=symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_clone_mediasource")(cached->value,&status);check(status);if(!handle)throw std::runtime_error("Missing SDK media source");return handle;
    }
    if(key.front()!='{')throw std::runtime_error("Encrypted media source is unavailable for this timeline item");
    auto method=symbol<uint64_t(*)(Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_constructor_mediasource_from_json");ModernActionBuffer input(lower(key));auto handle=method(input.take(),&status);check(status);if(!handle)throw std::runtime_error("Missing SDK media source");return handle;
}
static std::vector<uint8_t> modern_media_byte_array(Buffer buffer){
    auto bytes=lift(buffer);if(bytes.size()<4)throw std::runtime_error("Truncated SDK media byte array");uint32_t size=0;
    for(size_t index=0;index<4;index++)size=(size<<8)|bytes[index];
    if(!size||size!=bytes.size()-4)throw std::runtime_error("Invalid SDK media byte array length");
    return std::vector<uint8_t>(bytes.begin()+4,bytes.end());
}
static std::vector<uint8_t> modern_get_media_content(uint64_t client,const std::string&key){
    auto method=symbol<uint64_t(*)(uint64_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_client_get_media_content");Object source(modern_media_source(client,key),"mediasource"),owner(clone_client(client),"client");
    Future request(method(owner.take(),source.take()),"rust_buffer");return modern_media_byte_array(request.buffer());
}
static std::string modern_media_destination(const std::string&directory,const std::string&body){
    if(directory.empty()||directory.front()!='/'||directory.find('\0')!=std::string::npos||directory.find("/../")!=std::string::npos||(directory.size()>=3&&directory.compare(directory.size()-3,3,"/..")==0))throw std::runtime_error("Media cache directory required");
    std::string name=body.empty()?"media.bin":body;for(char&value:name)if(value=='/'||value=='\\'||value==':'||static_cast<unsigned char>(value)<32||value==127)value='_';
    if(name.empty()||name.front()=='.')name="media.bin";
    return directory+"/"+name;
}
static std::string modern_get_media_file(uint64_t client,const std::string&key,const std::string&mime,const std::string&directory,const std::string&body){
    auto destination=modern_media_destination(directory,body);
    auto method=symbol<uint64_t(*)(uint64_t,uint64_t,Buffer,Buffer,int8_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_get_media_file");
    auto persist=symbol<int8_t(*)(uint64_t,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_mediafilehandle_persist");
    Object source(modern_media_source(client,key),"mediasource"),owner(clone_client(client),"client");
    ModernActionBuffer filename(optional(destination.substr(destination.find_last_of('/')+1),!body.empty())),content_type(lower(mime.empty()?"application/octet-stream":mime)),temporary(optional(directory,true));
    Future request(method(owner.take(),source.take(),filename.take(),content_type.take(),0,temporary.take()),"u64");auto file_handle=request.handle();if(!file_handle)throw std::runtime_error("Missing SDK media file handle");Object file(file_handle,"mediafilehandle");
    ModernActionBuffer target(lower(destination));Object transfer(file.copy(),"mediafilehandle");Status status{};auto kept=persist(transfer.take(),target.take(),&status);check(status);
    if(kept!=1)throw std::runtime_error("Failed to persist downloaded media file");return destination;
}
