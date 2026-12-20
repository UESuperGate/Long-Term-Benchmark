// Binary QR image codec. Matrix SDK still owns QR format validation and linking.
// ZXing-C++ is Apache-2.0; the exact dependency is in qr_codec_dependency.json.
#include <napi/native_api.h>
#include "qr_codec_core.hpp"
#include <algorithm>
#include <cmath>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

struct QrWork {
    napi_async_work work{};napi_deferred promise{};
    bool encode=false;int width=0,height=0;
    std::vector<uint8_t> input,output;std::string error;
    ~QrWork(){std::fill(input.begin(),input.end(),0);std::fill(output.begin(),output.end(),0);}
};

static std::vector<uint8_t> bytes(napi_env env,napi_value value){
    bool typed=false;if(napi_is_typedarray(env,value,&typed)!=napi_ok||!typed)throw std::runtime_error("Expected Uint8Array");
    napi_typedarray_type type;size_t length,offset;void *data;napi_value buffer;
    if(napi_get_typedarray_info(env,value,&type,&length,&data,&buffer,&offset)!=napi_ok||type!=napi_uint8_array||length>64*1024*1024)throw std::runtime_error("Invalid QR byte array");
    return length?std::vector<uint8_t>(static_cast<uint8_t*>(data),static_cast<uint8_t*>(data)+length):std::vector<uint8_t>{};
}
static int dimension(napi_env env,napi_value value){
    double number;if(napi_get_value_double(env,value,&number)!=napi_ok||!std::isfinite(number)||number!=std::floor(number)||number<1||number>4096)throw std::runtime_error("Invalid QR image dimension");
    return int(number);
}
static void execute(napi_env,void *data){
    auto &w=*static_cast<QrWork*>(data);
    try{
        w.output=w.encode?ElementQr::encode(w.input,w.width):ElementQr::decode(w.input,w.width,w.height);
    }catch(const std::exception &error){w.error=error.what();}
}
static void complete(napi_env env,napi_status status,void *data){
    std::unique_ptr<QrWork> w(static_cast<QrWork*>(data));napi_value result;
    if(status!=napi_ok||!w->error.empty()){
        napi_value message;napi_create_string_utf8(env,w->error.empty()?"QR operation cancelled":w->error.c_str(),NAPI_AUTO_LENGTH,&message);napi_create_error(env,nullptr,message,&result);napi_reject_deferred(env,w->promise,result);
    }else{
        napi_value buffer;void *memory;napi_create_arraybuffer(env,w->output.size(),&memory,&buffer);std::copy(w->output.begin(),w->output.end(),static_cast<uint8_t*>(memory));napi_create_typedarray(env,napi_uint8_array,w->output.size(),buffer,0,&result);napi_resolve_deferred(env,w->promise,result);
    }
    napi_delete_async_work(env,w->work);
}
static napi_value invoke(napi_env env,napi_callback_info info,bool encode){
    try{
        size_t count=3;napi_value args[3];napi_get_cb_info(env,info,&count,args,nullptr,nullptr);
        if(count!=(encode?2u:3u))throw std::runtime_error("Unexpected QR codec arguments");
        auto work=std::make_unique<QrWork>();work->encode=encode;work->input=bytes(env,args[0]);work->width=dimension(env,args[1]);work->height=encode?work->width:dimension(env,args[2]);
        if(encode){if(work->input.empty()||work->input.size()>4096||work->width<128||work->width>1024)throw std::runtime_error("Invalid QR encoding size");}
        else if(work->input.size()!=size_t(work->width)*work->height*4)throw std::runtime_error("RGBA image size does not match dimensions");
        napi_value promise,name;napi_create_promise(env,&work->promise,&promise);napi_create_string_utf8(env,encode?"EncodeBinaryQr":"DecodeBinaryQr",NAPI_AUTO_LENGTH,&name);
        if(napi_create_async_work(env,nullptr,name,execute,complete,work.get(),&work->work)!=napi_ok)throw std::runtime_error("QR worker unavailable");
        if(napi_queue_async_work(env,work->work)!=napi_ok){napi_delete_async_work(env,work->work);throw std::runtime_error("QR worker queue unavailable");}
        work.release();return promise;
    }catch(const std::exception &error){napi_throw_error(env,nullptr,error.what());return nullptr;}
}
static napi_value encode(napi_env env,napi_callback_info info){return invoke(env,info,true);}
static napi_value decode(napi_env env,napi_callback_info info){return invoke(env,info,false);}
static napi_value initialize(napi_env env,napi_value exports){
    napi_property_descriptor properties[]={{"encode",nullptr,encode,nullptr,nullptr,nullptr,napi_default,nullptr},{"decode",nullptr,decode,nullptr,nullptr,nullptr,napi_default,nullptr}};
    napi_define_properties(env,exports,2,properties);return exports;
}
static napi_module module={1,0,nullptr,initialize,"elementxqrcode",nullptr,{0}};
extern "C" __attribute__((constructor)) void RegisterElementQrCodec(){napi_module_register(&module);}
