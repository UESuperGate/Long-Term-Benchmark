// Real zkgroup ProfileKey derivation from each packaged release's FFI.
// The three fixed-buffer ABIs are identical in v0.69.1/v0.102.2/v0.103.0.
struct ProfileKeyMaterial {
  uint8_t key[32]{}, aci[17]{}, commitment[97]{}, version[64]{}, access[16]{};
  ~ProfileKeyMaterial() {
    auto clear=[](uint8_t *data,size_t size) {
      volatile uint8_t *value=data;
      for(size_t index=0;index<size;++index)value[index]=0;
    };
    clear(key,sizeof(key));clear(aci,sizeof(aci));clear(commitment,sizeof(commitment));
    clear(version,sizeof(version));clear(access,sizeof(access));
  }
};

static napi_value derive_profile_access_key(napi_env env,napi_callback_info info) {
  try {
    size_t argc=2;napi_value inputs[2];
    if(napi_get_cb_info(env,info,&argc,inputs,nullptr,nullptr)!=napi_ok || argc!=1)
      throw std::runtime_error("Profile key bytes are required");
    ProfileKeyMaterial material;
    const auto key=read_key_bytes(env,inputs[0],32);
    if(key.length!=32)throw std::runtime_error("Invalid profile key length");
    memcpy(material.key,key.base,32);
    std::lock_guard<std::mutex> lock(serial);open_library();
    IdentityOperation operation;
    using Access=SignalFfiError *(*)(uint8_t (*)[16],const uint8_t (*)[32]);
    operation.check(reinterpret_cast<Access>(load_symbol("signal_profile_key_derive_access_key"))(
      &material.access,&material.key));
    return identity_bytes(env,{material.access,16});
  } catch(const std::exception &error) {
    napi_throw_error(env,nullptr,error.what());return nullptr;
  }
}

static napi_value derive_profile_key_metadata(napi_env env,napi_callback_info info) {
  try {
    size_t argc=3;napi_value inputs[3];
    if(napi_get_cb_info(env,info,&argc,inputs,nullptr,nullptr)!=napi_ok || argc!=2)
      throw std::runtime_error("Profile key and ACI bytes are required");
    ProfileKeyMaterial material;
    const auto key=read_key_bytes(env,inputs[0],32);
    const auto aci=read_key_bytes(env,inputs[1],16);
    if(key.length!=32 || aci.length!=16)throw std::runtime_error("Invalid profile key or ACI length");
    memcpy(material.key,key.base,32);memcpy(material.aci+1,aci.base,16);
    std::lock_guard<std::mutex> lock(serial);open_library();
    IdentityOperation operation;
    using Commitment=SignalFfiError *(*)(uint8_t (*)[97],const uint8_t (*)[32],const uint8_t (*)[17]);
    using Version=SignalFfiError *(*)(uint8_t (*)[64],const uint8_t (*)[32],const uint8_t (*)[17]);
    using Access=SignalFfiError *(*)(uint8_t (*)[16],const uint8_t (*)[32]);
    operation.check(reinterpret_cast<Commitment>(load_symbol("signal_profile_key_get_commitment"))(
      &material.commitment,&material.key,&material.aci));
    operation.check(reinterpret_cast<Version>(load_symbol("signal_profile_key_get_profile_key_version"))(
      &material.version,&material.key,&material.aci));
    operation.check(reinterpret_cast<Access>(load_symbol("signal_profile_key_derive_access_key"))(
      &material.access,&material.key));
    for(uint8_t value:material.version)
      if(!((value>='0' && value<='9') || (value>='a' && value<='f')))
        throw std::runtime_error("Invalid native profile key version encoding");
    napi_value result,version;
    if(napi_create_object(env,&result)!=napi_ok ||
      napi_create_string_utf8(env,reinterpret_cast<const char *>(material.version),64,&version)!=napi_ok ||
      napi_set_named_property(env,result,"version",version)!=napi_ok ||
      napi_set_named_property(env,result,"commitment",identity_bytes(env,{material.commitment,97}))!=napi_ok ||
      napi_set_named_property(env,result,"accessKey",identity_bytes(env,{material.access,16}))!=napi_ok)
      throw std::runtime_error("Could not allocate native profile metadata");
    return result;
  } catch(const std::exception &error) {
    napi_throw_error(env,nullptr,error.what());return nullptr;
  }
}
