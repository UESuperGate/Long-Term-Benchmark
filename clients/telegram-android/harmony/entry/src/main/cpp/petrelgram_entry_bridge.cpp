#include "napi/native_api.h"
#include <cstring>

static napi_value ReturnUndefined(napi_env env, napi_callback_info) {
  napi_value undef;
  napi_get_undefined(env, &undef);
  return undef;
}

static napi_value ReturnFalse(napi_env env, napi_callback_info) {
  napi_value val;
  napi_get_boolean(env, false, &val);
  return val;
}

static napi_value ReturnZero(napi_env env, napi_callback_info) {
  napi_value val;
  napi_create_int32(env, 0, &val);
  return val;
}

static napi_value ReturnEmptyString(napi_env env, napi_callback_info) {
  napi_value val;
  napi_create_string_utf8(env, "", 0, &val);
  return val;
}

static napi_value ReturnNullPromise(napi_env env, napi_callback_info) {
  napi_deferred deferred = nullptr;
  napi_value promise = nullptr;
  napi_create_promise(env, &deferred, &promise);
  napi_value nullVal = nullptr;
  napi_get_null(env, &nullVal);
  napi_resolve_deferred(env, deferred, nullVal);
  return promise;
}

static napi_value TdExecuteImpl(napi_env env, napi_callback_info) {
  const char *resp = "{\"@type\":\"error\",\"code\":400,\"message\":\"TDLib bridge unavailable in offline harness\"}";
  napi_value val;
  napi_create_string_utf8(env, resp, strlen(resp), &val);
  return val;
}

EXTERN_C_START
static napi_value Init(napi_env env, napi_value exports) {
  napi_property_descriptor desc[] = {
      {"tdInit", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tdSend", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tdExecute", nullptr, TdExecuteImpl, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tdDestroy", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsCreate", nullptr, ReturnFalse, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsEmitJoinPayload", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsSetJoinResponse", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsSetConnectionMode", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsScreenShareCreate", nullptr, ReturnFalse, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsScreenShareEmitJoinPayload", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsScreenShareSetJoinResponse", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsScreenShareSetConnectionMode", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsScreenShareDestroy", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsCompleteBroadcastTime", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsCompleteBroadcastPart", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsSetMuted", nullptr, ReturnFalse, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsSetLocalVideo", nullptr, ReturnFalse, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsSetLocalVideoSurface", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsResumeMedia", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsSetVideoSurface", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsSetVideoChannel", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsRemoveVideoChannel", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsClearVideo", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgcallsDestroy", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"callCreate", nullptr, ReturnFalse, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"callDestroy", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"callReceiveSignaling", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"callSetMuted", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"callSetVideo", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"callSetAudioOutput", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"callSetLocalVideoSurface", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"callSetRemoteVideoSurface", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"callVersions", nullptr, ReturnEmptyString, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"webmAlphaAvailable", nullptr, ReturnFalse, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"webmAlphaDecodeStream", nullptr, ReturnZero, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"stickerFramesLoadStream", nullptr, ReturnZero, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"stickerDecodeCancel", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"stickerDecodeSetPaused", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgsOpen", nullptr, ReturnNullPromise, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgsRenderFrame", nullptr, ReturnNullPromise, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgsClose", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"tgsOpenCount", nullptr, ReturnZero, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"shatterPrepare", nullptr, ReturnNullPromise, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"shatterAttach", nullptr, ReturnFalse, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"shatterBegin", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
      {"shatterClose", nullptr, ReturnUndefined, nullptr, nullptr, nullptr, napi_default, nullptr},
  };
  napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
  return exports;
}
EXTERN_C_END

static napi_module entryModule = {
    .nm_version = 1,
    .nm_flags = 0,
    .nm_filename = nullptr,
    .nm_register_func = Init,
    .nm_modname = "entry",
    .nm_priv = nullptr,
    .reserved = {0},
};

extern "C" __attribute__((constructor)) void RegisterPetrelgramEntryModule(void) {
  napi_module_register(&entryModule);
}
