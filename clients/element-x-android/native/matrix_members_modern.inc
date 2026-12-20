// Complete pinned member records are decoded by the existing official readers.
#include "modern_member_render.hpp"
static std::string modern_members(uint64_t client,const std::string&room_id){
    // JoinedRoomLoadedFlowNode subscribes on resume before People is shown.
    // Keep one subscription per SyncService lifetime, not a resubscribe that
    // cancels the in-flight sync every time the UI reads its member cache.
    modern_start_sync(client);auto&subscriptions=member_subscriptions[client];
    if(std::find(subscriptions.begin(),subscriptions.end(),room_id)==subscriptions.end()){
        modern_subscribe_timeline_room(client,room_id);subscriptions.push_back(room_id);
    }
    Object room(modern_room(client,room_id),"room");
    Future request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_room_members")(room.copy()),"u64");
    Object iterator(request.handle(),"roommembersiterator");std::string members="[";size_t total=0;
    for(;;){
        Status status{};auto buffer=symbol<Buffer(*)(uint64_t,uint32_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_roommembersiterator_next_chunk")(iterator.copy(),100,&status);check(status);
        auto bytes=lift(buffer);modern_timeline::Reader reader(bytes,modern_release_timeline_handle);
        if(!reader.present()){reader.finish();break;}
        // The pinned SDK filters unconvertible members after advancing its
        // chunk iterator, so Some(empty) is legal and must not mean EOF.
        auto count=reader.count();if(count>100)throw std::runtime_error("Invalid SDK member iterator chunk");
        for(size_t index=0;index<count;index++){
            auto member=read_org_matrix_rustcomponents_sdk_FfiConverterTypeRoomMember(reader);
            if(total++)members+=',';members+=modern_timeline::member_json(member);
        }
        reader.finish();
    }
    Future levels_request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_room_get_power_levels")(room.copy()),"u64");
    Object levels(levels_request.handle(),"roompowerlevels");Status status{};
    auto kick=symbol<int8_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_roompowerlevels_can_own_user_kick")(levels.copy(),&status);check(status);
    status={};auto ban=symbol<int8_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_roompowerlevels_can_own_user_ban")(levels.copy(),&status);check(status);
    if((kick!=0&&kick!=1)||(ban!=0&&ban!=1))throw std::runtime_error("Invalid SDK member permission boolean");
    bool can_kick=kick==1,can_ban=ban==1;
    return "{\"members\":"+members+"],\"canKick\":"+(can_kick?"true":"false")+",\"canBan\":"+(can_ban?"true":"false")+"}";
}
static void modern_moderate(uint64_t client,const std::string&room_id,const std::string&user,const std::string&operation,const std::string&reason){
    Object room(modern_room(client,room_id),"room");
    if(operation=="kickMember"){
        Future request(symbol<uint64_t(*)(uint64_t,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_kick_user")(room.copy(),lower(user),optional(reason,!reason.empty())),"void");request.done();
    }else if(operation=="banMember"){
        Future request(symbol<uint64_t(*)(uint64_t,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_ban_user")(room.copy(),lower(user),optional(reason,!reason.empty())),"void");request.done();
    }else if(operation=="unbanMember"){
        Future request(symbol<uint64_t(*)(uint64_t,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_unban_user")(room.copy(),lower(user),optional(reason,!reason.empty())),"void");request.done();
    }else throw std::runtime_error("Invalid member moderation operation");
}
