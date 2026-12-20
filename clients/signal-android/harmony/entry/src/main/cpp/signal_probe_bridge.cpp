// NAPI bindings for the packaged OHOS libsignal FFI (v0.69.1).
#include <napi/native_api.h>
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <mutex>
#include <chrono>
#include <cmath>
#include <stdexcept>
#include <string>
#include <unordered_set>
#include <vector>

#ifdef LTB_LIBSIGNAL_MODERN
// The selected release's generated header is supplied by the builder; only C
// enum tags that collide with C++ typedef names are renamed, with a receipt.
#include "signal_ffi.h"
#else
struct SignalFfiError;
struct SignalOwnedBuffer { const uint8_t *base; size_t length; };
struct SignalBorrowedBuffer { const uint8_t *base; size_t length; };
struct SignalMutPointerPrivateKey { void *raw; };
struct SignalMutPointerPublicKey { void *raw; };
struct SignalConstPointerPrivateKey { const void *raw; };
struct SignalConstPointerPublicKey { const void *raw; };
struct SignalMutPointerSignedPreKeyRecord { void *raw; };
struct SignalConstPointerSignedPreKeyRecord { const void *raw; };
struct SignalMutPointerPreKeyRecord { void *raw; };
struct SignalConstPointerPreKeyRecord { const void *raw; };
struct SignalMutPointerKyberKeyPair { void *raw; };
struct SignalConstPointerKyberKeyPair { const void *raw; };
struct SignalMutPointerKyberPublicKey { void *raw; };
struct SignalConstPointerKyberPublicKey { const void *raw; };
struct SignalMutPointerKyberPreKeyRecord { void *raw; };
struct SignalConstPointerKyberPreKeyRecord { const void *raw; };
struct SignalMutPointerSenderCertificate { void *raw; };
struct SignalConstPointerSenderCertificate { const void *raw; };
#endif

using FnErrorMessage = SignalFfiError *(*)(const SignalFfiError *, const char **);
using FnErrorFree = void (*)(SignalFfiError *);
using FnFreeString = void (*)(const char *);
using FnFreeBuffer = void (*)(const uint8_t *, size_t);
using FnPrivateDeserialize = SignalFfiError *(*)(SignalMutPointerPrivateKey *, SignalBorrowedBuffer);
using FnPrivatePublic = SignalFfiError *(*)(SignalMutPointerPublicKey *, SignalConstPointerPrivateKey);
using FnPrivateDestroy = SignalFfiError *(*)(SignalMutPointerPrivateKey);
using FnPrivateAgree = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerPrivateKey, SignalConstPointerPublicKey);
using FnPublicSerialize = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerPublicKey);
using FnPublicDeserialize = SignalFfiError *(*)(SignalMutPointerPublicKey *, SignalBorrowedBuffer);
using FnPublicDestroy = SignalFfiError *(*)(SignalMutPointerPublicKey);
using FnPrivateGenerate = SignalFfiError *(*)(SignalMutPointerPrivateKey *);
using FnIdentitySerialize = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerPublicKey, SignalConstPointerPrivateKey);
using FnIdentityDeserialize = SignalFfiError *(*)(SignalMutPointerPrivateKey *, SignalMutPointerPublicKey *, SignalBorrowedBuffer);

struct Work {
  napi_async_work work;
  napi_deferred deferred;
  std::string result;
  bool ok = false;
};

static std::mutex serial;
static void *library = nullptr;

static void open_library() {
  if (library) return;
  library = dlopen("libsignal_ffi.so", RTLD_NOW | RTLD_LOCAL);
  if (!library) throw std::runtime_error("Could not load the Signal library");
}

static void *load_symbol(const char *name) {
  void *value = dlsym(library, name);
  if (!value) throw std::runtime_error(std::string("missing symbol ") + name);
  return value;
}

static SignalFfiError *read_identity_pair(SignalMutPointerPrivateKey *private_key,
    SignalMutPointerPublicKey *public_key, SignalBorrowedBuffer bytes) {
#ifdef LTB_LIBSIGNAL_MODERN
  auto deserialize = reinterpret_cast<decltype(&signal_identitykeypair_deserialize)>(
    load_symbol("signal_identitykeypair_deserialize"));
  SignalPairOfMutPointerPublicKeyMutPointerPrivateKey pair{};
  auto *error = deserialize(&pair, bytes);
  *public_key = pair.first;
  *private_key = pair.second;
  return error;
#else
  return reinterpret_cast<FnIdentityDeserialize>(load_symbol("signal_identitykeypair_deserialize"))(
    private_key, public_key, bytes);
#endif
}

static void error_message(SignalFfiError *error, const char **message) {
#ifdef LTB_LIBSIGNAL_MODERN
  SignalCStringPtr value = nullptr;
  auto get = reinterpret_cast<decltype(&signal_error_get_message)>(load_symbol("signal_error_get_message"));
  if (auto *nested = get(&value, error))
    reinterpret_cast<FnErrorFree>(load_symbol("signal_error_free"))(nested);
  *message = reinterpret_cast<const char *>(value);
#else
  reinterpret_cast<FnErrorMessage>(load_symbol("signal_error_get_message"))(error, message);
#endif
}

static std::string probe_libsignal() {
  std::lock_guard<std::mutex> lock(serial);
  open_library();

  auto signal_error_get_message = reinterpret_cast<FnErrorMessage>(load_symbol("signal_error_get_message"));
  auto signal_error_free = reinterpret_cast<FnErrorFree>(load_symbol("signal_error_free"));
  auto signal_free_string = reinterpret_cast<FnFreeString>(load_symbol("signal_free_string"));
  auto signal_free_buffer = reinterpret_cast<FnFreeBuffer>(load_symbol("signal_free_buffer"));
  auto signal_privatekey_deserialize = reinterpret_cast<FnPrivateDeserialize>(load_symbol("signal_privatekey_deserialize"));
  auto signal_privatekey_get_public_key = reinterpret_cast<FnPrivatePublic>(load_symbol("signal_privatekey_get_public_key"));
  auto signal_privatekey_destroy = reinterpret_cast<FnPrivateDestroy>(load_symbol("signal_privatekey_destroy"));
  auto signal_privatekey_agree = reinterpret_cast<FnPrivateAgree>(load_symbol("signal_privatekey_agree"));
  auto signal_publickey_serialize = reinterpret_cast<FnPublicSerialize>(load_symbol("signal_publickey_serialize"));
  auto signal_publickey_deserialize = reinterpret_cast<FnPublicDeserialize>(load_symbol("signal_publickey_deserialize"));
  auto signal_publickey_destroy = reinterpret_cast<FnPublicDestroy>(load_symbol("signal_publickey_destroy"));

  auto fail = [&](SignalFfiError *error, const char *where) -> std::string {
    const char *message = nullptr;
    if (error) {
      error_message(error, &message);
      std::string text = std::string("FAIL ") + where + ": " + (message ? message : "ffi error");
      if (message) signal_free_string(message);
      signal_error_free(error);
      return text;
    }
    return std::string("FAIL ") + where;
  };

  // RFC 7748 §6.1 Alice private key / expected public / Bob public / shared secret.
  unsigned char alice[32] = {
    0x77,0x07,0x6d,0x0a,0x73,0x18,0xa5,0x7d,0x3c,0x16,0xc1,0x72,0x51,0xb2,0x66,0x45,
    0xdf,0x4c,0x2f,0x87,0xeb,0xc0,0x99,0x2a,0xb1,0x77,0xfb,0xa5,0x1d,0xb9,0x2c,0x2a
  };
  unsigned char expected[33] = {
    0x05,
    0x85,0x20,0xf0,0x09,0x89,0x30,0xa7,0x54,0x74,0x8b,0x7d,0xdc,0xb4,0x3e,0xf7,0x5a,
    0x0d,0xbf,0x3a,0x0d,0x26,0x38,0x1a,0xf4,0xeb,0xa4,0xa9,0x8e,0xaa,0x9b,0x4e,0x6a
  };
  unsigned char bob[33] = {
    0x05,
    0xde,0x9e,0xdb,0x7d,0x7b,0x7d,0xc1,0xb4,0xd3,0x5b,0x61,0xc2,0xec,0xe4,0x35,0x37,
    0x3f,0x83,0x43,0xc8,0x5b,0x78,0x67,0x4d,0xad,0xfc,0x7e,0x14,0x6f,0x88,0x2b,0x4f
  };
  unsigned char secret[32] = {
    0x4a,0x5d,0x9d,0x5b,0xa4,0xce,0x2d,0xe1,0x72,0x8e,0x3b,0xf4,0x80,0x35,0x0f,0x25,
    0xe0,0x7e,0x21,0xc9,0x47,0xd1,0x9e,0x33,0x76,0xf0,0x9b,0x3c,0x1e,0x16,0x17,0x42
  };

  SignalMutPointerPrivateKey private_key{nullptr};
  SignalMutPointerPublicKey public_key{nullptr};
  SignalMutPointerPublicKey bob_key{nullptr};
  SignalOwnedBuffer serialized{nullptr, 0};
  SignalOwnedBuffer shared{nullptr, 0};

  if (SignalFfiError *error = signal_privatekey_deserialize(&private_key, {alice, 32})) {
    return fail(error, "privatekey_deserialize");
  }
  if (SignalFfiError *error = signal_privatekey_get_public_key(&public_key, {private_key.raw})) {
    signal_privatekey_destroy(private_key);
    return fail(error, "privatekey_get_public_key");
  }
  if (SignalFfiError *error = signal_publickey_serialize(&serialized, {public_key.raw})) {
    signal_publickey_destroy(public_key);
    signal_privatekey_destroy(private_key);
    return fail(error, "publickey_serialize");
  }
  if (serialized.length != 33 || memcmp(serialized.base, expected, 33) != 0) {
    signal_free_buffer(serialized.base, serialized.length);
    signal_publickey_destroy(public_key);
    signal_privatekey_destroy(private_key);
    return "FAIL public key mismatch vs RFC7748";
  }
  signal_free_buffer(serialized.base, serialized.length);

  if (SignalFfiError *error = signal_publickey_deserialize(&bob_key, {bob, 33})) {
    signal_publickey_destroy(public_key);
    signal_privatekey_destroy(private_key);
    return fail(error, "publickey_deserialize");
  }
  if (SignalFfiError *error = signal_privatekey_agree(&shared, {private_key.raw}, {bob_key.raw})) {
    signal_publickey_destroy(bob_key);
    signal_publickey_destroy(public_key);
    signal_privatekey_destroy(private_key);
    return fail(error, "privatekey_agree");
  }
  if (shared.length != 32 || memcmp(shared.base, secret, 32) != 0) {
    signal_free_buffer(shared.base, shared.length);
    signal_publickey_destroy(bob_key);
    signal_publickey_destroy(public_key);
    signal_privatekey_destroy(private_key);
    return "FAIL shared secret mismatch vs RFC7748";
  }
  signal_free_buffer(shared.base, shared.length);
  signal_publickey_destroy(bob_key);
  signal_publickey_destroy(public_key);
  signal_privatekey_destroy(private_key);

  return "PASS libsignal 0.69.1 FFI RFC7748 key-agreement probe; packaged product scaffold only; registration/message backend absent; no messaging E2E";
}

static void execute(napi_env, void *data) {
  auto *work = static_cast<Work *>(data);
  try {
    work->result = probe_libsignal();
    work->ok = work->result.rfind("PASS", 0) == 0;
  } catch (const std::exception &error) {
    work->result = std::string("FAIL ") + error.what();
    work->ok = false;
  } catch (...) {
    work->result = "FAIL unknown native error";
    work->ok = false;
  }
}

static void complete(napi_env env, napi_status status, void *data) {
  auto *work = static_cast<Work *>(data);
  napi_value result;
  napi_create_string_utf8(env, work->result.c_str(), work->result.size(), &result);
  if (work->ok && status == napi_ok) {
    napi_resolve_deferred(env, work->deferred, result);
  } else {
    napi_reject_deferred(env, work->deferred, result);
  }
  napi_delete_async_work(env, work->work);
  delete work;
}

static napi_value probe(napi_env env, napi_callback_info) {
  auto *work = new Work{};
  napi_value promise;
  napi_value name;
  napi_create_promise(env, &work->deferred, &promise);
  napi_create_string_utf8(env, "Signal libsignal probe", NAPI_AUTO_LENGTH, &name);
  napi_create_async_work(env, nullptr, name, execute, complete, work, &work->work);
  napi_queue_async_work(env, work->work);
  return promise;
}

struct IdentityOperation {
  FnErrorFree free_error = reinterpret_cast<FnErrorFree>(load_symbol("signal_error_free"));
  FnFreeBuffer free_buffer = reinterpret_cast<FnFreeBuffer>(load_symbol("signal_free_buffer"));
  FnPrivateDestroy destroy_private = reinterpret_cast<FnPrivateDestroy>(load_symbol("signal_privatekey_destroy"));
  FnPublicDestroy destroy_public = reinterpret_cast<FnPublicDestroy>(load_symbol("signal_publickey_destroy"));
  SignalMutPointerPrivateKey private_key{nullptr};
  SignalMutPointerPublicKey public_key{nullptr};
  SignalOwnedBuffer output{nullptr, 0};
  bool sensitive = false;

  void check(SignalFfiError *error) const {
    if (!error) return;
    free_error(error);
    throw std::runtime_error("Signal identity operation failed");
  }

  ~IdentityOperation() {
    if (output.base) {
      if (sensitive) {
        volatile uint8_t *bytes = const_cast<uint8_t *>(output.base);
        for (size_t i = 0; i < output.length; ++i) bytes[i] = 0;
      }
      free_buffer(output.base, output.length);
    }
    if (private_key.raw) {
      if (auto *error = destroy_private(private_key)) free_error(error);
    }
    if (public_key.raw) {
      if (auto *error = destroy_public(public_key)) free_error(error);
    }
  }
};

static napi_value identity_bytes(napi_env env, SignalOwnedBuffer bytes) {
  napi_value array_buffer, result;
  void *destination = nullptr;
  if (napi_create_arraybuffer(env, bytes.length, &destination, &array_buffer) != napi_ok ||
      napi_create_typedarray(env, napi_uint8_array, bytes.length, array_buffer, 0, &result) != napi_ok) {
    throw std::runtime_error("Could not allocate Signal identity bytes");
  }
  memcpy(destination, bytes.base, bytes.length);
  return result;
}

static napi_value generate_identity(napi_env env, napi_callback_info) {
  try {
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity;
    auto generate = reinterpret_cast<FnPrivateGenerate>(load_symbol("signal_privatekey_generate"));
    auto derive_public = reinterpret_cast<FnPrivatePublic>(load_symbol("signal_privatekey_get_public_key"));
    auto serialize = reinterpret_cast<FnIdentitySerialize>(load_symbol("signal_identitykeypair_serialize"));
    identity.check(generate(&identity.private_key));
    identity.check(derive_public(&identity.public_key, {identity.private_key.raw}));
    identity.sensitive = true;
    identity.check(serialize(&identity.output, {identity.public_key.raw}, {identity.private_key.raw}));
    return identity_bytes(env, identity.output);
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value identity_public_key(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 1, length = 0;
    napi_value argument;
    napi_typedarray_type type;
    void *input = nullptr;
    if (napi_get_cb_info(env, info, &argc, &argument, nullptr, nullptr) != napi_ok || argc != 1 ||
        napi_get_typedarray_info(env, argument, &type, &length, &input, nullptr, nullptr) != napi_ok ||
        type != napi_uint8_array || length == 0 || length > 256 || !input) {
      throw std::runtime_error("Invalid Signal identity bytes");
    }
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity;
    auto deserialize = &read_identity_pair;
    auto serialize = reinterpret_cast<FnPublicSerialize>(load_symbol("signal_publickey_serialize"));
    identity.check(deserialize(&identity.private_key, &identity.public_key, {static_cast<uint8_t *>(input), length}));
    identity.check(serialize(&identity.output, {identity.public_key.raw}));
    return identity_bytes(env, identity.output);
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

template<typename Pointer>
struct NativeKeyHandle {
  using Destroy = SignalFfiError *(*)(Pointer);
  Destroy destroy;
  FnErrorFree free_error = reinterpret_cast<FnErrorFree>(load_symbol("signal_error_free"));
  Pointer value{nullptr};

  explicit NativeKeyHandle(const char *symbol) : destroy(reinterpret_cast<Destroy>(load_symbol(symbol))) {}
  NativeKeyHandle(const NativeKeyHandle &) = delete;
  NativeKeyHandle &operator=(const NativeKeyHandle &) = delete;

  ~NativeKeyHandle() {
    if (value.raw) {
      if (auto *error = destroy(value)) free_error(error);
    }
  }
};

static SignalBorrowedBuffer read_key_bytes(napi_env env, napi_value argument, size_t maximum) {
  size_t length = 0;
  napi_typedarray_type type;
  void *input = nullptr;
  if (napi_get_typedarray_info(env, argument, &type, &length, &input, nullptr, nullptr) != napi_ok ||
      type != napi_uint8_array || !input || length == 0 || length > maximum) {
    throw std::runtime_error("Invalid Signal key material");
  }
  return {static_cast<uint8_t *>(input), length};
}

#ifdef LTB_LIBSIGNAL_MODERN
static constexpr uint32_t REGISTRATION_PRE_KEY_ID_LIMIT = 0x7fffffff;
#else
static constexpr uint32_t REGISTRATION_PRE_KEY_ID_LIMIT = 0xffffff;
#endif

static uint32_t read_pre_key_id(napi_env env, napi_value value, uint32_t minimum = 1,
    uint32_t limit = 0xffffff) {
  double id = 0;
  if (napi_get_value_double(env, value, &id) != napi_ok || !std::isfinite(id) ||
      id < minimum || id >= limit || std::floor(id) != id) {
    throw std::runtime_error("Invalid Signal pre-key ID");
  }
  return static_cast<uint32_t>(id);
}

static uint64_t key_timestamp() {
  return std::chrono::duration_cast<std::chrono::milliseconds>(
    std::chrono::system_clock::now().time_since_epoch()).count();
}

using FnSign = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerPrivateKey, SignalBorrowedBuffer);
using FnVerify = SignalFfiError *(*)(bool *, SignalConstPointerPublicKey, SignalBorrowedBuffer, SignalBorrowedBuffer);

static napi_value verify_pre_key_info(napi_env env, IdentityOperation &identity, uint32_t id,
    SignalOwnedBuffer public_key, SignalOwnedBuffer signature, uint32_t minimum_id = 1) {
  auto verify = reinterpret_cast<FnVerify>(load_symbol("signal_publickey_verify"));
  bool verified = false;
  identity.check(verify(&verified, {identity.public_key.raw}, {public_key.base, public_key.length},
    {signature.base, signature.length}));
  if (!verified) throw std::runtime_error("Signal pre-key signature does not match the identity");
  if (id < minimum_id || id >= REGISTRATION_PRE_KEY_ID_LIMIT) throw std::runtime_error("Invalid stored pre-key ID");

  napi_value result, id_value;
  if (napi_create_object(env, &result) != napi_ok || napi_create_uint32(env, id, &id_value) != napi_ok ||
      napi_set_named_property(env, result, "id", id_value) != napi_ok ||
      napi_set_named_property(env, result, "publicKey", identity_bytes(env, public_key)) != napi_ok ||
      napi_set_named_property(env, result, "signature", identity_bytes(env, signature)) != napi_ok) {
    throw std::runtime_error("Could not return the Signal pre-key");
  }
  return result;
}

static napi_value generate_signed_pre_key(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 2;
    napi_value args[2];
    if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok || argc != 2) {
      throw std::runtime_error("A Signal identity and pre-key ID are required");
    }
    const uint32_t id = read_pre_key_id(env, args[1], 1, REGISTRATION_PRE_KEY_ID_LIMIT);
    const auto identity_bytes_input = read_key_bytes(env, args[0], 256);
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity, pre_key, signature, serialized;
    NativeKeyHandle<SignalMutPointerSignedPreKeyRecord> record("signal_signed_pre_key_record_destroy");
    auto deserialize = &read_identity_pair;
    auto generate = reinterpret_cast<FnPrivateGenerate>(load_symbol("signal_privatekey_generate"));
    auto derive = reinterpret_cast<FnPrivatePublic>(load_symbol("signal_privatekey_get_public_key"));
    auto serialize_public = reinterpret_cast<FnPublicSerialize>(load_symbol("signal_publickey_serialize"));
    auto sign = reinterpret_cast<FnSign>(load_symbol("signal_privatekey_sign"));
    using NewRecord = SignalFfiError *(*)(SignalMutPointerSignedPreKeyRecord *, uint32_t, uint64_t,
      SignalConstPointerPublicKey, SignalConstPointerPrivateKey, SignalBorrowedBuffer);
    auto new_record = reinterpret_cast<NewRecord>(load_symbol("signal_signed_pre_key_record_new"));
    using Serialize = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerSignedPreKeyRecord);
    auto serialize = reinterpret_cast<Serialize>(load_symbol("signal_signed_pre_key_record_serialize"));

    identity.check(deserialize(&identity.private_key, &identity.public_key, identity_bytes_input));
    pre_key.check(generate(&pre_key.private_key));
    pre_key.check(derive(&pre_key.public_key, {pre_key.private_key.raw}));
    pre_key.check(serialize_public(&pre_key.output, {pre_key.public_key.raw}));
    signature.check(sign(&signature.output, {identity.private_key.raw}, {pre_key.output.base, pre_key.output.length}));
    serialized.sensitive = true;
    serialized.check(new_record(&record.value, id, key_timestamp(),
      {pre_key.public_key.raw}, {pre_key.private_key.raw}, {signature.output.base, signature.output.length}));
    serialized.check(serialize(&serialized.output, {record.value.raw}));
    return identity_bytes(env, serialized.output);
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value signed_pre_key_info(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 2;
    napi_value args[2];
    if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok || argc != 2) {
      throw std::runtime_error("A Signal identity and signed pre-key are required");
    }
    auto identity_input = read_key_bytes(env, args[0], 256);
    auto record_input = read_key_bytes(env, args[1], 1024);
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity, pre_key, signature;
    NativeKeyHandle<SignalMutPointerSignedPreKeyRecord> record("signal_signed_pre_key_record_destroy");
    auto deserialize = &read_identity_pair;
    auto serialize_public = reinterpret_cast<FnPublicSerialize>(load_symbol("signal_publickey_serialize"));
    using ReadRecord = SignalFfiError *(*)(SignalMutPointerSignedPreKeyRecord *, SignalBorrowedBuffer);
    using RecordPublic = SignalFfiError *(*)(SignalMutPointerPublicKey *, SignalConstPointerSignedPreKeyRecord);
    using RecordSignature = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerSignedPreKeyRecord);
    using RecordId = SignalFfiError *(*)(uint32_t *, SignalConstPointerSignedPreKeyRecord);
    auto read_record = reinterpret_cast<ReadRecord>(load_symbol("signal_signed_pre_key_record_deserialize"));
    auto get_public = reinterpret_cast<RecordPublic>(load_symbol("signal_signed_pre_key_record_get_public_key"));
    auto get_signature = reinterpret_cast<RecordSignature>(load_symbol("signal_signed_pre_key_record_get_signature"));
    auto get_id = reinterpret_cast<RecordId>(load_symbol("signal_signed_pre_key_record_get_id"));
    identity.check(deserialize(&identity.private_key, &identity.public_key, identity_input));
    pre_key.check(read_record(&record.value, record_input));
    pre_key.check(get_public(&pre_key.public_key, {record.value.raw}));
    pre_key.check(serialize_public(&pre_key.output, {pre_key.public_key.raw}));
    signature.check(get_signature(&signature.output, {record.value.raw}));
    uint32_t id = 0;
    pre_key.check(get_id(&id, {record.value.raw}));
    return verify_pre_key_info(env, identity, id, pre_key.output, signature.output);
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value generate_kyber_pre_key(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 2;
    napi_value args[2];
    if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok || argc != 2) {
      throw std::runtime_error("A Signal identity and Kyber pre-key ID are required");
    }
    const uint32_t id = read_pre_key_id(env, args[1], 0, REGISTRATION_PRE_KEY_ID_LIMIT);
    const auto bytes = read_key_bytes(env, args[0], 256);
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity, public_bytes, signature, serialized;
    NativeKeyHandle<SignalMutPointerKyberKeyPair> pair("signal_kyber_key_pair_destroy");
    NativeKeyHandle<SignalMutPointerKyberPublicKey> public_key("signal_kyber_public_key_destroy");
    NativeKeyHandle<SignalMutPointerKyberPreKeyRecord> record("signal_kyber_pre_key_record_destroy");
    using Generate = SignalFfiError *(*)(SignalMutPointerKyberKeyPair *);
    using GetPublic = SignalFfiError *(*)(SignalMutPointerKyberPublicKey *, SignalConstPointerKyberKeyPair);
    using SerializePublic = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerKyberPublicKey);
    using NewRecord = SignalFfiError *(*)(SignalMutPointerKyberPreKeyRecord *, uint32_t, uint64_t,
      SignalConstPointerKyberKeyPair, SignalBorrowedBuffer);
    using SerializeRecord = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerKyberPreKeyRecord);

    auto deserialize = &read_identity_pair;
    auto generate = reinterpret_cast<Generate>(load_symbol("signal_kyber_key_pair_generate"));
    auto get_public = reinterpret_cast<GetPublic>(load_symbol("signal_kyber_key_pair_get_public_key"));
    auto serialize_public = reinterpret_cast<SerializePublic>(load_symbol("signal_kyber_public_key_serialize"));
    auto sign = reinterpret_cast<FnSign>(load_symbol("signal_privatekey_sign"));
    auto new_record = reinterpret_cast<NewRecord>(load_symbol("signal_kyber_pre_key_record_new"));
    auto serialize_record = reinterpret_cast<SerializeRecord>(load_symbol("signal_kyber_pre_key_record_serialize"));

    identity.check(deserialize(&identity.private_key, &identity.public_key, bytes));
    identity.check(generate(&pair.value));
    identity.check(get_public(&public_key.value, {pair.value.raw}));
    public_bytes.check(serialize_public(&public_bytes.output, {public_key.value.raw}));
    signature.check(sign(&signature.output, {identity.private_key.raw},
      {public_bytes.output.base, public_bytes.output.length}));
    serialized.sensitive = true;
    serialized.check(new_record(&record.value, id, key_timestamp(), {pair.value.raw},
      {signature.output.base, signature.output.length}));
    serialized.check(serialize_record(&serialized.output, {record.value.raw}));
    return identity_bytes(env, serialized.output);
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value kyber_pre_key_info(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 2;
    napi_value args[2];
    if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok || argc != 2) {
      throw std::runtime_error("A Signal identity and Kyber pre-key are required");
    }
    const auto identity_input = read_key_bytes(env, args[0], 256);
    const auto record_input = read_key_bytes(env, args[1], 8192);
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity, public_bytes, signature;
    NativeKeyHandle<SignalMutPointerKyberPublicKey> public_key("signal_kyber_public_key_destroy");
    NativeKeyHandle<SignalMutPointerKyberPreKeyRecord> record("signal_kyber_pre_key_record_destroy");
    using Read = SignalFfiError *(*)(SignalMutPointerKyberPreKeyRecord *, SignalBorrowedBuffer);
    using GetPublic = SignalFfiError *(*)(SignalMutPointerKyberPublicKey *, SignalConstPointerKyberPreKeyRecord);
    using SerializePublic = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerKyberPublicKey);
    using GetSignature = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerKyberPreKeyRecord);
    using GetId = SignalFfiError *(*)(uint32_t *, SignalConstPointerKyberPreKeyRecord);

    auto deserialize = &read_identity_pair;
    auto read = reinterpret_cast<Read>(load_symbol("signal_kyber_pre_key_record_deserialize"));
    auto get_public = reinterpret_cast<GetPublic>(load_symbol("signal_kyber_pre_key_record_get_public_key"));
    auto serialize_public = reinterpret_cast<SerializePublic>(load_symbol("signal_kyber_public_key_serialize"));
    auto get_signature = reinterpret_cast<GetSignature>(load_symbol("signal_kyber_pre_key_record_get_signature"));
    auto get_id = reinterpret_cast<GetId>(load_symbol("signal_kyber_pre_key_record_get_id"));

    identity.check(deserialize(&identity.private_key, &identity.public_key, identity_input));
    identity.check(read(&record.value, record_input));
    identity.check(get_public(&public_key.value, {record.value.raw}));
    public_bytes.check(serialize_public(&public_bytes.output, {public_key.value.raw}));
    signature.check(get_signature(&signature.output, {record.value.raw}));
    uint32_t id = 0;
    identity.check(get_id(&id, {record.value.raw}));
    return verify_pre_key_info(env, identity, id, public_bytes.output, signature.output, 0);
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value generate_one_time_pre_key(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 1;
    napi_value argument;
    if (napi_get_cb_info(env, info, &argc, &argument, nullptr, nullptr) != napi_ok || argc != 1) {
      throw std::runtime_error("A one-time Signal pre-key ID is required");
    }
    const uint32_t id = read_pre_key_id(env, argument, 0);
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation pair, serialized;
    NativeKeyHandle<SignalMutPointerPreKeyRecord> record("signal_pre_key_record_destroy");
    using NewRecord = SignalFfiError *(*)(SignalMutPointerPreKeyRecord *, uint32_t,
      SignalConstPointerPublicKey, SignalConstPointerPrivateKey);
    using Serialize = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerPreKeyRecord);
    auto generate = reinterpret_cast<FnPrivateGenerate>(load_symbol("signal_privatekey_generate"));
    auto derive = reinterpret_cast<FnPrivatePublic>(load_symbol("signal_privatekey_get_public_key"));
    auto new_record = reinterpret_cast<NewRecord>(load_symbol("signal_pre_key_record_new"));
    auto serialize = reinterpret_cast<Serialize>(load_symbol("signal_pre_key_record_serialize"));
    pair.check(generate(&pair.private_key));
    pair.check(derive(&pair.public_key, {pair.private_key.raw}));
    serialized.sensitive = true;
    serialized.check(new_record(&record.value, id, {pair.public_key.raw}, {pair.private_key.raw}));
    serialized.check(serialize(&serialized.output, {record.value.raw}));
    return identity_bytes(env, serialized.output);
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value one_time_pre_key_info(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 1;
    napi_value argument;
    if (napi_get_cb_info(env, info, &argc, &argument, nullptr, nullptr) != napi_ok || argc != 1) {
      throw std::runtime_error("A one-time Signal pre-key record is required");
    }
    const auto bytes = read_key_bytes(env, argument, 256);
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation public_key;
    NativeKeyHandle<SignalMutPointerPreKeyRecord> record("signal_pre_key_record_destroy");
    using Read = SignalFfiError *(*)(SignalMutPointerPreKeyRecord *, SignalBorrowedBuffer);
    using ReadPublic = SignalFfiError *(*)(SignalMutPointerPublicKey *, SignalConstPointerPreKeyRecord);
    using ReadId = SignalFfiError *(*)(uint32_t *, SignalConstPointerPreKeyRecord);
    auto read = reinterpret_cast<Read>(load_symbol("signal_pre_key_record_deserialize"));
    auto read_public = reinterpret_cast<ReadPublic>(load_symbol("signal_pre_key_record_get_public_key"));
    auto read_id = reinterpret_cast<ReadId>(load_symbol("signal_pre_key_record_get_id"));
    auto serialize_public = reinterpret_cast<FnPublicSerialize>(load_symbol("signal_publickey_serialize"));
    public_key.check(read(&record.value, bytes));
    public_key.check(read_public(&public_key.public_key, {record.value.raw}));
    public_key.check(serialize_public(&public_key.output, {public_key.public_key.raw}));
    uint32_t id = 0;
    public_key.check(read_id(&id, {record.value.raw}));
    if (id >= 0xffffff) throw std::runtime_error("Invalid stored one-time Signal pre-key ID");

    napi_value result, id_value;
    if (napi_create_object(env, &result) != napi_ok || napi_create_uint32(env, id, &id_value) != napi_ok ||
        napi_set_named_property(env, result, "id", id_value) != napi_ok ||
        napi_set_named_property(env, result, "publicKey", identity_bytes(env, public_key.output)) != napi_ok) {
      throw std::runtime_error("Could not return the one-time Signal pre-key");
    }
    return result;
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value verify_remote_pre_key(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 3;
    napi_value args[3];
    if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok || argc != 3) {
      throw std::runtime_error("An identity, public pre-key and signature are required");
    }
    const auto identity_bytes_input = read_key_bytes(env, args[0], 33);
    const auto public_key = read_key_bytes(env, args[1], 1569);
    const auto signature = read_key_bytes(env, args[2], 64);
    if (identity_bytes_input.length != 33 || signature.length != 64 ||
        !((public_key.length == 33 && public_key.base[0] == 5) ||
          (public_key.length == 1569 && public_key.base[0] == 8))) {
      throw std::runtime_error("Invalid serialized Signal public key or signature");
    }
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity;
    auto read_public = reinterpret_cast<FnPublicDeserialize>(load_symbol("signal_publickey_deserialize"));
    auto verify = reinterpret_cast<FnVerify>(load_symbol("signal_publickey_verify"));
    identity.check(read_public(&identity.public_key, identity_bytes_input));
    bool valid = false;
    identity.check(verify(&valid, {identity.public_key.raw}, public_key, signature));
    napi_value result;
    if (napi_get_boolean(env, valid, &result) != napi_ok) throw std::runtime_error("Could not return verification result");
    return result;
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

// Callback layouts from the pinned libsignal 0.69.1 C header.
#ifndef LTB_LIBSIGNAL_MODERN
struct SignalMutPointerProtocolAddress { void *raw; };
struct SignalConstPointerProtocolAddress { const void *raw; };
struct SignalMutPointerPreKeyBundle { void *raw; };
struct SignalConstPointerPreKeyBundle { const void *raw; };
struct SignalMutPointerSessionRecord { void *raw; };
struct SignalConstPointerSessionRecord { const void *raw; };
struct SignalMutPointerCiphertextMessage { void *raw; };
struct SignalConstPointerCiphertextMessage { const void *raw; };
struct SignalMutPointerPreKeySignalMessage { void *raw; };
struct SignalConstPointerPreKeySignalMessage { const void *raw; };
struct SignalMutPointerSignalMessage { void *raw; };
struct SignalConstPointerSignalMessage { const void *raw; };

struct SignalSessionStore {
  void *ctx;
  int (*load)(void *, SignalMutPointerSessionRecord *, SignalConstPointerProtocolAddress);
  int (*store)(void *, SignalConstPointerProtocolAddress, SignalConstPointerSessionRecord);
};
struct SignalIdentityKeyStore {
  void *ctx;
  int (*key_pair)(void *, SignalMutPointerPrivateKey *);
  int (*registration_id)(void *, uint32_t *);
  int (*save)(void *, SignalConstPointerProtocolAddress, SignalConstPointerPublicKey);
  int (*get)(void *, SignalMutPointerPublicKey *, SignalConstPointerProtocolAddress);
  int (*trusted)(void *, SignalConstPointerProtocolAddress, SignalConstPointerPublicKey, unsigned int);
};
struct SignalConstPointerFfiSessionStoreStruct { const SignalSessionStore *raw; };
struct SignalConstPointerFfiIdentityKeyStoreStruct { const SignalIdentityKeyStore *raw; };
#endif

static SignalFfiError *compare_public_keys(int32_t *result, SignalConstPointerPublicKey lhs,
    SignalConstPointerPublicKey rhs) {
#ifdef LTB_LIBSIGNAL_MODERN
  bool equal = false;
  auto *error = reinterpret_cast<decltype(&signal_publickey_equals)>(load_symbol("signal_publickey_equals"))(
    &equal, lhs, rhs);
  *result = equal ? 0 : 1;
  return error;
#else
  using Compare = SignalFfiError *(*)(int32_t *, SignalConstPointerPublicKey, SignalConstPointerPublicKey);
  return reinterpret_cast<Compare>(load_symbol("signal_publickey_compare"))(result, lhs, rhs);
#endif
}

struct OutgoingSession {
  using Compare = SignalFfiError *(*)(int32_t *, SignalConstPointerPublicKey, SignalConstPointerPublicKey);
  using Serialize = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerSessionRecord);
  using Deserialize = SignalFfiError *(*)(SignalMutPointerSessionRecord *, SignalBorrowedBuffer);
  using ClonePublicKey = SignalFfiError *(*)(SignalMutPointerPublicKey *, SignalConstPointerPublicKey);
  IdentityOperation &identity;
  SignalConstPointerProtocolAddress address;
  SignalConstPointerPublicKey remote_identity;
  uint32_t local_registration;
  SignalBorrowedBuffer previous{nullptr, 0};
  unsigned int direction = 0;
  Compare compare = &compare_public_keys;
  Serialize serialize = reinterpret_cast<Serialize>(load_symbol("signal_session_record_serialize"));
  Deserialize deserialize = reinterpret_cast<Deserialize>(load_symbol("signal_session_record_deserialize"));
  ClonePublicKey clone_public = reinterpret_cast<ClonePublicKey>(load_symbol("signal_publickey_clone"));

  bool matches(SignalConstPointerProtocolAddress other) const {
#ifdef LTB_LIBSIGNAL_MODERN
    // Modern callbacks own a cloned address; pointer equality is invalid.
    SignalCStringPtr expected = nullptr, actual = nullptr;
    uint32_t expected_device = 0, actual_device = 0;
    auto name = reinterpret_cast<decltype(&signal_address_get_name)>(load_symbol("signal_address_get_name"));
    auto device = reinterpret_cast<decltype(&signal_address_get_device_id)>(load_symbol("signal_address_get_device_id"));
    auto release = reinterpret_cast<decltype(&signal_free_string)>(load_symbol("signal_free_string"));
    bool ok = true;
    for (auto *error : {name(&expected, address), name(&actual, other),
                       device(&expected_device, address), device(&actual_device, other)}) {
      if (error) { identity.free_error(error); ok = false; }
    }
    ok = ok && expected && actual && expected_device == actual_device &&
      strcmp(reinterpret_cast<const char *>(expected), reinterpret_cast<const char *>(actual)) == 0;
    if (expected) release(expected);
    if (actual) release(actual);
    return ok;
#else
    return other.raw == address.raw;
#endif
  }

  static int load(void *ctx, SignalMutPointerSessionRecord *result, SignalConstPointerProtocolAddress address) {
    auto &state = *static_cast<OutgoingSession *>(ctx);
    result->raw = nullptr;
    if (!state.matches(address)) return -1;
    if (state.previous.length) {
      if (auto *error = state.deserialize(result, state.previous)) {
        state.identity.free_error(error);
        return -1;
      }
    }
    return 0;
  }

  static int store(void *ctx, SignalConstPointerProtocolAddress address, SignalConstPointerSessionRecord record) {
    auto &state = *static_cast<OutgoingSession *>(ctx);
    if (!state.matches(address) || state.identity.output.base) return -1;
    if (auto *error = state.serialize(&state.identity.output, record)) {
      state.identity.free_error(error);
      return -1;
    }
    return 0;
  }

  static int key_pair(void *ctx, SignalMutPointerPrivateKey *key) {
    auto &state = *static_cast<OutgoingSession *>(ctx);
    // Ownership passes to libsignal for this invocation.
    key->raw = state.identity.private_key.raw;
    state.identity.private_key.raw = nullptr;
    return key->raw ? 0 : -1;
  }

  static int registration_id(void *ctx, uint32_t *id) {
    *id = static_cast<OutgoingSession *>(ctx)->local_registration;
    return 0;
  }

  static int trusted(void *ctx, SignalConstPointerProtocolAddress address, SignalConstPointerPublicKey key,
                     unsigned int direction) {
    auto &state = *static_cast<OutgoingSession *>(ctx);
    if (!state.matches(address) || direction != state.direction) return -1;
    int32_t comparison = 0;
    if (auto *error = state.compare(&comparison, state.remote_identity, key)) {
      state.identity.free_error(error);
      return -1;
    }
    return comparison == 0 ? 1 : 0;
  }

  static int save(void *ctx, SignalConstPointerProtocolAddress address, SignalConstPointerPublicKey key) {
    return trusted(ctx, address, key, static_cast<OutgoingSession *>(ctx)->direction) == 1 ? 0 : -1;
  }

  static int get(void *ctx, SignalMutPointerPublicKey *key, SignalConstPointerProtocolAddress address) {
    auto &state = *static_cast<OutgoingSession *>(ctx);
    key->raw = nullptr;
    if (!state.matches(address)) return -1;
    if (state.previous.length) {
      if (auto *error = state.clone_public(key, state.remote_identity)) {
        state.identity.free_error(error);
        return -1;
      }
    }
    return 0;
  }
};

#include "signal_modern_session_stores.h"

static napi_value field(napi_env env, napi_value object, const char *name) {
  napi_value result;
  if (napi_get_named_property(env, object, name, &result) != napi_ok) {
    throw std::runtime_error("Invalid Signal session bundle field");
  }
  return result;
}

static std::string service_identifier(napi_env env, napi_value input, const char *name = "destination") {
  char identifier[41];
  size_t length = 0;
  auto destination = field(env, input, name);
  if (napi_get_value_string_utf8(env, destination, nullptr, 0, &length) != napi_ok ||
      (length != 36 && length != 40) ||
      napi_get_value_string_utf8(env, destination, identifier, sizeof(identifier), &length) != napi_ok ||
      strlen(identifier) != length) {
    throw std::runtime_error("Invalid Signal service identifier");
  }
  return {identifier, length};
}

struct LocalProtocolAddress {
#ifdef LTB_LIBSIGNAL_MODERN
  NativeKeyHandle<SignalMutPointerProtocolAddress> owned{"signal_address_destroy"};
  LocalProtocolAddress(napi_env env, napi_value input, const IdentityOperation &operation) {
    const auto identifier = service_identifier(env, input, "localDestination");
    const auto device = read_pre_key_id(env, field(env, input, "localDeviceId"));
    if (device > 127) throw std::runtime_error("Invalid local Signal device");
    operation.check(reinterpret_cast<decltype(&signal_address_new)>(load_symbol("signal_address_new"))(
      &owned.value, reinterpret_cast<const int8_t *>(identifier.c_str()), device));
  }
  SignalConstPointerProtocolAddress get() const { return {owned.value.raw}; }
#else
  LocalProtocolAddress(napi_env, napi_value, const IdentityOperation &) {}
#endif
};

#ifdef LTB_LIBSIGNAL_MODERN
#define LTB_LOCAL_ARGUMENT , local_address.get()
#else
#define LTB_LOCAL_ARGUMENT
#endif

static napi_value establish_outgoing_session(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 2;
    napi_value args[2];
    if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok || argc != 2) {
      throw std::runtime_error("A local identity and Signal session bundle are required");
    }
    const auto identity_bytes_input = read_key_bytes(env, args[0], 256);
    const auto input = args[1];
    const auto service_id = service_identifier(env, input);
    const auto local_id = read_pre_key_id(env, field(env, input, "localRegistrationId"));
    const auto remote_id = read_pre_key_id(env, field(env, input, "remoteRegistrationId"));
    const auto device = read_pre_key_id(env, field(env, input, "deviceId"));
    if (local_id > 16384 || remote_id > 16384 || device > 127) {
      throw std::runtime_error("Invalid Signal session registration or device");
    }
    const auto remote_identity_bytes = read_key_bytes(env, field(env, input, "remoteIdentity"), 33);
    const auto signed_public = read_key_bytes(env, field(env, input, "signedKey"), 33);
    const auto signed_signature = read_key_bytes(env, field(env, input, "signedSignature"), 64);
    const auto kyber_public = read_key_bytes(env, field(env, input, "kyberKey"), 1569);
    const auto kyber_signature = read_key_bytes(env, field(env, input, "kyberSignature"), 64);
    const auto signed_id = read_pre_key_id(env, field(env, input, "signedKeyId"), 0, REGISTRATION_PRE_KEY_ID_LIMIT);
    const auto kyber_id = read_pre_key_id(env, field(env, input, "kyberKeyId"), 0, REGISTRATION_PRE_KEY_ID_LIMIT);
    napi_value one_time_argument = field(env, input, "oneTimeKeyId");
    napi_valuetype one_time_type;
    if (napi_typeof(env, one_time_argument, &one_time_type) != napi_ok) {
      throw std::runtime_error("Invalid Signal one-time pre-key identifier");
    }
    // The pinned C FFI encodes Option<u32>::None as UINT32_MAX. Zero is a valid key ID.
    const auto one_time_id = one_time_type == napi_undefined ? UINT32_MAX : read_pre_key_id(env, one_time_argument, 0);

    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity;
    identity.sensitive = true;
    NativeKeyHandle<SignalMutPointerPublicKey> remote_identity("signal_publickey_destroy");
    NativeKeyHandle<SignalMutPointerPublicKey> signed_key("signal_publickey_destroy");
    NativeKeyHandle<SignalMutPointerPublicKey> one_time("signal_publickey_destroy");
    NativeKeyHandle<SignalMutPointerKyberPublicKey> kyber("signal_kyber_public_key_destroy");
    NativeKeyHandle<SignalMutPointerProtocolAddress> address("signal_address_destroy");
    NativeKeyHandle<SignalMutPointerPreKeyBundle> bundle("signal_pre_key_bundle_destroy");
    auto read_identity = &read_identity_pair;
    auto read_public = reinterpret_cast<FnPublicDeserialize>(load_symbol("signal_publickey_deserialize"));
    using ReadKyber = SignalFfiError *(*)(SignalMutPointerKyberPublicKey *, SignalBorrowedBuffer);
    using Address = SignalFfiError *(*)(SignalMutPointerProtocolAddress *, const char *, uint32_t);
    using Bundle = SignalFfiError *(*)(SignalMutPointerPreKeyBundle *, uint32_t, uint32_t, uint32_t,
      SignalConstPointerPublicKey, uint32_t, SignalConstPointerPublicKey, SignalBorrowedBuffer,
      SignalConstPointerPublicKey, uint32_t, SignalConstPointerKyberPublicKey, SignalBorrowedBuffer);
#ifdef LTB_LIBSIGNAL_MODERN
    using Process = decltype(&signal_process_prekey_bundle);
#else
    using Process = SignalFfiError *(*)(SignalConstPointerPreKeyBundle, SignalConstPointerProtocolAddress,
      SignalConstPointerFfiSessionStoreStruct, SignalConstPointerFfiIdentityKeyStoreStruct, uint64_t);
#endif
    identity.check(read_identity(&identity.private_key, &identity.public_key, identity_bytes_input));
    identity.check(read_public(&remote_identity.value, remote_identity_bytes));
    identity.check(read_public(&signed_key.value, signed_public));
    if (one_time_id != UINT32_MAX) {
      identity.check(read_public(&one_time.value, read_key_bytes(env, field(env, input, "oneTimeKey"), 33)));
    }
    identity.check(reinterpret_cast<ReadKyber>(load_symbol("signal_kyber_public_key_deserialize"))(&kyber.value, kyber_public));
    identity.check(reinterpret_cast<Address>(load_symbol("signal_address_new"))(&address.value, service_id.c_str(), device));
    identity.check(reinterpret_cast<Bundle>(load_symbol("signal_pre_key_bundle_new"))(&bundle.value,
      remote_id, device, one_time_id, {one_time.value.raw}, signed_id, {signed_key.value.raw}, signed_signature,
      {remote_identity.value.raw}, kyber_id, {kyber.value.raw}, kyber_signature));

    OutgoingSession state{identity, {address.value.raw}, {remote_identity.value.raw}, local_id};
    const auto sessions = make_session_store(state);
    const auto identities = make_identity_store(state);
    const LocalProtocolAddress local_address(env, input, identity);
    identity.check(reinterpret_cast<Process>(load_symbol("signal_process_prekey_bundle"))(
      {bundle.value.raw}, state.address LTB_LOCAL_ARGUMENT, {&sessions}, {&identities}, key_timestamp()));
    if (!identity.output.base || !identity.output.length) throw std::runtime_error("Signal did not create a session");
    return identity_bytes(env, identity.output);
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value encrypt_outgoing_message(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 3;
    napi_value args[3];
    if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok || argc != 3) {
      throw std::runtime_error("A local identity, stored session, and message are required");
    }
    const auto identity_bytes_input = read_key_bytes(env, args[0], 256);
    const auto session_bytes = read_key_bytes(env, field(env, args[1], "record"), 1024 * 1024);
    const auto remote_identity_bytes = read_key_bytes(env, field(env, args[1], "remoteIdentity"), 33);
    const auto plaintext = read_key_bytes(env, args[2], 256 * 1024);
    const auto service_id = service_identifier(env, args[1]);
    const auto local_id = read_pre_key_id(env, field(env, args[1], "localRegistrationId"));
    const auto device = read_pre_key_id(env, field(env, args[1], "deviceId"));
    if (local_id > 16384 || device > 127) throw std::runtime_error("Invalid Signal sender session address");

    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity;
    identity.sensitive = true;
    IdentityOperation message;
    NativeKeyHandle<SignalMutPointerPublicKey> remote_identity("signal_publickey_destroy");
    NativeKeyHandle<SignalMutPointerProtocolAddress> address("signal_address_destroy");
    NativeKeyHandle<SignalMutPointerCiphertextMessage> ciphertext("signal_ciphertext_message_destroy");
    using Address = SignalFfiError *(*)(SignalMutPointerProtocolAddress *, const char *, uint32_t);
#ifdef LTB_LIBSIGNAL_MODERN
    using Encrypt = decltype(&signal_encrypt_message);
#else
    using Encrypt = SignalFfiError *(*)(SignalMutPointerCiphertextMessage *, SignalBorrowedBuffer,
      SignalConstPointerProtocolAddress, SignalConstPointerFfiSessionStoreStruct, SignalConstPointerFfiIdentityKeyStoreStruct, uint64_t);
#endif
    using CipherType = SignalFfiError *(*)(uint8_t *, SignalConstPointerCiphertextMessage);
    using Serialize = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerCiphertextMessage);
    auto read_identity = &read_identity_pair;
    auto read_public = reinterpret_cast<FnPublicDeserialize>(load_symbol("signal_publickey_deserialize"));
    identity.check(read_identity(&identity.private_key, &identity.public_key, identity_bytes_input));
    identity.check(read_public(&remote_identity.value, remote_identity_bytes));
    identity.check(reinterpret_cast<Address>(load_symbol("signal_address_new"))(&address.value, service_id.c_str(), device));

    OutgoingSession state{identity, {address.value.raw}, {remote_identity.value.raw}, local_id, session_bytes};
    const auto sessions = make_session_store(state);
    const auto identities = make_identity_store(state);
    const LocalProtocolAddress local_address(env, args[1], identity);
    identity.check(reinterpret_cast<Encrypt>(load_symbol("signal_encrypt_message"))(
      &ciphertext.value, plaintext, state.address LTB_LOCAL_ARGUMENT, {&sessions}, {&identities}, key_timestamp()));
    uint8_t type = 0;
    identity.check(reinterpret_cast<CipherType>(load_symbol("signal_ciphertext_message_type"))(&type, {ciphertext.value.raw}));
    identity.check(reinterpret_cast<Serialize>(load_symbol("signal_ciphertext_message_serialize"))(&message.output, {ciphertext.value.raw}));
    if (!identity.output.length || !message.output.length) throw std::runtime_error("Signal encryption returned an incomplete result");
    napi_value result, type_value;
    if (napi_create_object(env, &result) != napi_ok || napi_create_uint32(env, type, &type_value) != napi_ok ||
        napi_set_named_property(env, result, "type", type_value) != napi_ok ||
        napi_set_named_property(env, result, "ciphertext", identity_bytes(env, message.output)) != napi_ok ||
        napi_set_named_property(env, result, "record", identity_bytes(env, identity.output)) != napi_ok) {
      throw std::runtime_error("Could not return Signal encrypted message and updated session");
    }
    return result;
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

#ifndef LTB_LIBSIGNAL_MODERN
struct SignalPreKeyStore {
  void *ctx;
  int (*load)(void *, SignalMutPointerPreKeyRecord *, uint32_t);
  int (*store)(void *, uint32_t, SignalConstPointerPreKeyRecord);
  int (*remove)(void *, uint32_t);
};
struct SignalSignedPreKeyStore {
  void *ctx;
  int (*load)(void *, SignalMutPointerSignedPreKeyRecord *, uint32_t);
  int (*store)(void *, uint32_t, SignalConstPointerSignedPreKeyRecord);
};
struct SignalKyberPreKeyStore {
  void *ctx;
  int (*load)(void *, SignalMutPointerKyberPreKeyRecord *, uint32_t);
  int (*store)(void *, uint32_t, SignalConstPointerKyberPreKeyRecord);
  int (*mark_used)(void *, uint32_t);
};
struct SignalConstPointerFfiPreKeyStoreStruct { const SignalPreKeyStore *raw; };
struct SignalConstPointerFfiSignedPreKeyStoreStruct { const SignalSignedPreKeyStore *raw; };
struct SignalConstPointerFfiKyberPreKeyStoreStruct { const SignalKyberPreKeyStore *raw; };
#endif

template<typename Mutable, typename Const>
struct PrivatePreKeyReader {
  using Deserialize = SignalFfiError *(*)(Mutable *, SignalBorrowedBuffer);
  using GetId = SignalFfiError *(*)(uint32_t *, Const);
  using Destroy = SignalFfiError *(*)(Mutable);
  Deserialize deserialize;
  GetId get_id;
  Destroy destroy;
  FnErrorFree free_error = reinterpret_cast<FnErrorFree>(load_symbol("signal_error_free"));

  PrivatePreKeyReader(const char *decode, const char *id, const char *release)
      : deserialize(reinterpret_cast<Deserialize>(load_symbol(decode))), get_id(reinterpret_cast<GetId>(load_symbol(id))),
        destroy(reinterpret_cast<Destroy>(load_symbol(release))) {}

  int read(Mutable *result, SignalBorrowedBuffer bytes, uint32_t expected) const {
    if (auto *error = deserialize(result, bytes)) {
      free_error(error);
      return -1;
    }
    uint32_t id = 0;
    auto *error = get_id(&id, {result->raw});
    if (!error && id == expected) return 1;
    if (error) free_error(error);
    if (auto *release_error = destroy(*result)) free_error(release_error);
    result->raw = nullptr;
    return error ? -1 : 0;
  }

  int read_batch(Mutable *result, SignalBorrowedBuffer bytes, uint32_t expected) const {
    for (size_t offset = 0; offset < bytes.length;) {
      if (bytes.length - offset < 2) return -1;
      const size_t length = (static_cast<size_t>(bytes.base[offset]) << 8) | bytes.base[offset + 1];
      offset += 2;
      if (!length || length > bytes.length - offset) return -1;
      const int status = read(result, {bytes.base + offset, length}, expected);
      if (status != 0) return status;
      offset += length;
    }
    return 0;
  }
};

struct InboundPreKeys {
  SignalBorrowedBuffer ec;
  SignalBorrowedBuffer signed_key;
  SignalBorrowedBuffer kyber;
  SignalBorrowedBuffer last_resort;
  std::unordered_set<uint32_t> used_ec;
  std::unordered_set<uint32_t> used_kyber;
  uint32_t consumed_ec = UINT32_MAX;
  uint32_t consumed_kyber = UINT32_MAX;
  uint32_t selected_kyber = UINT32_MAX;
  bool selected_last_resort = false;
  uint32_t used_signed_id = UINT32_MAX;
  std::vector<uint8_t> used_base_key;
  std::unordered_set<std::string> used_last_resort;
  std::string consumed_last_resort;
  PrivatePreKeyReader<SignalMutPointerPreKeyRecord, SignalConstPointerPreKeyRecord> ec_reader{
    "signal_pre_key_record_deserialize", "signal_pre_key_record_get_id", "signal_pre_key_record_destroy"};
  PrivatePreKeyReader<SignalMutPointerSignedPreKeyRecord, SignalConstPointerSignedPreKeyRecord> signed_reader{
    "signal_signed_pre_key_record_deserialize", "signal_signed_pre_key_record_get_id", "signal_signed_pre_key_record_destroy"};
  PrivatePreKeyReader<SignalMutPointerKyberPreKeyRecord, SignalConstPointerKyberPreKeyRecord> kyber_reader{
    "signal_kyber_pre_key_record_deserialize", "signal_kyber_pre_key_record_get_id", "signal_kyber_pre_key_record_destroy"};

  static int load_ec(void *ctx, SignalMutPointerPreKeyRecord *out, uint32_t id) {
    auto &keys = *static_cast<InboundPreKeys *>(ctx);
    if (keys.used_ec.count(id)) return -1;
    return keys.ec_reader.read_batch(out, keys.ec, id) == 1 ? 0 : -1;
  }
  static int load_signed(void *ctx, SignalMutPointerSignedPreKeyRecord *out, uint32_t id) {
    auto &keys = *static_cast<InboundPreKeys *>(ctx);
    return keys.signed_reader.read(out, keys.signed_key, id) == 1 ? 0 : -1;
  }
  static int load_kyber(void *ctx, SignalMutPointerKyberPreKeyRecord *out, uint32_t id) {
    auto &keys = *static_cast<InboundPreKeys *>(ctx);
    const auto last_resort = keys.kyber_reader.read(out, keys.last_resort, id);
    if (last_resort < 0) return -1;
    keys.selected_last_resort = last_resort == 1;
    if (!keys.selected_last_resort &&
        (keys.used_kyber.count(id) || keys.kyber_reader.read_batch(out, keys.kyber, id) != 1)) return -1;
    keys.selected_kyber = id;
    return 0;
  }
  static int remove_ec(void *ctx, uint32_t id) {
    static_cast<InboundPreKeys *>(ctx)->consumed_ec = id;
    return 0;
  }
  static int mark_kyber_used(void *ctx, uint32_t id) {
    auto &keys = *static_cast<InboundPreKeys *>(ctx);
    if (keys.selected_kyber != id) return -1;
    if (!keys.selected_last_resort) keys.consumed_kyber = id;
    return 0;
  }
  int record_kyber_use(uint32_t id, uint32_t signed_id, SignalBorrowedBuffer base) {
    if (selected_kyber != id || base.length != 33 || base.base[0] != 5) return -1;
    if (selected_last_resort) {
      std::string token = std::to_string(id) + ":" + std::to_string(signed_id) + ":";
      const char digits[] = "0123456789abcdef";
      for (size_t index = 0; index < base.length; index++) {
        token += digits[base.base[index] >> 4]; token += digits[base.base[index] & 15];
      }
      if (used_last_resort.count(token)) return -1;
      consumed_last_resort = token;
    }
    used_signed_id = signed_id;
    used_base_key.assign(base.base, base.base + base.length);
    return mark_kyber_used(this, id);
  }
};

#include "signal_modern_prekey_stores.h"

static SignalBorrowedBuffer optional_session_material(napi_env env, napi_value input, const char *name, size_t maximum) {
  napi_value value = field(env, input, name);
  napi_valuetype type;
  if (napi_typeof(env, value, &type) != napi_ok) throw std::runtime_error("Invalid Signal receive state");
  return type == napi_undefined ? SignalBorrowedBuffer{nullptr, 0} : read_key_bytes(env, value, maximum);
}

static std::unordered_set<uint32_t> consumed_ids(napi_env env, napi_value value) {
  uint32_t length = 0;
  if (napi_get_array_length(env, value, &length) != napi_ok || length > 4096) {
    throw std::runtime_error("Invalid Signal consumed pre-key identifiers");
  }
  std::unordered_set<uint32_t> identifiers;
  for (uint32_t index = 0; index < length; index++) {
    napi_value item;
    if (napi_get_element(env, value, index, &item) != napi_ok) throw std::runtime_error("Invalid Signal pre-key identifier");
    identifiers.insert(read_pre_key_id(env, item, 0));
  }
  return identifiers;
}

static std::unordered_set<std::string> last_resort_uses(napi_env env, napi_value input) {
  std::unordered_set<std::string> result;
#ifdef LTB_LIBSIGNAL_MODERN
  auto value = field(env, input, "usedLastResort");
  napi_valuetype type;
  if (napi_typeof(env, value, &type) != napi_ok) throw std::runtime_error("Invalid last-resort state");
  if (type == napi_undefined) return result;
  uint32_t length = 0;
  if (napi_get_array_length(env, value, &length) != napi_ok || length > 65536)
    throw std::runtime_error("Invalid last-resort use history");
  for (uint32_t index = 0; index < length; index++) {
    napi_value item;
    char text[96]; size_t size = 0;
    if (napi_get_element(env, value, index, &item) != napi_ok ||
        napi_get_value_string_utf8(env, item, nullptr, 0, &size) != napi_ok || size < 70 || size >= sizeof(text) ||
        napi_get_value_string_utf8(env, item, text, sizeof(text), &size) != napi_ok || strlen(text) != size)
      throw std::runtime_error("Invalid last-resort use record");
    result.emplace(text, size);
  }
#endif
  return result;
}

static napi_value decrypt_incoming_message(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 3;
    napi_value args[3];
    if (napi_get_cb_info(env, info, &argc, args, nullptr, nullptr) != napi_ok || argc != 3) {
      throw std::runtime_error("A local identity, receive state and encrypted message are required");
    }
    const auto local_secret = read_key_bytes(env, args[0], 256);
    const auto input = args[1];
    const auto ciphertext = read_key_bytes(env, args[2], 256 * 1024);
    const auto prior = optional_session_material(env, input, "record", 1024 * 1024);
    const auto expected = optional_session_material(env, input, "remoteIdentity", 33);
    const auto service_id = service_identifier(env, input);
    const auto registration = read_pre_key_id(env, field(env, input, "localRegistrationId"));
    const auto device = read_pre_key_id(env, field(env, input, "deviceId"));
    const auto type = read_pre_key_id(env, field(env, input, "type"));
    if (registration > 16384 || device > 127 || (type != 1 && type != 3) ||
        (type == 1 && (!prior.length || !expected.length))) {
      throw std::runtime_error("Invalid Signal receive address or message type");
    }

    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation identity;
    identity.sensitive = true;
    IdentityOperation plaintext;
    plaintext.sensitive = true;
    IdentityOperation public_output;
    NativeKeyHandle<SignalMutPointerProtocolAddress> address("signal_address_destroy");
    NativeKeyHandle<SignalMutPointerPreKeySignalMessage> initial("signal_pre_key_signal_message_destroy");
    NativeKeyHandle<SignalMutPointerSignalMessage> continuation("signal_message_destroy");
    NativeKeyHandle<SignalMutPointerPublicKey> remote("signal_publickey_destroy");
    NativeKeyHandle<SignalMutPointerPublicKey> trusted("signal_publickey_destroy");
    using Address = SignalFfiError *(*)(SignalMutPointerProtocolAddress *, const char *, uint32_t);
    using ReadPreKeyMessage = SignalFfiError *(*)(SignalMutPointerPreKeySignalMessage *, SignalBorrowedBuffer);
    using ReadMessage = SignalFfiError *(*)(SignalMutPointerSignalMessage *, SignalBorrowedBuffer);
    using ReadIdentity = SignalFfiError *(*)(SignalMutPointerPublicKey *, SignalConstPointerPreKeySignalMessage);
#ifdef LTB_LIBSIGNAL_MODERN
    using Decrypt = decltype(&signal_decrypt_message);
    using DecryptInitial = decltype(&signal_decrypt_pre_key_message);
#else
    using Decrypt = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerSignalMessage, SignalConstPointerProtocolAddress,
      SignalConstPointerFfiSessionStoreStruct, SignalConstPointerFfiIdentityKeyStoreStruct);
    using DecryptInitial = SignalFfiError *(*)(SignalOwnedBuffer *, SignalConstPointerPreKeySignalMessage,
      SignalConstPointerProtocolAddress, SignalConstPointerFfiSessionStoreStruct, SignalConstPointerFfiIdentityKeyStoreStruct,
      SignalConstPointerFfiPreKeyStoreStruct, SignalConstPointerFfiSignedPreKeyStoreStruct, SignalConstPointerFfiKyberPreKeyStoreStruct);
#endif
    auto load_identity = &read_identity_pair;
    auto load_public = reinterpret_cast<FnPublicDeserialize>(load_symbol("signal_publickey_deserialize"));
    identity.check(load_identity(&identity.private_key, &identity.public_key, local_secret));
    identity.check(reinterpret_cast<Address>(load_symbol("signal_address_new"))(&address.value, service_id.c_str(), device));
    if (type == 3) {
      identity.check(reinterpret_cast<ReadPreKeyMessage>(load_symbol("signal_pre_key_signal_message_deserialize"))(&initial.value, ciphertext));
      identity.check(reinterpret_cast<ReadIdentity>(load_symbol("signal_pre_key_signal_message_get_identity_key"))(&remote.value, {initial.value.raw}));
    } else {
      identity.check(reinterpret_cast<ReadMessage>(load_symbol("signal_message_deserialize"))(&continuation.value, ciphertext));
      identity.check(load_public(&remote.value, expected));
    }
    OutgoingSession state{identity, {address.value.raw}, {remote.value.raw}, registration, prior, 1};
    if (expected.length) {
      identity.check(load_public(&trusted.value, expected));
      if (OutgoingSession::trusted(&state, state.address, {trusted.value.raw}, 1) != 1) {
        throw std::runtime_error("Signal sender identity changed");
      }
    }
    const auto sessions = make_session_store(state);
    const auto identities = make_identity_store(state);
    const LocalProtocolAddress local_address(env, input, identity);
    uint32_t consumed_ec = UINT32_MAX, consumed_kyber = UINT32_MAX;
    std::string consumed_last_resort;
    if (type == 3) {
      InboundPreKeys keys{
        optional_session_material(env, input, "ecBatch", 1024 * 1024),
        read_key_bytes(env, field(env, input, "signedKey"), 8192),
        optional_session_material(env, input, "kyberBatch", 8 * 1024 * 1024),
        read_key_bytes(env, field(env, input, "lastResortKey"), 8192),
        consumed_ids(env, field(env, input, "usedEc")), consumed_ids(env, field(env, input, "usedKyber"))
      };
      keys.used_last_resort = last_resort_uses(env, input);
      const auto ec = make_prekey_store(keys);
      const auto signed_keys = make_signed_prekey_store(keys);
      const auto kyber = make_kyber_prekey_store(keys);
      identity.check(reinterpret_cast<DecryptInitial>(load_symbol("signal_decrypt_pre_key_message"))(
        &plaintext.output, {initial.value.raw}, state.address LTB_LOCAL_ARGUMENT, {&sessions}, {&identities}, {&ec}, {&signed_keys}, {&kyber}));
      consumed_ec = keys.consumed_ec;
      consumed_kyber = keys.consumed_kyber;
      consumed_last_resort = keys.consumed_last_resort;
    } else {
      identity.check(reinterpret_cast<Decrypt>(load_symbol("signal_decrypt_message"))(
        &plaintext.output, {continuation.value.raw}, state.address LTB_LOCAL_ARGUMENT, {&sessions}, {&identities}));
    }
    if (!identity.output.length || !plaintext.output.length) throw std::runtime_error("Signal decryption returned incomplete state");
    auto serialize_public = reinterpret_cast<FnPublicSerialize>(load_symbol("signal_publickey_serialize"));
    public_output.check(serialize_public(&public_output.output, {remote.value.raw}));
    napi_value result, ec_id, kyber_id, last_resort_use;
    if (napi_create_object(env, &result) != napi_ok || napi_create_uint32(env, consumed_ec, &ec_id) != napi_ok ||
        napi_create_uint32(env, consumed_kyber, &kyber_id) != napi_ok ||
        napi_create_string_utf8(env, consumed_last_resort.c_str(), consumed_last_resort.size(), &last_resort_use) != napi_ok ||
        napi_set_named_property(env, result, "consumedEc", ec_id) != napi_ok ||
        napi_set_named_property(env, result, "consumedKyber", kyber_id) != napi_ok ||
        napi_set_named_property(env, result, "consumedLastResort", last_resort_use) != napi_ok ||
        napi_set_named_property(env, result, "record", identity_bytes(env, identity.output)) != napi_ok ||
        napi_set_named_property(env, result, "remoteIdentity", identity_bytes(env, public_output.output)) != napi_ok ||
        napi_set_named_property(env, result, "plaintext", identity_bytes(env, plaintext.output)) != napi_ok) {
      throw std::runtime_error("Could not return authenticated Signal message and receive state");
    }
    return result;
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value session_registration_id(napi_env env, napi_callback_info info) {
  try {
    size_t argc = 1;
    napi_value input;
    if (napi_get_cb_info(env, info, &argc, &input, nullptr, nullptr) != napi_ok || argc != 1) {
      throw std::runtime_error("A Signal session record is required");
    }
    const auto bytes = read_key_bytes(env, input, 1024 * 1024);
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation operation;
    NativeKeyHandle<SignalMutPointerSessionRecord> record("signal_session_record_destroy");
    using Deserialize = SignalFfiError *(*)(SignalMutPointerSessionRecord *, SignalBorrowedBuffer);
    using RegistrationId = SignalFfiError *(*)(uint32_t *, SignalConstPointerSessionRecord);
    using Usable = SignalFfiError *(*)(bool *, SignalConstPointerSessionRecord, uint64_t);
    operation.check(reinterpret_cast<Deserialize>(load_symbol("signal_session_record_deserialize"))(&record.value, bytes));
    bool usable = false;
    operation.check(reinterpret_cast<Usable>(load_symbol("signal_session_record_has_usable_sender_chain"))(
      &usable, {record.value.raw}, key_timestamp()));
    if (!usable) throw std::runtime_error("Signal session has no usable sender chain");
    uint32_t id = 0;
    operation.check(reinterpret_cast<RegistrationId>(load_symbol("signal_session_record_get_remote_registration_id"))(
      &id, {record.value.raw}));
    napi_value result;
    if (napi_create_uint32(env, id, &result) != napi_ok) throw std::runtime_error("Could not read Signal registration ID");
    return result;
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

#include "message_backup_keys.h"
#include "message_backup_validator.h"
#include "message_backup_sizing.h"
#include "profile_key_metadata.h"
#include "sender_certificate_metadata.h"
#include "audio_waveform_napi.h"
static napi_value init(napi_env env, napi_value exports) {
  napi_property_descriptor methods[] = {
    {"messageBackupFlushInterval", nullptr, message_backup_flush_interval, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"deriveProfileAccessKey", nullptr, derive_profile_access_key, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"senderCertificateExpiration", nullptr, sender_certificate_expiration, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"deriveProfileKeyMetadata", nullptr, derive_profile_key_metadata, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"messageBackupPaddingSize", nullptr, message_backup_padding_size, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"probe", nullptr, probe, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"generateIdentity", nullptr, generate_identity, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"identityPublicKey", nullptr, identity_public_key, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"generateSignedPreKey", nullptr, generate_signed_pre_key, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"signedPreKeyInfo", nullptr, signed_pre_key_info, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"generateKyberPreKey", nullptr, generate_kyber_pre_key, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"kyberPreKeyInfo", nullptr, kyber_pre_key_info, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"generateOneTimePreKey", nullptr, generate_one_time_pre_key, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"oneTimePreKeyInfo", nullptr, one_time_pre_key_info, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"verifyRemotePreKey", nullptr, verify_remote_pre_key, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"establishOutgoingSession", nullptr, establish_outgoing_session, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"encryptOutgoingMessage", nullptr, encrypt_outgoing_message, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"decryptIncomingMessage", nullptr, decrypt_incoming_message, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"sessionRegistrationId", nullptr, session_registration_id, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"deriveMessageBackupKeys", nullptr, derive_message_backup_keys, nullptr, nullptr, nullptr, napi_default, nullptr},
    {"validateMessageBackup", nullptr, validate_message_backup, nullptr, nullptr, nullptr, napi_default, nullptr},
  };
  napi_property_descriptor audioMethod = {"decodeAudioWaveform", nullptr, decode_audio_waveform, nullptr, nullptr, nullptr, napi_default, nullptr};
  napi_define_properties(env, exports, 1, &audioMethod);
  napi_define_properties(env, exports, sizeof(methods) / sizeof(methods[0]), methods);
  return exports;
}

static napi_module module = {1, 0, nullptr, init, "signalprobe", nullptr, {0}};
__attribute__((constructor)) static void register_module() { napi_module_register(&module); }
