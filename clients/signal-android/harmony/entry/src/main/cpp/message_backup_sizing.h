#pragma once
#include <cmath>

static uint64_t read_backup_size(napi_env env, napi_value value) {
  double number = 0;
  if (napi_get_value_double(env, value, &number) != napi_ok || !std::isfinite(number) ||
      number < 0 || number > 9007199254740991.0 || std::floor(number) != number) {
    throw std::runtime_error("Expected a nonnegative safe backup length");
  }
  return static_cast<uint64_t>(number);
}

static napi_value message_backup_sizing(napi_env env, napi_callback_info info, bool padding) {
  try {
#ifdef LTB_LIBSIGNAL_MODERN
    size_t count = 3;
    napi_value inputs[3];
    if (napi_get_cb_info(env, info, &count, inputs, nullptr, nullptr) != napi_ok || count != 2) {
      throw std::runtime_error("Two explicit backup sizing arguments are required");
    }
    const uint64_t first = read_backup_size(env, inputs[0]);
    uint64_t second = 0;
    if (!padding) {
      napi_value null_value;
      bool absent = false;
      if (napi_get_null(env, &null_value) != napi_ok ||
          napi_strict_equals(env, inputs[1], null_value, &absent) != napi_ok) {
        throw std::runtime_error("Specify a backup estimate or explicit null");
      }
      if (!absent) second = read_backup_size(env, inputs[1]);
    } else second = read_backup_size(env, inputs[1]);
    uint64_t output = 0;
    std::lock_guard<std::mutex> lock(serial);
    open_library();
    IdentityOperation operation;
    using SizeFunction = SignalFfiError *(*)(uint64_t *, uint64_t, uint64_t);
    operation.check(reinterpret_cast<SizeFunction>(load_symbol(padding ?
      "signal_message_backup_sizing_padding_size" : "signal_message_backup_sizing_flush_interval"))(
        &output, first, second));
    if (output > 9007199254740991ULL) throw std::runtime_error("Backup sizing exceeds the safe integer range");
    napi_value result;
    if (napi_create_double(env, static_cast<double>(output), &result) != napi_ok) {
      throw std::runtime_error("Could not return native backup sizing");
    }
    return result;
#else
    throw std::runtime_error("This release does not provide native archive block sizing");
#endif
  } catch (const std::exception &error) {
    napi_throw_error(env, nullptr, error.what());
    return nullptr;
  }
}

static napi_value message_backup_flush_interval(napi_env env, napi_callback_info info) {
  return message_backup_sizing(env, info, false);
}
static napi_value message_backup_padding_size(napi_env env, napi_callback_info info) {
  return message_backup_sizing(env, info, true);
}
