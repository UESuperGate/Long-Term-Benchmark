// Genuine SDK timeline subscriptions; layouts come from each pinned binding.
#include "modern_timeline_value.hpp"
#include "modern_timeline_render.hpp"
#if defined(LTB_MATRIX_SDK_260819)
#include "modern_timeline_readers_260819.inc"
#else
#include "modern_timeline_readers_26056.inc"
#endif
static std::atomic<uint64_t> modern_timeline_release_errors{0};
static void modern_release_timeline_handle(const std::string&name,uint64_t handle){
    Status status{};try{symbol<void(*)(uint64_t,Status*)>(name.c_str())(handle,&status);check(status);}catch(...){modern_timeline_release_errors++;throw;}
}
#include "matrix_typing_modern.inc"
struct ModernTimelineState {
    std::mutex mutex;std::unique_ptr<Object> timeline,task;std::string room,error;
    std::vector<std::shared_ptr<modern_timeline::OwnedHandle>>items;modern_timeline::MediaSources media;
    bool closed=false;uint64_t updates=0;
};
static std::mutex modern_timeline_callback_mutex;
static std::map<uint64_t,std::shared_ptr<ModernTimelineState>>modern_timeline_callbacks;
static std::map<uint64_t,std::shared_ptr<ModernTimelineState>>modern_timelines;
static uint64_t next_modern_timeline_callback=1;
static std::vector<std::shared_ptr<modern_timeline::OwnedHandle>> modern_timeline_items(const modern_timeline::Value&value){
    if(value.kind!=modern_timeline::Value::Kind::Sequence)throw std::runtime_error("Expected SDK timeline item sequence");std::vector<std::shared_ptr<modern_timeline::OwnedHandle>>result;result.reserve(value.items.size());
    for(const auto&item:value.items){if(!item.handle)throw std::runtime_error("Missing SDK timeline item handle");result.push_back(item.handle);}return result;
}
static void modern_apply_timeline_diff(ModernTimelineState&state,const modern_timeline::Value&diff){
    auto&items=state.items;auto index=[&](const char*name,bool end=false){auto value=diff.field(name).number();if(value>items.size()||(!end&&value==items.size()))throw std::runtime_error("Invalid SDK timeline diff index");return size_t(value);};
    auto item=[&](){const auto&value=diff.field("value");if(!value.handle)throw std::runtime_error("Missing SDK timeline diff handle");return value.handle;};
    if(diff.text=="Append"){auto values=modern_timeline_items(diff.field("values"));items.insert(items.end(),values.begin(),values.end());}
    else if(diff.text=="Reset")items=modern_timeline_items(diff.field("values"));
    else if(diff.text=="Clear")items.clear();
    else if(diff.text=="PushFront")items.insert(items.begin(),item());
    else if(diff.text=="PushBack")items.push_back(item());
    else if(diff.text=="PopFront"){if(items.empty())throw std::runtime_error("Invalid SDK timeline pop");items.erase(items.begin());}
    else if(diff.text=="PopBack"){if(items.empty())throw std::runtime_error("Invalid SDK timeline pop");items.pop_back();}
    else if(diff.text=="Insert"){auto position=index("index",true);items.insert(items.begin()+position,item());}
    else if(diff.text=="Set")items[index("index")]=item();
    else if(diff.text=="Remove")items.erase(items.begin()+index("index"));
    else if(diff.text=="Truncate"){auto length=diff.field("length").number();if(length<items.size())items.resize(size_t(length));}
    else throw std::runtime_error("Unknown SDK timeline diff");
}
static void modern_timeline_update(uint64_t callback,Buffer buffer,void*,Status*status){
    *status=Status{};std::shared_ptr<ModernTimelineState>state;
    {std::lock_guard<std::mutex>lock(modern_timeline_callback_mutex);auto found=modern_timeline_callbacks.find(callback);if(found!=modern_timeline_callbacks.end())state=found->second;}
    try{
        auto bytes=lift(buffer);modern_timeline::Reader reader(bytes,modern_release_timeline_handle);auto diffs=read_org_matrix_rustcomponents_sdk_FfiConverterSequenceTypeTimelineDiff(reader);reader.finish();
        if(!state)return;std::lock_guard<std::mutex>lock(state->mutex);if(state->closed)return;
        for(const auto&diff:diffs.items)modern_apply_timeline_diff(*state,diff);state->updates++;
    }catch(const std::exception&error){
        if(state){std::lock_guard<std::mutex>lock(state->mutex);state->error=error.what();}
        status->code=2;status->error=lower(std::string("SDK timeline callback failed"));
    }
}
static void modern_timeline_callback_free(uint64_t id){
    std::shared_ptr<ModernTimelineState>released;
    {std::lock_guard<std::mutex>lock(modern_timeline_callback_mutex);auto found=modern_timeline_callbacks.find(id);if(found!=modern_timeline_callbacks.end()){released=std::move(found->second);modern_timeline_callbacks.erase(found);}}
}
static uint64_t modern_timeline_callback_clone(uint64_t id){
    std::lock_guard<std::mutex>lock(modern_timeline_callback_mutex);auto found=modern_timeline_callbacks.find(id);if(found==modern_timeline_callbacks.end())return 0;auto copy=next_modern_timeline_callback++;modern_timeline_callbacks.emplace(copy,found->second);return copy;
}
struct TimelineVTable {void(*free)(uint64_t);uint64_t(*clone)(uint64_t);void(*update)(uint64_t,Buffer,void*,Status*);};
static void modern_close_timeline(uint64_t client){
    std::exception_ptr failure;try{modern_close_typing(client);}catch(...){failure=std::current_exception();}
    auto found=modern_timelines.find(client);if(found==modern_timelines.end()){if(failure)std::rethrow_exception(failure);return;}auto state=found->second;
    try{if(state->task){Status status{};symbol<void(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_taskhandle_cancel")(state->task->copy(),&status);check(status);}}
    catch(...){if(!failure)failure=std::current_exception();}
    {std::lock_guard<std::mutex>lock(state->mutex);state->closed=true;state->items.clear();state->media.clear();}
    modern_timelines.erase(found);
    if(failure)std::rethrow_exception(failure);
}
static std::shared_ptr<ModernTimelineState> modern_current_timeline(uint64_t client){
    auto found=modern_timelines.find(client);if(found==modern_timelines.end())throw std::runtime_error("Open a room conversation first");return found->second;
}
static void modern_subscribe_timeline_room(uint64_t client,const std::string&room_id){
    // Match the frozen Android RoomSyncSubscriber. A timeline listener alone
    // observes local echoes/cache; the real SyncService needs this room stream.
    if(room_id.empty()||room_id.front()!='!'||room_id.size()>4096)throw std::runtime_error("Expected a Matrix room ID");
    modern_start_sync(client);Status status{};
    Object service(symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_clone_syncservice")(sync_services.at(client),&status),"syncservice");check(status);
    Object rooms(symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_syncservice_room_list_service")(service.take(),&status),"roomlistservice");check(status);
    std::vector<uint8_t>ids{0,0,0,1};uint32_t size=uint32_t(room_id.size());for(int shift:{24,16,8,0})ids.push_back(uint8_t(size>>shift));ids.insert(ids.end(),room_id.begin(),room_id.end());
    Future subscribe(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_roomlistservice_subscribe_to_rooms")(rooms.copy(),lower(ids)),"void");subscribe.done();
}
static void modern_open_timeline(uint64_t client,const std::string&room_id){
    modern_close_timeline(client);static bool initialized=false;
    modern_subscribe_timeline_room(client,room_id);
    if(!initialized){static TimelineVTable table{modern_timeline_callback_free,modern_timeline_callback_clone,modern_timeline_update};symbol<void(*)(TimelineVTable*)>("uniffi_matrix_sdk_ffi_fn_init_callback_vtable_timelinelistener")(&table);initialized=true;}
    Object room(modern_room(client,room_id),"room");Future request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_room_timeline")(room.copy()),"u64");
    auto state=std::make_shared<ModernTimelineState>();state->room=room_id;state->timeline=std::make_unique<Object>(request.handle(),"timeline");uint64_t callback;
    {std::lock_guard<std::mutex>lock(modern_timeline_callback_mutex);callback=next_modern_timeline_callback++;modern_timeline_callbacks.emplace(callback,state);}
    try{
        Future subscription(symbol<uint64_t(*)(uint64_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_timeline_add_listener")(state->timeline->copy(),callback),"u64");state->task=std::make_unique<Object>(subscription.handle(),"taskhandle");modern_timelines[client]=state;
    }catch(...){modern_timeline_callback_free(callback);throw;}
}
static uint64_t modern_clone_timeline_item(const modern_timeline::OwnedHandle&item){Status status{};auto value=symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_clone_timelineitem")(item.value,&status);check(status);return value;}
static std::string modern_timeline_json(uint64_t client){
    auto state=modern_current_timeline(client);std::vector<std::shared_ptr<modern_timeline::OwnedHandle>>items;
    {std::lock_guard<std::mutex>lock(state->mutex);if(!state->error.empty())throw std::runtime_error(state->error);items=state->items;}
    std::string result="[";modern_timeline::MediaSources media;
    for(const auto&item:items){
        Status status{};auto event_buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_timelineitem_as_event")(modern_clone_timeline_item(*item),&status);check(status);auto bytes=lift(event_buffer);modern_timeline::Reader reader(bytes,modern_release_timeline_handle);auto event=read_org_matrix_rustcomponents_sdk_FfiConverterOptionalTypeEventTimelineItem(reader);reader.finish();if(event.empty())continue;
        auto id_buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_timelineitem_unique_id")(modern_clone_timeline_item(*item),&status);check(status);RoomRecord id(id_buffer);auto unique_id=id.text();id.finish();
        if(result.size()>1)result+=',';result+=modern_timeline::event_json(event,unique_id,media);
    }
    {std::lock_guard<std::mutex>lock(state->mutex);state->media.swap(media);}return result+"]";
}
static modern_timeline::Value modern_room_info_from_room(const Object&room,const std::string&id){
    Future request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_room_room_info")(room.copy()),"rust_buffer");auto bytes=lift(request.buffer());modern_timeline::Reader reader(bytes,modern_release_timeline_handle);auto result=read_org_matrix_rustcomponents_sdk_FfiConverterTypeRoomInfo(reader);reader.finish();if(result.field("id").string()!=id)throw std::runtime_error("SDK room metadata identity mismatch");return result;
}
static modern_timeline::Value modern_room_info(uint64_t client,const std::string&id){Object room(modern_room(client,id),"room");return modern_room_info_from_room(room,id);}
static std::string modern_room_read_state_json(const modern_timeline::Value&info){
    bool marked=info.field("isMarkedUnread").flag();auto messages=info.field("numUnreadMessages").number(),notifications=info.field("numUnreadNotifications").number(),mentions=info.field("numUnreadMentions").number();
    return std::string("{\"markedUnread\":")+(marked?"true":"false")+",\"hasUnread\":"+(marked||messages||notifications||mentions?"true":"false")+",\"matchesUnreadFilter\":"+(marked||notifications?"true":"false")+",\"hasMentions\":"+(mentions?"true":"false")+"}";
}
static std::string modern_room_read_state_from_room(const Object&room,const std::string&id){return modern_room_read_state_json(modern_room_info_from_room(room,id));}
static std::string modern_room_read_state(uint64_t client,const std::string&id){return modern_room_read_state_json(modern_room_info(client,id));}
static std::string modern_room_call_status(uint64_t client,const std::string&id){
    auto info=modern_room_info(client,id);std::string participants="[";for(const auto&user:info.field("activeRoomCallParticipants").items){if(participants.size()>1)participants+=',';participants+=json_escape(user.string());}return std::string("{\"active\":")+(info.field("hasRoomCall").flag()?"true":"false")+",\"participants\":"+participants+"]}";
}
static void modern_timeline_send(uint64_t client,const std::string&body){
    if(body.empty())throw std::runtime_error("Enter a message");auto state=modern_current_timeline(client);Status status{};auto handle=symbol<uint64_t(*)(Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_func_message_event_content_from_markdown")(lower(body),&status);check(status);Object content(handle,"roommessageeventcontentwithoutrelation");
    Future request(symbol<uint64_t(*)(uint64_t,uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send")(state->timeline->copy(),content.take()),"u64");Object sent(request.handle(),"sendhandle");
}
static bool modern_timeline_paginate(uint64_t client){auto state=modern_current_timeline(client);Future request(symbol<uint64_t(*)(uint64_t,uint16_t)>("uniffi_matrix_sdk_ffi_fn_method_timeline_paginate_backwards")(state->timeline->copy(),30),"i8");return request.boolean();}
static Buffer modern_receipt_type(bool public_receipt){
    // The pinned generated ReceiptType converter writes ordinal + 1 as u32.
    return lower(std::vector<uint8_t>{0,0,0,uint8_t(public_receipt?1:2)});
}
static void modern_set_room_unread(uint64_t client,const std::string&id,bool unread){
    Object room(modern_room(client,id),"room");
    Future request(symbol<uint64_t(*)(uint64_t,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_room_set_unread_flag")(room.copy(),unread?1:0),"void");request.done();
}
static void modern_mark_room_read(uint64_t client,const std::string&id,bool public_receipt){
    // Preserve the shared client's original two actual SDK operations.
    modern_set_room_unread(client,id,false);Object room(modern_room(client,id),"room");
    Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_mark_as_read")(room.copy(),modern_receipt_type(public_receipt)),"void");request.done();
}
static void modern_send_timeline_receipt(uint64_t client,const std::string&id,const std::string&event,bool public_receipt){
    auto state=modern_current_timeline(client);
    if(state->room!=id)throw std::runtime_error("The room for this read receipt is no longer open");
    if(event.empty()||event.front()!='$')throw std::runtime_error("Expected a Matrix event ID for a read receipt");
    Future request(symbol<uint64_t(*)(uint64_t,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_timeline_send_read_receipt")(state->timeline->copy(),modern_receipt_type(public_receipt),lower(event)),"void");request.done();
}
static void modern_send_typing_notice(uint64_t client,const std::string&id,bool typing){
    auto state=modern_current_timeline(client);
    if(state->room!=id)throw std::runtime_error("The room for this typing notice is no longer open");
    Object room(modern_room(client,id),"room");
    Future request(symbol<uint64_t(*)(uint64_t,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_room_typing_notice")(room.copy(),typing?1:0),"void");request.done();
}
static void modern_retry_messages(uint64_t client){
    auto state=modern_current_timeline(client);Object room(modern_room(client,state->room),"room");Status status{};
    symbol<void(*)(uint64_t,int8_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_enable_send_queue")(room.copy(),1,&status);check(status);
}
