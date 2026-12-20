#pragma once
#include "modern_timeline_value.hpp"
#include <algorithm>

namespace modern_timeline {
inline std::string json(const std::string&s){std::string out="\"";const char*hex="0123456789abcdef";for(unsigned char c:s){if(c=='"'||c=='\\'){out+='\\';out+=char(c);}else if(c<32){out+="\\u00";out+=hex[c>>4];out+=hex[c&15];}else out+=char(c);}return out+'"';}
inline const Value*optional_field(const Value&v,const char*name){auto found=v.fields.find(name);return found==v.fields.end()||found->second.empty()?nullptr:&found->second;}
inline std::string optional_text(const Value&v,const char*name){auto field=optional_field(v,name);return field?field->string():std::string{};}
inline bool named(const Value&v,const char*name){return v.kind==Value::Kind::Enumeration&&v.text==name;}
using MediaSources=std::map<std::string,std::shared_ptr<OwnedHandle>>;

inline std::string event_json(const Value&event,const std::string&id,MediaSources&media){
    const auto&identifier=event.field("eventOrTransactionId");std::string event_id;
    if(named(identifier,"EventId"))event_id=identifier.field("eventId").string();
    else if(!named(identifier,"TransactionId"))throw std::runtime_error("Unknown SDK event identifier");
    const auto&content=event.field("content");std::string body,kind="state",msgtype="text",formatted,source,reactions="[]";bool message=false,edited=false;
    auto keep_source=[&](const Value&v){auto value=optional_field(v,"source");if(value){if(value->kind!=Value::Kind::Owned)throw std::runtime_error("Invalid SDK media source");media[id]=value->handle;source=id;}};
    if(named(content,"MsgLike")){
        const auto&like=content.field("content");const auto&type=like.field("kind");kind="message";
        if(named(type,"Message")){
            const auto&msg=type.field("content");message=true;body=msg.field("body").string();edited=msg.field("isEdited").flag();const auto&format=msg.field("msgType");
            const std::map<std::string,std::string>names{{"Text","text"},{"Notice","notice"},{"Emote","emote"},{"Image","image"},{"Audio","audio"},{"Video","video"},{"File","file"},{"Location","location"},{"Gallery","gallery"},{"Other","other"}};
            auto name=names.find(format.text);if(name==names.end())throw std::runtime_error("Unknown SDK message type");msgtype=name->second;
            if(auto detail=optional_field(format,"content")){keep_source(*detail);if(auto rich=optional_field(*detail,"formatted"))formatted=rich->field("body").string();}
        }else if(named(type,"Sticker")){body=type.field("body").string();msgtype="image";keep_source(type);}
        else if(named(type,"Poll"))body=type.field("question").string();
        else if(named(type,"Redacted"))body="Message removed";
        else if(named(type,"UnableToDecrypt")){kind="unable_to_decrypt";body="Unable to decrypt this message";}
        else if(named(type,"LiveLocation")){msgtype="location";const auto&location=type.field("content");body=optional_text(location,"body");if(body.empty())body="Live location";}
        else if(named(type,"Other"))body="Unsupported message type";
        else throw std::runtime_error("Unknown SDK message-like content");
        reactions="[";
        for(const auto&reaction:like.field("reactions").items){if(reactions.size()>1)reactions+=',';reactions+="{\"key\":"+json(reaction.field("key").string())+",\"count\":"+std::to_string(reaction.field("senders").items.size())+"}";}
        reactions+=']';
    }else if(named(content,"RoomMembership")){
        kind="membership";body=optional_text(content,"userDisplayName");if(body.empty())body=content.field("userId").string();
        const std::map<std::string,std::string>actions{{"JOINED"," joined"},{"LEFT"," left"},{"BANNED"," was banned"},{"UNBANNED"," was unbanned"},{"KICKED"," was removed"},{"INVITED"," was invited"},{"KICKED_AND_BANNED"," was removed and banned"},{"INVITATION_ACCEPTED"," accepted the invitation"},{"INVITATION_REJECTED"," declined the invitation"},{"INVITATION_REVOKED"," had the invitation revoked"},{"KNOCKED"," requested to join"},{"KNOCK_ACCEPTED"," was allowed to join"},{"KNOCK_RETRACTED"," cancelled the join request"},{"KNOCK_DENIED"," had the join request declined"}};
        auto change=optional_field(content,"change");auto action=change?actions.find(change->text):actions.end();body+=action==actions.end()?" — membership updated":action->second;auto reason=optional_text(content,"reason");if(!reason.empty())body+=": "+reason;
    }
    else if(named(content,"ProfileChange"))body="Profile updated";
    else if(named(content,"CallInvite"))body="Incoming call";
    else if(named(content,"RtcNotification"))body="A call was announced";
    else if(named(content,"State")){
        const auto&state=content.field("content");
        if(named(state,"RoomName"))body="Room name changed: "+optional_text(state,"name");
        else if(named(state,"RoomTopic"))body="Room topic changed: "+optional_text(state,"topic");
        else if(named(state,"RoomEncryption"))body="Room encryption enabled";
        else if(named(state,"RoomPinnedEvents"))body="Pinned messages changed";
        else body="Room settings updated";
    }else if(named(content,"FailedToParseMessageLike")||named(content,"FailedToParseState"))body="Unable to read this event";
    else throw std::runtime_error("Unknown SDK timeline content");
    unsigned send_state=0;bool retryable=false;std::string send_error;
    if(auto send=optional_field(event,"localSendState")){
        if(named(*send,"NotSentYet"))send_state=1;
        else if(named(*send,"SendingFailed")){send_state=2;retryable=send->field("isRecoverable").flag();const auto&error=send->field("error");send_error=optional_text(error,"msg");if(send_error.empty())send_error="Message could not be sent";}
        else if(named(*send,"Sent"))send_state=3;
        else throw std::runtime_error("Unknown SDK local send state");
    }
    std::vector<std::pair<std::string,uint64_t>>readers;
    for(const auto&entry:event.field("readReceipts").items){const auto&receipt=entry.field("value");auto stamp=optional_field(receipt,"timestamp");readers.emplace_back(entry.field("key").string(),stamp?stamp->number():0);}
    std::sort(readers.begin(),readers.end(),[](const auto&a,const auto&b){return a.second!=b.second?a.second>b.second:a.first<b.first;});std::string receipts="[";
    for(const auto&entry:readers){if(receipts.size()>1)receipts+=',';receipts+="{\"userId\":"+json(entry.first)+",\"timestamp\":"+std::to_string(entry.second)+"}";}receipts+=']';
    return "{\"id\":"+json(id)+",\"eventId\":"+json(event_id)+",\"sender\":"+json(event.field("sender").string())+",\"timestamp\":"+std::to_string(event.field("timestamp").number())+",\"own\":"+(event.field("isOwn").flag()?"true":"false")+",\"kind\":"+json(kind)+",\"message\":"+(message?"true":"false")+",\"msgtype\":"+json(msgtype)+",\"mediaSource\":"+json(source)+",\"body\":"+json(body)+",\"formattedBody\":"+json(formatted)+",\"editable\":"+(event.field("isEditable").flag()?"true":"false")+",\"canReply\":"+(event.field("canBeRepliedTo").flag()?"true":"false")+",\"edited\":"+(edited?"true":"false")+",\"sendState\":"+std::to_string(send_state)+",\"sendError\":"+json(send_error)+",\"sendRetryable\":"+(retryable?"true":"false")+",\"reactions\":"+reactions+",\"readReceipts\":"+receipts+"}";
}
}
