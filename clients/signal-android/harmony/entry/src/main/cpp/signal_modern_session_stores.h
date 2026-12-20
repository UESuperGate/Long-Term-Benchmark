// Uses the selected upstream generated callback layouts, never the legacy ABI.
#pragma once

#ifdef LTB_LIBSIGNAL_MODERN
template<typename Pointer>
struct OwnedCallbackValue : NativeKeyHandle<Pointer> {
  OwnedCallbackValue(Pointer pointer, const char *destroy) : NativeKeyHandle<Pointer>(destroy) {
    this->value = pointer;
  }
};

static void callback_destroy(void *) {
  // The bridge invokes synchronous FFI operations. Contexts outlive the call;
  // Rust drops its callback wrapper before returning to that call's owner.
}

static SignalSessionStore make_session_store(OutgoingSession &state) {
  return {&state,
    [](void *ctx, SignalMutPointerSessionRecord *result, SignalMutPointerProtocolAddress address) -> int32_t {
      OwnedCallbackValue owned(address, "signal_address_destroy");
      try { return OutgoingSession::load(ctx, result, {address.raw}); }
      catch (...) { result->raw = nullptr; return -1; }
    },
    [](void *ctx, SignalMutPointerProtocolAddress address, SignalMutPointerSessionRecord record) -> int32_t {
      OwnedCallbackValue owned_address(address, "signal_address_destroy");
      OwnedCallbackValue owned_record(record, "signal_session_record_destroy");
      try { return OutgoingSession::store(ctx, {address.raw}, {record.raw}); }
      catch (...) { return -1; }
    }, callback_destroy};
}

static SignalIdentityKeyStore make_identity_store(OutgoingSession &state) {
  return {&state,
    [](void *ctx, SignalPairOfMutPointerPrivateKeyMutPointerPublicKey *out) -> int32_t {
      *out = {};
      auto &state = *static_cast<OutgoingSession *>(ctx);
      try {
        auto clone_private = reinterpret_cast<decltype(&signal_privatekey_clone)>(load_symbol("signal_privatekey_clone"));
        if (auto *error = clone_private(&out->first, {state.identity.private_key.raw})) {
          state.identity.free_error(error); return -1;
        }
        if (auto *error = state.clone_public(&out->second, {state.identity.public_key.raw})) {
          state.identity.free_error(error);
          state.identity.destroy_private(out->first);
          *out = {}; return -1;
        }
        return 0;
      } catch (...) { return -1; }
    }, OutgoingSession::registration_id,
    [](void *ctx, SignalMutPointerPublicKey *out, SignalMutPointerProtocolAddress address) -> int32_t {
      OwnedCallbackValue owned(address, "signal_address_destroy");
      try { return OutgoingSession::get(ctx, out, {address.raw}); }
      catch (...) { out->raw = nullptr; return -1; }
    },
    [](void *ctx, uint8_t *changed, SignalMutPointerProtocolAddress address,
       SignalMutPointerPublicKey key) -> int32_t {
      OwnedCallbackValue owned_address(address, "signal_address_destroy");
      OwnedCallbackValue owned_key(key, "signal_publickey_destroy");
      *changed = 0;
      try { return OutgoingSession::save(ctx, {address.raw}, {key.raw}); }
      catch (...) { return -1; }
    },
    [](void *ctx, bool *trusted, SignalMutPointerProtocolAddress address,
       SignalMutPointerPublicKey key, uint32_t direction) -> int32_t {
      OwnedCallbackValue owned_address(address, "signal_address_destroy");
      OwnedCallbackValue owned_key(key, "signal_publickey_destroy");
      *trusted = false;
      try {
        const auto status = OutgoingSession::trusted(ctx, {address.raw}, {key.raw}, direction);
        if (status < 0) return -1;
        *trusted = status == 1;
        return 0;
      } catch (...) { return -1; }
    }, callback_destroy};
}
#else
static SignalSessionStore make_session_store(OutgoingSession &state) {
  return {&state, OutgoingSession::load, OutgoingSession::store};
}
static SignalIdentityKeyStore make_identity_store(OutgoingSession &state) {
  return {&state, OutgoingSession::key_pair, OutgoingSession::registration_id,
    OutgoingSession::save, OutgoingSession::get, OutgoingSession::trusted};
}
#endif
