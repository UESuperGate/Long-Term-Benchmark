// UploadSource and UploadParameters match each pinned generated record layout.
#include <sys/stat.h>
struct ModernUploadWriter {
    std::vector<uint8_t>bytes;
    void number(uint64_t value,size_t count){for(size_t index=count;index;index--)bytes.push_back(uint8_t(value>>((index-1)*8)));}
    void text(const std::string&value){number(value.size(),4);bytes.insert(bytes.end(),value.begin(),value.end());}
    void optional_text(const std::string&value,bool present){bytes.push_back(uint8_t(present));if(present)text(value);}
    void optional_number(uint64_t value){bytes.push_back(1);number(value,8);}
};
static void modern_validate_upload_file(const std::string&path,const std::string&mime,uint64_t size){
    if(path.empty()||path.front()!='/'||path.find('\0')!=std::string::npos||mime.empty()||!size||size>16*1024*1024)throw std::runtime_error("Choose a file with valid media metadata");
    struct stat actual{};if(stat(path.c_str(),&actual)!=0||!S_ISREG(actual.st_mode)||actual.st_size<0||uint64_t(actual.st_size)!=size)throw std::runtime_error("Media file size does not match its current contents");
}
static std::vector<uint8_t> modern_upload_parameters(const std::string&path,const std::string&caption){
    ModernUploadWriter writer;writer.number(1,4);writer.text(path); // UploadSource.File
    writer.optional_text(caption,!caption.empty());writer.bytes.insert(writer.bytes.end(),3,0); // formatted, mentions, inReplyTo
#if defined(LTB_MATRIX_SDK_260819)
    writer.bytes.push_back(0); // extraContentJson added by the final SDK
#endif
    return writer.bytes;
}
static std::vector<uint8_t> modern_upload_file_info(const std::string&mime,uint64_t size){
    ModernUploadWriter writer;writer.optional_text(mime,true);writer.optional_number(size);writer.bytes.insert(writer.bytes.end(),2,0);return writer.bytes;
}
static std::vector<uint8_t> modern_upload_image_info(const std::string&mime,uint64_t width,uint64_t height,uint64_t size){
    ModernUploadWriter writer;writer.optional_number(height);writer.optional_number(width);writer.optional_text(mime,true);writer.optional_number(size);
    writer.bytes.insert(writer.bytes.end(),4,0); // thumbnailInfo, thumbnailSource, blurhash, isAnimated
    return writer.bytes;
}
static void modern_join_attachment(Object&handle){
    Future request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_sendattachmentjoinhandle_join")(handle.copy()),"void");request.done();
}
static void modern_send_file(uint64_t client,const std::string&path,const std::string&mime,uint64_t size){
    modern_validate_upload_file(path,mime,size);auto state=modern_current_timeline(client);
    auto method=symbol<uint64_t(*)(uint64_t,Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send_file");
    ModernActionBuffer params(lower(modern_upload_parameters(path,""))),info(lower(modern_upload_file_info(mime,size)));Object timeline(state->timeline->copy(),"timeline");Status status{};
    auto value=method(timeline.take(),params.take(),info.take(),&status);check(status);if(!value)throw std::runtime_error("Missing SDK attachment handle");
    Object handle(value,"sendattachmentjoinhandle");modern_join_attachment(handle);
}
static void modern_send_image(uint64_t client,const std::string&path,const std::string&mime,uint64_t width,uint64_t height,uint64_t size,const std::string&caption){
    if(!width||!height||width>65535||height>65535)throw std::runtime_error("Invalid image dimensions");modern_validate_upload_file(path,mime,size);auto state=modern_current_timeline(client);
    auto method=symbol<uint64_t(*)(uint64_t,Buffer,Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send_image");
    ModernActionBuffer params(lower(modern_upload_parameters(path,caption))),thumbnail(lower(std::vector<uint8_t>{0})),info(lower(modern_upload_image_info(mime,width,height,size)));Object timeline(state->timeline->copy(),"timeline");Status status{};
    auto value=method(timeline.take(),params.take(),thumbnail.take(),info.take(),&status);check(status);if(!value)throw std::runtime_error("Missing SDK attachment handle");
    Object handle(value,"sendattachmentjoinhandle");modern_join_attachment(handle);
}
