// Real SDK typing notification callback, scoped to the open conversation.
struct ModernTypingState {
    std::mutex mutex;std::unique_ptr<Object> task;std::string room,error;
    std::vector<std::string> users;bool closed=false;
};
static std::map<uint64_t,std::shared_ptr<ModernTypingState>> modern_typing;
static std::mutex modern_typing_callback_mutex;
static std::map<uint64_t,std::weak_ptr<ModernTypingState>> modern_typing_callbacks;
static uint64_t next_modern_typing_callback=1;
static void modern_typing_callback_free(uint64_t id){
    std::lock_guard<std::mutex>lock(modern_typing_callback_mutex);modern_typing_callbacks.erase(id);
}
static uint64_t modern_typing_callback_clone(uint64_t id){
    std::lock_guard<std::mutex>lock(modern_typing_callback_mutex);auto found=modern_typing_callbacks.find(id);
    if(found==modern_typing_callbacks.end())return 0;
    auto copy=next_modern_typing_callback++;modern_typing_callbacks.emplace(copy,found->second);return copy;
}
static void modern_typing_update(uint64_t id,Buffer buffer,void*,Status*status){
    *status=Status{};std::shared_ptr<ModernTypingState>state;
    {std::lock_guard<std::mutex>lock(modern_typing_callback_mutex);auto found=modern_typing_callbacks.find(id);if(found!=modern_typing_callbacks.end())state=found->second.lock();}
    try{
        // Always consume the transferred RustBuffer, including late callbacks.
        auto bytes=lift(buffer);modern_timeline::Reader reader(bytes,modern_release_timeline_handle);
        auto value=read_org_matrix_rustcomponents_sdk_FfiConverterSequenceString(reader);reader.finish();
        std::vector<std::string>users;for(const auto&user:value.items)users.push_back(user.string());
        if(state){std::lock_guard<std::mutex>lock(state->mutex);if(!state->closed)state->users=std::move(users);}
    }catch(const std::exception&error){
        if(state){std::lock_guard<std::mutex>lock(state->mutex);if(!state->closed)state->error=error.what();}
        status->code=2;status->error=lower(std::string("SDK typing callback failed"));
    }
}
struct TypingVTable {void(*free)(uint64_t);uint64_t(*clone)(uint64_t);void(*call)(uint64_t,Buffer,void*,Status*);};
static void modern_close_typing(uint64_t client){
    auto found=modern_typing.find(client);if(found==modern_typing.end())return;auto state=found->second;std::exception_ptr failure;
    // Mark closed before cancellation so a concurrent final update cannot
    // repopulate a conversation that is leaving the foreground.
    {std::lock_guard<std::mutex>lock(state->mutex);state->closed=true;state->users.clear();}
    try{if(state->task){Status status{};symbol<void(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_taskhandle_cancel")(state->task->copy(),&status);check(status);}}
    catch(...){failure=std::current_exception();}
    modern_typing.erase(found);
    if(failure)std::rethrow_exception(failure);
}
static std::string modern_typing_users(uint64_t client,const std::string&room_id){
    auto found=modern_typing.find(client);
    if(found!=modern_typing.end()&&found->second->room!=room_id){modern_close_typing(client);found=modern_typing.end();}
    if(found==modern_typing.end()){
        static bool initialized=false;
        if(!initialized){static TypingVTable table{modern_typing_callback_free,modern_typing_callback_clone,modern_typing_update};symbol<void(*)(TypingVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_typingnotificationslistener")(&table);initialized=true;}
        auto state=std::make_shared<ModernTypingState>();state->room=room_id;uint64_t callback;
        {std::lock_guard<std::mutex>lock(modern_typing_callback_mutex);callback=next_modern_typing_callback++;modern_typing_callbacks.emplace(callback,state);}
        try{
            Object room(modern_room(client,room_id),"room");Status status{};
            auto handle=symbol<uint64_t(*)(uint64_t,uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_subscribe_to_typing_notifications")(room.copy(),callback,&status);check(status);
            if(!handle)throw std::runtime_error("Missing SDK typing subscription handle");
            state->task=std::make_unique<Object>(handle,"taskhandle");modern_typing.emplace(client,state);
        }catch(...){modern_typing_callback_free(callback);throw;}
        found=modern_typing.find(client);
    }
    auto state=found->second;std::lock_guard<std::mutex>lock(state->mutex);
    if(!state->error.empty())throw std::runtime_error(state->error);
    std::string result="[";for(const auto&user:state->users){if(result.size()>1)result+=',';result+=json_escape(user);}return result+"]";
}
