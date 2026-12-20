#pragma once

static SignalPreKeyStore make_prekey_store(InboundPreKeys &keys) {
#ifdef LTB_LIBSIGNAL_MODERN
  return {&keys, InboundPreKeys::load_ec,
    [](void *, uint32_t, SignalMutPointerPreKeyRecord record) -> int32_t {
      OwnedCallbackValue owned(record, "signal_pre_key_record_destroy");
      return -1; // A receive transaction never writes new private pre-keys.
    }, InboundPreKeys::remove_ec, callback_destroy};
#else
  return {&keys, InboundPreKeys::load_ec,
    [](void *, uint32_t, SignalConstPointerPreKeyRecord) -> int { return -1; }, InboundPreKeys::remove_ec};
#endif
}

static SignalSignedPreKeyStore make_signed_prekey_store(InboundPreKeys &keys) {
#ifdef LTB_LIBSIGNAL_MODERN
  return {&keys, InboundPreKeys::load_signed,
    [](void *, uint32_t, SignalMutPointerSignedPreKeyRecord record) -> int32_t {
      OwnedCallbackValue owned(record, "signal_signed_pre_key_record_destroy");
      return -1;
    }, callback_destroy};
#else
  return {&keys, InboundPreKeys::load_signed,
    [](void *, uint32_t, SignalConstPointerSignedPreKeyRecord) -> int { return -1; }};
#endif
}

static SignalKyberPreKeyStore make_kyber_prekey_store(InboundPreKeys &keys) {
#ifdef LTB_LIBSIGNAL_MODERN
  return {&keys, InboundPreKeys::load_kyber,
    [](void *, uint32_t, SignalMutPointerKyberPreKeyRecord record) -> int32_t {
      OwnedCallbackValue owned(record, "signal_kyber_pre_key_record_destroy");
      return -1;
    },
    [](void *ctx, uint32_t id, uint32_t signed_id, SignalMutPointerPublicKey base_key) -> int32_t {
      OwnedCallbackValue owned(base_key, "signal_publickey_destroy");
      auto &keys = *static_cast<InboundPreKeys *>(ctx);
      try {
        IdentityOperation serialized;
        serialized.check(reinterpret_cast<FnPublicSerialize>(load_symbol("signal_publickey_serialize"))(
          &serialized.output, {base_key.raw}));
        return keys.record_kyber_use(id, signed_id, {serialized.output.base, serialized.output.length});
      } catch (...) { return -1; }
    }, callback_destroy};
#else
  return {&keys, InboundPreKeys::load_kyber,
    [](void *, uint32_t, SignalConstPointerKyberPreKeyRecord) -> int { return -1; }, InboundPreKeys::mark_kyber_used};
#endif
}
