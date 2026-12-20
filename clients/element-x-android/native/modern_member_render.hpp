#pragma once
#include "modern_timeline_render.hpp"

namespace modern_timeline {
// Preserve Infinite explicitly; it is not a large finite JavaScript number.
inline std::string member_json(const Value&member){
    const auto&power=member.field("powerLevel");bool infinite=named(power,"Infinite");std::string level="null";
    if(!infinite){
        if(!named(power,"Value"))throw std::runtime_error("Unknown SDK member power level");
        const auto&value=power.field("value");if(value.kind!=Value::Kind::Signed||value.signed_value<-9007199254740991LL||value.signed_value>9007199254740991LL)throw std::runtime_error("SDK member power is outside exact UI range");
        level=std::to_string(value.signed_value);
    }
    const auto&membership=member.field("membership");const auto&role=member.field("suggestedRoleForPowerLevel");
    if(membership.kind!=Value::Kind::Enumeration||membership.unsigned_value<1||membership.unsigned_value>6)throw std::runtime_error("Invalid SDK member membership");
    static const char*roles[]={"","Creator","Administrator","Moderator","Member"};
    if(role.kind!=Value::Kind::Enumeration||role.unsigned_value<1||role.unsigned_value>4)throw std::runtime_error("Invalid SDK member role");
    auto custom=named(membership,"Custom")?membership.field("value").string():std::string{};
    return "{\"id\":"+json(member.field("userId").string())+",\"name\":"+json(optional_text(member,"displayName"))+",\"avatar\":"+json(optional_text(member,"avatarUrl"))+",\"membership\":"+std::to_string(membership.unsigned_value)+",\"customMembership\":"+json(custom)+",\"power\":"+level+",\"powerInfinite\":"+(infinite?"true":"false")+",\"role\":"+std::to_string(role.unsigned_value)+",\"roleName\":"+json(roles[role.unsigned_value])+",\"ignored\":"+(member.field("isIgnored").flag()?"true":"false")+",\"ambiguous\":"+(member.field("isNameAmbiguous").flag()?"true":"false")+",\"reason\":"+json(optional_text(member,"membershipChangeReason"))+",\"serviceMember\":"+(member.field("isServiceMember").flag()?"true":"false")+"}";
}
}
