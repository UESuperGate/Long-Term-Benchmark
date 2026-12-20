#pragma once
#include <unistd.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <cerrno>
#include <climits>
#include <memory>

#ifndef LTB_LIBSIGNAL_MODERN
struct SignalMutPointerMessageBackupValidationOutcome { void *raw; };
struct SignalConstPointerMessageBackupValidationOutcome { const void *raw; };
struct LegacyBackupInputStream {
  void *ctx;
  int32_t (*read)(void *, uint8_t *, size_t, size_t *);
  int32_t (*skip)(void *, uint64_t);
};
struct SignalConstPointerFfiInputStreamStruct { const LegacyBackupInputStream *raw; };
#endif

struct BackupInputState {
  int descriptor;
  uint64_t length;
  uint64_t position = 0;

  int32_t read(uint8_t *buffer, size_t size, size_t *read) noexcept {
    *read = 0;
    const uint64_t remaining = length - position;
    const size_t wanted = static_cast<size_t>(std::min<uint64_t>(remaining, std::min<size_t>(size, 1024 * 1024)));
    if (wanted == 0) return 0;
    ssize_t count;
    do { count = pread(descriptor, buffer, wanted, static_cast<off_t>(position)); } while (count < 0 && errno == EINTR);
    if (count <= 0) return -1; // Unexpected EOF inside the originally bound file.
    position += static_cast<uint64_t>(count);
    *read = static_cast<size_t>(count);
    return 0;
  }

  int32_t skip(uint64_t amount) noexcept {
    if (amount > length - position) return -1;
    position += amount;
    return 0;
  }
};

#ifdef LTB_LIBSIGNAL_MODERN
static SignalFfiSyncInputStreamStruct make_backup_input(BackupInputState &state) {
  return {&state,
    [](void *ctx, size_t *read, SignalBorrowedMutableBuffer buffer) -> int32_t {
      return static_cast<BackupInputState *>(ctx)->read(buffer.base, buffer.length, read);
    },
    [](void *ctx, uint64_t amount) -> int32_t { return static_cast<BackupInputState *>(ctx)->skip(amount); },
    [](void *) { /* Synchronous Rust wrapper; the enclosing worker owns state. */ }};
}
#else
static LegacyBackupInputStream make_backup_input(BackupInputState &state) {
  return {&state,
    [](void *ctx, uint8_t *buffer, size_t size, size_t *read) -> int32_t {
      return static_cast<BackupInputState *>(ctx)->read(buffer, size, read);
    },
    [](void *ctx, uint64_t amount) -> int32_t { return static_cast<BackupInputState *>(ctx)->skip(amount); }};
}
#endif

struct BackupValidationWork {
  napi_async_work work = nullptr;
  napi_deferred deferred = nullptr;
  int descriptor = -1;
  uint64_t length = 0;
  uint8_t purpose = 0;
  BackupKeyMaterial material;
  bool valid = false;
  bool failed = false;
  ~BackupValidationWork() { if (descriptor >= 0) close(descriptor); }
};

static void execute_backup_validation(napi_env, void *context) {
  auto &job = *static_cast<BackupValidationWork *>(context);
  try {
    // The library was opened under the short initialization mutex before
    // queuing. File I/O and Rust validation never hold the session mutex.
    IdentityOperation operation;
    NativeKeyHandle<SignalMutPointerMessageBackupKey> key("signal_message_backup_key_destroy");
    initialize_message_backup_key(job.material, key);
    NativeKeyHandle<SignalMutPointerMessageBackupValidationOutcome> outcome("signal_message_backup_validation_outcome_destroy");
    BackupInputState first{job.descriptor, job.length}, second{job.descriptor, job.length};
    auto first_stream = make_backup_input(first), second_stream = make_backup_input(second);
#ifdef LTB_LIBSIGNAL_MODERN
    using Validate = decltype(&signal_message_backup_validator_validate);
#else
    using Validate = SignalFfiError *(*)(SignalMutPointerMessageBackupValidationOutcome *, SignalConstPointerMessageBackupKey,
      SignalConstPointerFfiInputStreamStruct, SignalConstPointerFfiInputStreamStruct, uint64_t, uint8_t);
#endif
    operation.check(reinterpret_cast<Validate>(load_symbol("signal_message_backup_validator_validate"))(
      &outcome.value, {key.value.raw}, {&first_stream}, {&second_stream}, job.length, job.purpose));
    if (!outcome.value.raw) throw std::runtime_error("No backup validation outcome");
#ifdef LTB_LIBSIGNAL_MODERN
    SignalCStringPtr message = nullptr;
    auto get_message = reinterpret_cast<decltype(&signal_message_backup_validation_outcome_get_error_message)>(
      load_symbol("signal_message_backup_validation_outcome_get_error_message"));
#else
    const char *message = nullptr;
    using GetMessage = SignalFfiError *(*)(const char **, SignalConstPointerMessageBackupValidationOutcome);
    auto get_message = reinterpret_cast<GetMessage>(load_symbol("signal_message_backup_validation_outcome_get_error_message"));
#endif
    operation.check(get_message(&message, {outcome.value.raw}));
    job.valid = message == nullptr;
    // Rust errors may contain recipient details. Keep them out of public UI
    // and logs, while preserving success versus semantic rejection versus I/O.
    if (message) reinterpret_cast<FnFreeString>(load_symbol("signal_free_string"))(reinterpret_cast<const char *>(message));
    struct stat after{};
    if (fstat(job.descriptor, &after) != 0 || static_cast<uint64_t>(after.st_size) != job.length) {
      throw std::runtime_error("Backup file changed during validation");
    }
  } catch (...) { job.failed = true; }
}

static void complete_backup_validation(napi_env env, napi_status status, void *context) {
  std::unique_ptr<BackupValidationWork> job(static_cast<BackupValidationWork *>(context));
  if (status != napi_ok || job->failed) {
    napi_value message, error;
    napi_create_string_utf8(env, "Signal backup validation could not complete", NAPI_AUTO_LENGTH, &message);
    napi_create_error(env, nullptr, message, &error);
    napi_reject_deferred(env, job->deferred, error);
  } else {
    napi_value result;
    napi_get_boolean(env, job->valid, &result);
    napi_resolve_deferred(env, job->deferred, result);
  }
  napi_delete_async_work(env, job->work);
}

static napi_value validate_message_backup(napi_env env, napi_callback_info info) {
  std::unique_ptr<BackupValidationWork> job(new BackupValidationWork());
  try {
    size_t argc = 5;
    napi_value inputs[5];
    if (napi_get_cb_info(env, info, &argc, inputs, nullptr, nullptr) != napi_ok || argc < 4) {
      throw std::runtime_error("Backup descriptor, key, ACI and purpose are required");
    }
    double descriptor = -1, purpose = -1;
    if (napi_get_value_double(env, inputs[0], &descriptor) != napi_ok || !std::isfinite(descriptor) ||
        descriptor < 0 || descriptor > INT_MAX || std::floor(descriptor) != descriptor ||
        napi_get_value_double(env, inputs[3], &purpose) != napi_ok || (purpose != 0 && purpose != 1)) {
      throw std::runtime_error("Invalid backup descriptor or purpose");
    }
    napi_value key_inputs[3] = {inputs[1], inputs[2], argc >= 5 ? inputs[4] : nullptr};
    read_backup_key_material(env, argc >= 5 ? 3 : 2, key_inputs, job->material);
    job->purpose = static_cast<uint8_t>(purpose);
    job->descriptor = dup(static_cast<int>(descriptor));
    struct stat metadata{};
    if (job->descriptor < 0 || fstat(job->descriptor, &metadata) != 0 || !S_ISREG(metadata.st_mode) || metadata.st_size < 0 ||
        (fcntl(job->descriptor, F_GETFL) & O_ACCMODE) == O_WRONLY || fcntl(job->descriptor, F_SETFD, FD_CLOEXEC) != 0) {
      throw std::runtime_error("The backup must be a readable regular file");
    }
    job->length = static_cast<uint64_t>(metadata.st_size);
    { std::lock_guard<std::mutex> lock(serial); open_library(); }
    napi_value promise, resource;
    if (napi_create_promise(env, &job->deferred, &promise) != napi_ok ||
        napi_create_string_utf8(env, "Signal backup validation", NAPI_AUTO_LENGTH, &resource) != napi_ok ||
        napi_create_async_work(env, nullptr, resource, execute_backup_validation, complete_backup_validation,
          job.get(), &job->work) != napi_ok) {
      throw std::runtime_error("Could not prepare backup validation");
    }
    if (napi_queue_async_work(env, job->work) != napi_ok) {
      napi_delete_async_work(env, job->work);
      throw std::runtime_error("Could not queue backup validation");
    }
    job.release();
    return promise;
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}
