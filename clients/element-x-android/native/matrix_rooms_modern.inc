// Real SDK room cache and explicit legacy /sync component. This does not
// advertise Sliding Sync support or change the product's default discovery.
struct RoomRecord {
    std::vector<uint8_t> bytes;size_t offset=0;
    explicit RoomRecord(Buffer buffer):bytes(lift(buffer)){}
    ~RoomRecord(){std::fill(bytes.begin(),bytes.end(),0);}
    uint64_t number(size_t size=4){if(offset>bytes.size()||size>bytes.size()-offset)throw std::runtime_error("Truncated SDK room record");uint64_t value=0;while(size--)value=(value<<8)|bytes[offset++];return value;}
    std::string text(){auto size=number();if(size>bytes.size()-offset)throw std::runtime_error("Truncated SDK room text");std::string value(bytes.begin()+offset,bytes.begin()+offset+size);offset+=size;return value;}
    bool present(){auto value=number(1);if(value>1)throw std::runtime_error("Invalid SDK optional room field");return value!=0;}
    std::string optional_text(){return present()?text():std::string{};}
    void finish(){if(offset!=bytes.size())throw std::runtime_error("Unexpected SDK room record fields");}
};
static std::vector<std::unique_ptr<Object>> modern_rooms(uint64_t client){
    Status status{};auto buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_rooms")(clone_client(client),&status);check(status);RoomRecord record(buffer);
    auto count=record.number();if(count>16384||record.bytes.size()-record.offset!=count*8)throw std::runtime_error("Invalid SDK room handle sequence");
    std::vector<std::unique_ptr<Object>> rooms;rooms.reserve(count);
    for(uint64_t index=0;index<count;index++)rooms.emplace_back(std::make_unique<Object>(record.number(8),"room"));record.finish();return rooms;
}
static std::string modern_room_id(const Object&room){Status status{};auto buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_id")(room.copy(),&status);check(status);auto value=lift(buffer);return {value.begin(),value.end()};}
static uint64_t modern_room(uint64_t client,const std::string&id){
    auto rooms=modern_rooms(client);for(const auto &room:rooms)if(modern_room_id(*room)==id)return room->copy();
    throw std::runtime_error("Room is not available in this SDK session");
}
static std::string modern_room_list(uint64_t client){
    auto rooms=modern_rooms(client);std::string json="[";
    for(const auto &room:rooms){
        Status status{};auto id=modern_room_id(*room);
        auto name_buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_display_name")(room->copy(),&status);check(status);RoomRecord name_record(name_buffer);auto name=name_record.optional_text();name_record.finish();
        auto topic_buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_topic")(room->copy(),&status);check(status);RoomRecord topic_record(topic_buffer);auto topic=topic_record.optional_text();topic_record.finish();
        auto member_buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_room_membership")(room->copy(),&status);check(status);RoomRecord member_record(member_buffer);auto membership=member_record.number();member_record.finish();if(membership<1||membership>5)throw std::runtime_error("Unknown SDK room membership");
        Future encryption(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_room_is_encrypted")(room->copy()),"i8");bool encrypted=encryption.boolean();
        auto read_state=modern_room_read_state_from_room(*room,id);
        if(json.size()>1)json+=',';json+="{\"id\":"+json_escape(id)+",\"name\":"+json_escape(name)+",\"topic\":"+json_escape(topic)+",\"membership\":"+std::to_string(membership)+",\"encrypted\":"+(encrypted?"true":"false")+",\"readState\":"+read_state+"}";
    }
    return json+"]";
}
static std::string modern_sync_once_v2(uint64_t client){
    // SyncSettingsV2(Some(0ms), full_state=true). Use the genuine SDK v2 API;
    // do not replace it with application-side HTTP or claim native SSS parity.
    std::vector<uint8_t> settings{1,0,0,0,0,0,0,0,0,1};
    Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_sync_once_v2")(clone_client(client),lower(settings)),"rust_buffer");RoomRecord response(request.buffer());
    auto token=response.text();std::fill(token.begin(),token.end(),0);uint64_t counts[4]{};
    for(size_t group=0;group<4;group++){counts[group]=response.number();if(counts[group]>16384)throw std::runtime_error("Invalid SDK sync room count");for(uint64_t index=0;index<counts[group];index++)response.text();}
    response.finish();return "{\"protocol\":\"sdk_sync_v2\",\"invited\":"+std::to_string(counts[0])+",\"joined\":"+std::to_string(counts[1])+",\"left\":"+std::to_string(counts[2])+",\"knocked\":"+std::to_string(counts[3])+"}";
}

static void modern_send_raw(uint64_t client,const std::string&room_id,const std::string&type,const std::string&content){
    if(room_id.empty()||type.empty()||content.empty())throw std::runtime_error("Expected room, event type and JSON content");
    // Room.send_raw owns validation, encryption, session sharing and HTTP.
    // No application-side plaintext fallback is permitted here.
    Object room(modern_room(client,room_id),"room");
    Future request(symbol<uint64_t(*)(uint64_t,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_send_raw")(room.copy(),lower(type),lower(content)),"void");request.done();
}

static std::string modern_fetch_text(uint64_t client,const std::string&room_id,const std::string&event_id){
    Object room(modern_room(client,room_id),"room");
    Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_load_or_fetch_event")(room.copy(),lower(event_id)),"u64");Object event(request.handle(),"timelineevent");Status status{};
    auto buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_timelineevent_content")(event.copy(),&status);check(status);RoomRecord record(buffer);
    if(record.number()!=1||record.number()!=16||record.number()!=8)throw std::runtime_error("SDK event is not a supported text message");
    auto body=record.text();std::string formatted;
    if(record.present()){if(record.number()!=1)throw std::runtime_error("Unknown SDK message format");formatted=record.text();}
    // RoomMessage carries an optional replied-to event ID after typed content.
    auto reply_to=record.optional_text();record.finish();
    return "{\"eventId\":"+json_escape(event_id)+",\"body\":"+json_escape(body)+",\"formattedBody\":"+json_escape(formatted)+",\"inReplyToEventId\":"+json_escape(reply_to)+"}";
}

static void modern_stop_sync(uint64_t client){
    auto found=sync_services.find(client);if(found==sync_services.end()){member_subscriptions.erase(client);return;}
    Object service(found->second,"syncservice");
    try{Future request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_syncservice_stop")(service.copy()),"void");request.done();}
    catch(...){service.take();throw;} // Preserve the owned handle for retry.
    sync_services.erase(found);
    member_subscriptions.erase(client);
}
static void modern_start_sync(uint64_t client){
    if(sync_services.count(client))return;
    Status status{};Object builder(symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_sync_service")(clone_client(client),&status),"syncservicebuilder");check(status);
#if defined(LTB_MATRIX_SDK_260819)
    // The pinned final Android factory explicitly enables MSC4262. Preserve
    // that SDK behavior rather than suppressing its request at the adapter.
    builder.value=symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_syncservicebuilder_with_profiles_extension")(builder.take(),&status);check(status);
#endif
    Future finish(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_syncservicebuilder_finish")(builder.take()),"u64");Object service(finish.handle(),"syncservice");
    Future start(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_syncservice_start")(service.copy()),"void");start.done();sync_services.emplace(client,service.take());
}

static std::string modern_display_name(uint64_t client){
    Future request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_client_display_name")(clone_client(client)),"rust_buffer");auto bytes=lift(request.buffer());return {bytes.begin(),bytes.end()};
}
static void modern_set_display_name(uint64_t client,const std::string&name){
    Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_set_display_name")(clone_client(client),lower(name)),"void");request.done();
}
static void modern_close_notification_settings(uint64_t client){
    auto found=notification_settings.find(client);if(found==notification_settings.end())return;
    Object settings(found->second,"notificationsettings");notification_settings.erase(found);
}
static uint64_t modern_notification_settings(uint64_t client){
    // The original suspendLazy owns one SDK settings object per client. A new
    // instance reads persisted sync state and can lag an immediately preceding
    // mutation; retain the genuine SDK's live rules and event handler instead.
    auto found=notification_settings.find(client);
    if(found==notification_settings.end()){
        Future request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_client_get_notification_settings")(clone_client(client)),"u64");
        Object settings(request.handle(),"notificationsettings");notification_settings.emplace(client,settings.value);settings.take();found=notification_settings.find(client);
    }
    Status status{};auto copy=symbol<uint64_t(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_clone_notificationsettings")(found->second,&status);check(status);return copy;
}
static std::string modern_notification_rules(uint64_t client){
    Object settings(modern_notification_settings(client),"notificationsettings");
    Future def(symbol<uint64_t(*)(uint64_t,int8_t,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_get_default_room_notification_mode")(settings.copy(),1,0),"rust_buffer");
    RoomRecord record(def.buffer());auto mode=record.number(4);record.finish();
    static const char *modes[]={"","ALL_MESSAGES","MENTIONS_AND_KEYWORDS_ONLY","MUTE"};
    if(mode<1||mode>3)throw std::runtime_error("Invalid SDK notification mode");
    Future mention(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_is_room_mention_enabled")(settings.copy()),"i8");
    Future invite(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_is_invite_for_me_enabled")(settings.copy()),"i8");
    Future call(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_is_call_enabled")(settings.copy()),"i8");
    bool mentions=mention.boolean(),invites=invite.boolean(),calls=call.boolean();
    return std::string("{\"defaultEncryptedMode\":")+json_escape(modes[mode])+",\"roomMentionEnabled\":"+(mentions?"true":"false")+",\"inviteForMeEnabled\":"+(invites?"true":"false")+",\"callEnabled\":"+(calls?"true":"false")+"}";
}
static void modern_room_mentions(uint64_t client,bool enabled){
    Object settings(modern_notification_settings(client),"notificationsettings");
    Future request(symbol<uint64_t(*)(uint64_t,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_set_room_mention_enabled")(settings.copy(),enabled?1:0),"void");request.done();
}
static void modern_invite_notifications(uint64_t client,bool enabled){
    Object settings(modern_notification_settings(client),"notificationsettings");
    Future request(symbol<uint64_t(*)(uint64_t,int8_t)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_set_invite_for_me_enabled")(settings.copy(),enabled?1:0),"void");request.done();
}
static void modern_default_notifications(uint64_t client,uint32_t value){
    if(value<1||value>3)throw std::runtime_error("Invalid notification mode");
    Object settings(modern_notification_settings(client),"notificationsettings");
    std::vector<uint8_t> mode{0,0,0,uint8_t(value)};
    Future request(symbol<uint64_t(*)(uint64_t,int8_t,int8_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_notificationsettings_set_default_room_notification_mode")(settings.copy(),1,0,lower(mode)),"void");request.done();
}
static std::string modern_profile(uint64_t client,const std::string&user){
    Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_get_profile")(clone_client(client),lower(user)),"rust_buffer");RoomRecord record(request.buffer());
    auto id=record.text(),name=record.optional_text(),avatar=record.optional_text();std::string status="null",call="null";
#if defined(LTB_MATRIX_SDK_260819)
    if(record.present()){auto emoji=record.text(),text=record.text();status="{\"emoji\":"+json_escape(emoji)+",\"text\":"+json_escape(text)+"}";}
    if(record.present()){bool joined=record.present();call="{\"callJoinedTs\":"+(joined?std::to_string(record.number(8)):"null")+"}";}
#endif
    record.finish();return "{\"id\":"+json_escape(id)+",\"name\":"+json_escape(name)+",\"avatar\":"+json_escape(avatar)+",\"status\":"+status+",\"call\":"+call+"}";
}
static void modern_join_room(uint64_t client,const std::string&target){
    // An empty routing list leaves actual alias resolution and joins to the SDK.
    std::vector<uint8_t> servers{0,0,0,0};
    Future request(symbol<uint64_t(*)(uint64_t,Buffer,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_join_room_by_id_or_alias")(clone_client(client),lower(target),lower(servers)),"u64");Object room(request.handle(),"room");
}
static void modern_leave_room(uint64_t client,const std::string&id){
    Object room(modern_room(client,id),"room");Future request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_room_leave")(room.copy()),"void");request.done();
}
static void modern_room_name(uint64_t client,const std::string&id,const std::string&name){
    Object room(modern_room(client,id),"room");Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_set_name")(room.copy(),lower(name)),"void");request.done();
}
static void modern_room_topic(uint64_t client,const std::string&id,const std::string&topic){
    Object room(modern_room(client,id),"room");Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_set_topic")(room.copy(),lower(topic)),"void");request.done();
}

static std::string modern_create_room(uint64_t client,const std::string&name,const std::string&topic){
    if(name.empty())throw std::runtime_error("Enter a room name");std::vector<uint8_t> parameters;
    auto append_optional=[&](const std::string&text){parameters.push_back(text.empty()?0:1);if(!text.empty()){auto size=uint32_t(text.size());for(int shift=24;shift>=0;shift-=8)parameters.push_back(uint8_t(size>>shift));parameters.insert(parameters.end(),text.begin(),text.end());}};
    append_optional(name);append_optional(topic);
    // Genuine SDK CreateRoomParameters: encrypted, non-direct, private chat;
    // no invitations/avatar/power overrides/join/history/alias; not a space.
    parameters.insert(parameters.end(),{1,0,0,0,0,2,0,0,0,1,0,0,0,0,0,0,0});
    Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_create_room")(clone_client(client),lower(parameters)),"rust_buffer");auto bytes=lift(request.buffer());return {bytes.begin(),bytes.end()};
}
static void modern_invite_room(uint64_t client,const std::string&id,const std::string&user){
    Object room(modern_room(client,id),"room");Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_room_invite_user_by_id")(room.copy(),lower(user)),"void");request.done();
}

static bool modern_is_user_blocked(uint64_t client,const std::string&user){
    Future request(symbol<uint64_t(*)(uint64_t)>("uniffi_matrix_sdk_ffi_fn_method_client_ignored_users")(clone_client(client)),"rust_buffer");RoomRecord record(request.buffer());auto count=record.number();if(count>16384)throw std::runtime_error("Invalid SDK ignored-user count");bool found=false;
    for(uint64_t index=0;index<count;index++)if(record.text()==user)found=true;record.finish();return found;
}
static std::string modern_own_user_id(uint64_t client){
    Status status{};auto buffer=symbol<Buffer(*)(uint64_t,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_user_id")(clone_client(client),&status);check(status);auto bytes=lift(buffer);return {bytes.begin(),bytes.end()};
}
static void modern_change_user_block(uint64_t client,const std::string&user,bool block){
    if(user==modern_own_user_id(client))throw std::runtime_error("You cannot block your own account");
    if(block){Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_ignore_user")(clone_client(client),lower(user)),"void");request.done();}
    else{Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_unignore_user")(clone_client(client),lower(user)),"void");request.done();}
}

static std::string modern_start_direct_room(uint64_t client,const std::string&user){
    if(user==modern_own_user_id(client))throw std::runtime_error("Select another account to start a direct room");
    Status status{};auto existing=symbol<Buffer(*)(uint64_t,Buffer,Status*)>("uniffi_matrix_sdk_ffi_fn_method_client_get_dm_room")(clone_client(client),lower(user),&status);check(status);RoomRecord record(existing);uint64_t handle=record.present()?record.number(8):0;Object room(handle,"room");record.finish();if(handle)return modern_room_id(room);
    std::vector<uint8_t> parameters{0,0,1,1,0,0,0,2,0,0,0,3,1,0,0,0,1};
    auto size=uint32_t(user.size());for(int shift=24;shift>=0;shift-=8)parameters.push_back(uint8_t(size>>shift));parameters.insert(parameters.end(),user.begin(),user.end());
    // avatar, power overrides, join/history overrides, alias absent; not space.
    parameters.insert(parameters.end(),{0,0,0,0,0,0});
    Future request(symbol<uint64_t(*)(uint64_t,Buffer)>("uniffi_matrix_sdk_ffi_fn_method_client_create_room")(clone_client(client),lower(parameters)),"rust_buffer");auto bytes=lift(request.buffer());return {bytes.begin(),bytes.end()};
}
