// Remote event actions. These APIs changed from pointers/bools to typed records
// and void futures; each pinned version also has its own send-reply result.
struct ModernActionBuffer {
    Buffer value{};std::unique_ptr<Object> embedded;
    explicit ModernActionBuffer(Buffer buffer,std::unique_ptr<Object> handle={}):value(buffer),embedded(std::move(handle)){}
    ModernActionBuffer(const ModernActionBuffer&)=delete;
    ~ModernActionBuffer(){if(value.data)release_buffer(value);}
    Buffer take(){if(embedded)embedded->take();auto result=value;value={};return result;}
};
static void modern_require_remote_event(const std::string&id){
    if(id.empty()||id.front()!='$')throw std::runtime_error("Choose a sent Matrix event");
}
static ModernActionBuffer modern_remote_event(const std::string&id){
    modern_require_remote_event(id);std::vector<uint8_t>bytes{0,0,0,1};auto size=uint32_t(id.size());
    for(int shift:{24,16,8,0})bytes.push_back(uint8_t(size>>shift));bytes.insert(bytes.end(),id.begin(),id.end());
    return ModernActionBuffer(lower(bytes));
}
static std::unique_ptr<Object> modern_action_markdown(const std::string&body){
    if(body.empty())throw std::runtime_error("Enter a message");
    auto method=symbol<uint64_t(*)(Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_func_message_event_content_from_markdown");
    ModernActionBuffer text(lower(body));Status status{};auto handle=method(text.take(),&status);check(status);
    if(!handle)throw std::runtime_error("Missing SDK message content");
    return std::make_unique<Object>(handle,"roommessageeventcontentwithoutrelation");
}
static ModernActionBuffer modern_edited_content(const std::string&body){
    auto content=modern_action_markdown(body);std::vector<uint8_t>bytes{0,0,0,1};
    for(int shift:{56,48,40,32,24,16,8,0})bytes.push_back(uint8_t(content->value>>shift));
    auto buffer=lower(bytes);return ModernActionBuffer(buffer,std::move(content));
}
static void modern_reply_message(uint64_t client,const std::string&id,const std::string&body){
    modern_require_remote_event(id);auto state=modern_current_timeline(client);
    auto method=symbol<uint64_t(*)(uint64_t,uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send_reply");
    auto content=modern_action_markdown(body);ModernActionBuffer event(lower(id));Object timeline(state->timeline->copy(),"timeline");
#if defined(LTB_MATRIX_SDK_260819)
    Future request(method(timeline.take(),content->take(),event.take()),"u64");Object sent(request.handle(),"sendhandle");
#else
    Future request(method(timeline.take(),content->take(),event.take()),"void");request.done();
#endif
}
static void modern_edit_message(uint64_t client,const std::string&id,const std::string&body){
    auto state=modern_current_timeline(client);auto method=symbol<uint64_t(*)(uint64_t,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_edit");
    auto event=modern_remote_event(id);auto edited=modern_edited_content(body);Object timeline(state->timeline->copy(),"timeline");
    Future request(method(timeline.take(),event.take(),edited.take()),"void");request.done();
}
static void modern_redact_message(uint64_t client,const std::string&id){
    auto state=modern_current_timeline(client);auto method=symbol<uint64_t(*)(uint64_t,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_redact_event");
    auto event=modern_remote_event(id);ModernActionBuffer reason(optional("",false));Object timeline(state->timeline->copy(),"timeline");
    Future request(method(timeline.take(),event.take(),reason.take()),"void");request.done();
}
static bool modern_react_message(uint64_t client,const std::string&id,const std::string&key){
    if(key.empty())throw std::runtime_error("Choose a reaction");auto state=modern_current_timeline(client);
    auto method=symbol<uint64_t(*)(uint64_t,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_toggle_reaction");
    auto event=modern_remote_event(id);ModernActionBuffer reaction(lower(key));Object timeline(state->timeline->copy(),"timeline");
    Future request(method(timeline.take(),event.take(),reaction.take()),"i8");return request.boolean();
}
static void modern_send_html_message(uint64_t client,const std::string&body,const std::string&html){
    if(body.empty()||html.empty())throw std::runtime_error("Enter plaintext and HTML bodies");auto state=modern_current_timeline(client);
    auto create=symbol<uint64_t(*)(Buffer,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_func_message_event_content_from_html");
    auto method=symbol<uint64_t(*)(uint64_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send");
    ModernActionBuffer plain(lower(body)),formatted(lower(html));Status status{};
    auto handle=create(plain.take(),formatted.take(),&status);check(status);if(!handle)throw std::runtime_error("Missing SDK HTML content");
    Object content(handle,"roommessageeventcontentwithoutrelation"),timeline(state->timeline->copy(),"timeline");
    Future request(method(timeline.take(),content.take()),"u64");Object sent(request.handle(),"sendhandle");
}
