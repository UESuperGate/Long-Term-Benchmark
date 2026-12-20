#pragma once
#include <cstdint>
#include <cstring>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace modern_timeline {
using ReleaseHandle = void(*)(const std::string&,uint64_t);
struct OwnedHandle {
    uint64_t value;std::string free_symbol;ReleaseHandle release;
    OwnedHandle(uint64_t v,std::string s,ReleaseHandle f):value(v),free_symbol(std::move(s)),release(f){if(!value||!release)throw std::runtime_error("Invalid SDK owned timeline handle");}
    OwnedHandle(const OwnedHandle&)=delete;
    ~OwnedHandle(){try{release(free_symbol,value);}catch(...){}}
};
struct Value {
    enum class Kind{Null,Boolean,Unsigned,Signed,Floating,Text,Record,Sequence,Map,Enumeration,Owned};
    Kind kind=Kind::Null;bool boolean=false;uint64_t unsigned_value=0;int64_t signed_value=0;double floating_value=0;
    std::string text;std::map<std::string,Value> fields;std::vector<Value> items;std::shared_ptr<OwnedHandle> handle;
    static Value flag(bool v){Value r;r.kind=Kind::Boolean;r.boolean=v;return r;}
    static Value number(uint64_t v){Value r;r.kind=Kind::Unsigned;r.unsigned_value=v;return r;}
    static Value signed_number(int64_t v){Value r;r.kind=Kind::Signed;r.signed_value=v;return r;}
    static Value floating(double v){Value r;r.kind=Kind::Floating;r.floating_value=v;return r;}
    static Value string(std::string v){Value r;r.kind=Kind::Text;r.text=std::move(v);return r;}
    static Value record(){Value r;r.kind=Kind::Record;return r;}
    static Value sequence(){Value r;r.kind=Kind::Sequence;return r;}
    static Value mapping(){Value r;r.kind=Kind::Map;return r;}
    static Value variant(const char*name,uint32_t tag){Value r;r.kind=Kind::Enumeration;r.text=name;r.unsigned_value=tag;return r;}
    const Value&field(const std::string&name)const{auto found=fields.find(name);if(found==fields.end())throw std::runtime_error("Missing SDK timeline field: "+name);return found->second;}
    const std::string&string()const{if(kind!=Kind::Text)throw std::runtime_error("Expected SDK timeline text");return text;}
    bool flag()const{if(kind!=Kind::Boolean)throw std::runtime_error("Expected SDK timeline boolean");return boolean;}
    uint64_t number()const{if(kind!=Kind::Unsigned)throw std::runtime_error("Expected SDK timeline unsigned number");return unsigned_value;}
    bool empty()const{return kind==Kind::Null;}
};
class Reader {
    const std::vector<uint8_t>&data;size_t position=0;ReleaseHandle release;
public:
    Reader(const std::vector<uint8_t>&bytes,ReleaseHandle free):data(bytes),release(free){if(data.size()>16*1024*1024)throw std::runtime_error("SDK timeline record exceeds limit");}
    uint64_t number(size_t count){if(!count||count>8||position>data.size()||count>data.size()-position)throw std::runtime_error("Truncated SDK timeline record");uint64_t result=0;while(count--)result=(result<<8)|data[position++];return result;}
    int64_t signed_number(size_t count){auto value=number(count);if(count<8&&value&(uint64_t(1)<<(count*8-1)))value|=(~uint64_t(0))<<(count*8);int64_t result;std::memcpy(&result,&value,8);return result;}
    bool present(){auto value=number(1);if(value>1)throw std::runtime_error("Invalid SDK timeline optional/boolean");return value!=0;}
    size_t count(){auto value=number(4);if(value>16384)throw std::runtime_error("SDK timeline collection exceeds limit");return size_t(value);}
    std::string string(){auto size=number(4);if(position>data.size()||size>data.size()-position)throw std::runtime_error("Truncated SDK timeline text");std::string value(data.begin()+position,data.begin()+position+size);position+=size;return value;}
    Value owned(const char*symbol){auto handle=number(8);if(!handle||!release)throw std::runtime_error("Invalid SDK owned timeline handle");try{Value value;value.kind=Value::Kind::Owned;value.handle=std::make_shared<OwnedHandle>(handle,symbol,release);return value;}catch(...){try{release(symbol,handle);}catch(...){}throw;}}
    double floating(size_t count){if(count==4){uint32_t bits=uint32_t(number(4));float value;std::memcpy(&value,&bits,4);return value;}uint64_t bits=number(8);double value;std::memcpy(&value,&bits,8);return value;}
    void finish()const{if(position!=data.size())throw std::runtime_error("Unexpected SDK timeline trailing fields");}
};
}
