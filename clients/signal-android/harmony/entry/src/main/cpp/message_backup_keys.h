// Version-matched libsignal backup derivation. Never substitute a local KDF
// for the release's implementation or silently discard its secrecy token.
#ifndef LTB_LIBSIGNAL_MODERN
struct SignalMutPointerMessageBackupKey { void *raw; };
struct SignalConstPointerMessageBackupKey { const void *raw; };
#endif

struct BackupKeyMaterial {
  bool legacy = true;
  uint8_t backup[32]{}, aci[17]{}, id[16]{}, aes[32]{}, hmac[32]{}, token[32]{};
  ~BackupKeyMaterial() {
    auto clear = [](uint8_t *bytes, size_t size) {
      volatile uint8_t *destination = bytes;
      for (size_t i = 0; i < size; ++i) destination[i] = 0;
    };
    clear(backup, sizeof(backup)); clear(aci, sizeof(aci)); clear(id, sizeof(id));
    clear(aes, sizeof(aes)); clear(hmac, sizeof(hmac)); clear(token, sizeof(token));
  }
};

static void read_backup_key_material(napi_env env, size_t argc, napi_value *inputs, BackupKeyMaterial &material) {
    if (argc < 2) {
      throw std::runtime_error("Backup key and ACI bytes are required");
    }
    const auto key = read_key_bytes(env, inputs[0], 32);
    const auto aci = read_key_bytes(env, inputs[1], 16);
    if (key.length != 32 || aci.length != 16) throw std::runtime_error("Invalid backup key or ACI length");
    memcpy(material.backup, key.base, 32);
    // ServiceIdFixedWidthBinaryBytes starts with the ACI kind byte (zero).
    memcpy(material.aci + 1, aci.base, 16);
#ifdef LTB_LIBSIGNAL_MODERN
    if (argc != 3) throw std::runtime_error("Specify a forward secrecy token, or explicit null for a legacy backup");
    napi_value null_value;
    if (napi_get_null(env, &null_value) != napi_ok ||
        napi_strict_equals(env, inputs[2], null_value, &material.legacy) != napi_ok) {
      throw std::runtime_error("Invalid backup secrecy mode");
    }
    if (!material.legacy) {
      const auto token = read_key_bytes(env, inputs[2], 32);
      if (token.length != 32) throw std::runtime_error("Invalid backup forward secrecy token length");
      memcpy(material.token, token.base, 32);
    }
#else
    if (argc != 2) throw std::runtime_error("This Signal release does not support a forward secrecy token");
#endif
}

static void initialize_message_backup_key(BackupKeyMaterial &material,
  NativeKeyHandle<SignalMutPointerMessageBackupKey> &handle) {
    IdentityOperation operation;
    using DeriveId = SignalFfiError *(*)(uint8_t (*)[16], const uint8_t (*)[32], const uint8_t (*)[17]);
    operation.check(reinterpret_cast<DeriveId>(load_symbol("signal_backup_key_derive_backup_id"))(
      &material.id, &material.backup, &material.aci));
#ifdef LTB_LIBSIGNAL_MODERN
    using Create = SignalFfiError *(*)(SignalMutPointerMessageBackupKey *, const uint8_t (*)[32],
      const uint8_t (*)[16], const uint8_t (*)[32]);
    operation.check(reinterpret_cast<Create>(load_symbol("signal_message_backup_key_from_backup_key_and_backup_id"))(
      &handle.value, &material.backup, &material.id, material.legacy ? nullptr : &material.token));
#else
    using Create = SignalFfiError *(*)(SignalMutPointerMessageBackupKey *, const uint8_t (*)[32], const uint8_t (*)[16]);
    operation.check(reinterpret_cast<Create>(load_symbol("signal_message_backup_key_from_backup_key_and_backup_id"))(
      &handle.value, &material.backup, &material.id));
#endif
}

static napi_value derive_message_backup_keys(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 3;
    napi_value inputs[3];
    if (napi_get_cb_info(env, info, &argc, inputs, nullptr, nullptr) != napi_ok) {
      throw std::runtime_error("Backup key and ACI bytes are required");
    }
    BackupKeyMaterial material;
    read_backup_key_material(env, argc, inputs, material);
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation operation;
    NativeKeyHandle<SignalMutPointerMessageBackupKey> handle("signal_message_backup_key_destroy");
    initialize_message_backup_key(material, handle);
    using GetKey = SignalFfiError *(*)(uint8_t (*)[32], SignalConstPointerMessageBackupKey);
    operation.check(reinterpret_cast<GetKey>(load_symbol("signal_message_backup_key_get_aes_key"))(
      &material.aes, {handle.value.raw}));
    operation.check(reinterpret_cast<GetKey>(load_symbol("signal_message_backup_key_get_hmac_key"))(
      &material.hmac, {handle.value.raw}));
    napi_value result;
    if (napi_create_object(env, &result) != napi_ok ||
        napi_set_named_property(env, result, "backupId", identity_bytes(env, {material.id, 16})) != napi_ok ||
        napi_set_named_property(env, result, "aesKey", identity_bytes(env, {material.aes, 32})) != napi_ok ||
        napi_set_named_property(env, result, "hmacKey", identity_bytes(env, {material.hmac, 32})) != napi_ok) {
      throw std::runtime_error("Could not allocate backup key material");
    }
    return result;
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}
