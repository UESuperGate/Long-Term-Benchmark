// The original SealedSenderConstraint parses its own service-issued certificate
// through libsignal and reads expiration. This is metadata parsing, not a claim
// that a production sealed-sender trust-root signature has been validated.
static napi_value sender_certificate_expiration(napi_env env,napi_callback_info info) {
  try {
    size_t argc=2;napi_value inputs[2];
    if(napi_get_cb_info(env,info,&argc,inputs,nullptr,nullptr)!=napi_ok || argc!=1)
      throw std::runtime_error("Sender certificate bytes are required");
    const auto bytes=read_key_bytes(env,inputs[0],4096);
    if(!bytes.length)throw std::runtime_error("Invalid sender certificate length");
    std::lock_guard<std::mutex> lock(serial);open_library();
    IdentityOperation operation;
    using Deserialize=SignalFfiError *(*)(SignalMutPointerSenderCertificate *,SignalBorrowedBuffer);
    using Destroy=SignalFfiError *(*)(SignalMutPointerSenderCertificate);
    using Expiration=SignalFfiError *(*)(uint64_t *,SignalConstPointerSenderCertificate);
    struct CertificateOwner {
      SignalMutPointerSenderCertificate value{nullptr};
      Destroy destroy=reinterpret_cast<Destroy>(load_symbol("signal_sender_certificate_destroy"));
      FnErrorFree free_error=reinterpret_cast<FnErrorFree>(load_symbol("signal_error_free"));
      ~CertificateOwner(){if(value.raw){if(auto *error=destroy(value))free_error(error);}}
    } certificate;
    operation.check(reinterpret_cast<Deserialize>(load_symbol("signal_sender_certificate_deserialize"))(&certificate.value,bytes));
    uint64_t expiry=0;
    operation.check(reinterpret_cast<Expiration>(load_symbol("signal_sender_certificate_get_expiration"))(&expiry,{certificate.value.raw}));
    if(expiry>9007199254740991ULL)throw std::runtime_error("Sender certificate timestamp is not representable");
    napi_value result;
    if(napi_create_double(env,static_cast<double>(expiry),&result)!=napi_ok)
      throw std::runtime_error("Could not allocate sender certificate expiration");
    return result;
  } catch(const std::exception &error){napi_throw_error(env,nullptr,error.what());return nullptr;}
}
