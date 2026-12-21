#include "napi/native_api.h"
#include "tl_binary_codec.h"
#include "audio_resampler_dsp.h"

#include <cstring>
#include <string>
#include <vector>

static std::string get_utf8_arg(napi_env env, napi_value val) {
  size_t len = 0;
  napi_get_value_string_utf8(env, val, nullptr, 0, &len);
  std::string out(len, '\0');
  if (len > 0) {
    napi_get_value_string_utf8(env, val, &out[0], len + 1, &len);
  }
  return out;
}

static napi_value TlSerializePacket(napi_env env, napi_callback_info info) {
  size_t argc = 2;
  napi_value args[2];
  napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);

  uint32_t cid = 0;
  napi_get_value_uint32(env, args[0], &cid);
  std::string payload = get_utf8_arg(env, args[1]);

  std::vector<uint8_t> frame = telegram_native::serialize_tl_packet(cid, payload);
  void* buf_data = nullptr;
  napi_value ab = nullptr;
  napi_create_arraybuffer(env, frame.size(), &buf_data, &ab);
  if (buf_data != nullptr && !frame.empty()) {
    std::memcpy(buf_data, frame.data(), frame.size());
  }
  napi_value typed = nullptr;
  napi_create_typedarray(env, napi_uint8_array, frame.size(), ab, 0, &typed);
  return typed;
}

static napi_value TlVerifyPacket(napi_env env, napi_callback_info info) {
  size_t argc = 1;
  napi_value args[1];
  napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);

  napi_typedarray_type type;
  size_t length = 0;
  void* data = nullptr;
  napi_value ab = nullptr;
  size_t offset = 0;
  napi_get_typedarray_info(env, args[0], &type, &length, &data, &ab, &offset);

  uint32_t cid = 0;
  uint32_t plen = 0;
  bool ok = telegram_native::verify_tl_packet(static_cast<const uint8_t*>(data), length, cid, plen);

  napi_value result = nullptr;
  napi_create_object(env, &result);
  napi_value v_ok = nullptr;
  napi_get_boolean(env, ok, &v_ok);
  napi_set_named_property(env, result, "valid", v_ok);
  napi_value v_cid = nullptr;
  napi_create_uint32(env, cid, &v_cid);
  napi_set_named_property(env, result, "constructorId", v_cid);
  napi_value v_len = nullptr;
  napi_create_uint32(env, plen, &v_len);
  napi_set_named_property(env, result, "payloadLength", v_len);
  return result;
}

static napi_value ResampleAudioPcm(napi_env env, napi_callback_info info) {
  size_t argc = 4;
  napi_value args[4];
  napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);

  int32_t in_frames = 0;
  int32_t in_rate = 0;
  int32_t out_rate = 0;
  double speed = 1.0;
  napi_get_value_int32(env, args[0], &in_frames);
  napi_get_value_int32(env, args[1], &in_rate);
  napi_get_value_int32(env, args[2], &out_rate);
  napi_get_value_double(env, args[3], &speed);

  telegram_native::AudioResamplePlan plan =
      telegram_native::compute_audio_resample_plan(in_frames, in_rate, out_rate, speed);

  napi_value result = nullptr;
  napi_create_object(env, &result);
  napi_value v_valid = nullptr;
  napi_get_boolean(env, plan.valid, &v_valid);
  napi_set_named_property(env, result, "valid", v_valid);
  napi_value v_frames = nullptr;
  napi_create_int32(env, plan.output_frames, &v_frames);
  napi_set_named_property(env, result, "outputFrames", v_frames);
  return result;
}

static napi_value ComputeCodeSpanBounds(napi_env env, napi_callback_info info) {
  size_t argc = 3;
  napi_value args[3];
  napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);

  int32_t text_len = 0;
  int32_t offset = 0;
  int32_t length = 0;
  napi_get_value_int32(env, args[0], &text_len);
  napi_get_value_int32(env, args[1], &offset);
  napi_get_value_int32(env, args[2], &length);

  int32_t out_o = 0;
  int32_t out_l = 0;
  telegram_native::clamp_code_span(text_len, offset, length, out_o, out_l);

  napi_value result = nullptr;
  napi_create_object(env, &result);
  napi_value v_o = nullptr;
  napi_create_int32(env, out_o, &v_o);
  napi_set_named_property(env, result, "offset", v_o);
  napi_value v_l = nullptr;
  napi_create_int32(env, out_l, &v_l);
  napi_set_named_property(env, result, "length", v_l);
  return result;
}

EXTERN_C_START
static napi_value Init(napi_env env, napi_value exports) {
  napi_property_descriptor desc[] = {
      {"tlSerializePacket", nullptr, TlSerializePacket, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tlVerifyPacket", nullptr, TlVerifyPacket, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"resampleAudioPcm", nullptr, ResampleAudioPcm, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"computeCodeSpanBounds", nullptr, ComputeCodeSpanBounds, nullptr, nullptr, nullptr, napi_default, nullptr},
  };
  napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
  return exports;
}
EXTERN_C_END

static napi_module telegramNativeModule = {
    .nm_version = 1,
    .nm_flags = 0,
    .nm_filename = nullptr,
    .nm_register_func = Init,
    .nm_modname = "telegram_native",
    .nm_priv = nullptr,
    .reserved = {0},
};

extern "C" __attribute__((constructor)) void RegisterTelegramNativeModule(void) {
  napi_module_register(&telegramNativeModule);
}
