// SPDX-License-Identifier: ISC
// Native OHAudio backend for the libcubeb pinned by RingRTC 2.50.3.
#include "cubeb-internal.h"
#include <ohaudio/native_audiostreambuilder.h>
#include <ohaudio/native_audiorenderer.h>
#include <ohaudio/native_audiocapturer.h>
#include <ohaudio/native_audio_routing_manager.h>
#include <algorithm>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <new>
#include <string>
#include <thread>
#include <vector>

struct cubeb {
  cubeb_ops const *ops;
  OH_AudioRoutingManager *routing = nullptr;
  std::mutex mutex;
  std::condition_variable wake;
  bool closing = false;
  cubeb_device_collection_changed_callback input_changed = nullptr, output_changed = nullptr;
  void *input_user = nullptr, *output_user = nullptr;
  std::thread watcher;
};
struct cubeb_stream {
  cubeb *context;
  void *user_ptr;
  OH_AudioRenderer *renderer = nullptr;
  OH_AudioCapturer *capturer = nullptr;
  cubeb_data_callback data_callback;
  cubeb_state_callback state_callback;
  uint32_t frame_bytes = 0, rate = 0;
  std::atomic<bool> running{false}, closing{false}, draining{false}, failed{false}, muted{false};
  std::atomic<uint64_t> delivered{0};
  std::atomic<uint64_t> submitted{0}, drain_target{0};
  std::mutex lifecycle;
  std::condition_variable wake;
  std::thread monitor;
};
extern cubeb_ops const ohos_ops;
static std::mutex routing_mutex;
static unsigned routing_users = 0;
static std::atomic<uint64_t> device_generation{0};

static int32_t device_changed(OH_AudioDevice_ChangeType, OH_AudioDeviceDescriptorArray *) {
  device_generation.fetch_add(1); return 0;
}
static int result(OH_AudioStream_Result value) { return value == AUDIOSTREAM_SUCCESS ? CUBEB_OK : CUBEB_ERROR; }
static void release_devices(cubeb *ctx, OH_AudioDeviceDescriptorArray *devices) {
  if (devices) OH_AudioRoutingManager_ReleaseDevices(ctx->routing, devices);
}
static std::vector<uint32_t> preferred(cubeb *ctx, bool input) {
  OH_AudioDeviceDescriptorArray *devices = nullptr;
  auto status = input ? OH_AudioRoutingManager_GetPreferredInputDevice(ctx->routing, AUDIOSTREAM_SOURCE_TYPE_VOICE_COMMUNICATION, &devices)
                      : OH_AudioRoutingManager_GetPreferredOutputDevice(ctx->routing, AUDIOSTREAM_USAGE_VOICE_COMMUNICATION, &devices);
  std::vector<uint32_t> ids;
  if (status == 0 && devices) for (uint32_t i = 0; i < devices->size; ++i) {
    uint32_t id; if (OH_AudioDeviceDescriptor_GetDeviceId(devices->descriptors[i], &id) == 0) ids.push_back(id);
  }
  release_devices(ctx, devices); return ids;
}
static int ohos_init(cubeb **out, char const *) {
  auto ctx = new (std::nothrow) cubeb{}; if (!ctx) return CUBEB_ERROR;
  ctx->ops = &ohos_ops;
  if (OH_AudioManager_GetAudioRoutingManager(&ctx->routing) != 0) { delete ctx; return CUBEB_ERROR; }
  {
    std::lock_guard<std::mutex> lock(routing_mutex);
    if (!routing_users && OH_AudioRoutingManager_RegisterDeviceChangeCallback(ctx->routing, AUDIO_DEVICE_FLAG_ALL, device_changed) != 0) {
      delete ctx; return CUBEB_ERROR;
    }
    ++routing_users;
  }
  ctx->watcher = std::thread([ctx] {
    auto seen = device_generation.load();
    std::unique_lock<std::mutex> lock(ctx->mutex);
    while (!ctx->closing) {
      ctx->wake.wait_for(lock, std::chrono::milliseconds(100));
      if (ctx->closing) break;
      auto generation = device_generation.load(); if (seen == generation) continue; seen = generation;
      auto in = ctx->input_changed, out = ctx->output_changed;
      auto in_user = ctx->input_user, out_user = ctx->output_user;
      lock.unlock();
      if (in) in(ctx, in_user);
      if (out) out(ctx, out_user);
      lock.lock();
    }
  });
  *out = ctx; return CUBEB_OK;
}
static void ohos_destroy(cubeb *ctx) {
  { std::lock_guard<std::mutex> lock(ctx->mutex); ctx->closing = true; }
  ctx->wake.notify_all(); ctx->watcher.join();
  { std::lock_guard<std::mutex> lock(routing_mutex);
    if (--routing_users == 0) OH_AudioRoutingManager_UnregisterDeviceChangeCallback(ctx->routing, device_changed);
  }
  delete ctx;
}
static int collection_destroy(cubeb *, cubeb_device_collection *collection) {
  for (size_t i = 0; i < collection->count; ++i) {
    auto &d = collection->device[i];
    free(const_cast<char *>(d.device_id)); free(const_cast<char *>(d.friendly_name)); free(const_cast<char *>(d.group_id));
  }
  free(collection->device); collection->device = nullptr; collection->count = 0; return CUBEB_OK;
}
static int enumerate(cubeb *ctx, cubeb_device_type type, cubeb_device_collection *collection) {
  collection->count = 0; collection->device = nullptr;
  OH_AudioDeviceDescriptorArray *devices = nullptr;
  if (OH_AudioRoutingManager_GetDevices(ctx->routing, AUDIO_DEVICE_FLAG_ALL, &devices) != 0 || !devices) return CUBEB_ERROR;
  auto in = preferred(ctx, true), out = preferred(ctx, false);
  collection->device = static_cast<cubeb_device_info *>(calloc(devices->size, sizeof(cubeb_device_info)));
  if (devices->size && !collection->device) { release_devices(ctx, devices); return CUBEB_ERROR; }
  for (uint32_t i = 0; i < devices->size; ++i) {
    auto descriptor = devices->descriptors[i]; OH_AudioDevice_Role role; uint32_t id;
    if (OH_AudioDeviceDescriptor_GetDeviceRole(descriptor, &role) != 0 || OH_AudioDeviceDescriptor_GetDeviceId(descriptor, &id) != 0) continue;
    bool input = role == AUDIO_DEVICE_ROLE_INPUT;
    auto direction = input ? CUBEB_DEVICE_TYPE_INPUT : CUBEB_DEVICE_TYPE_OUTPUT;
    if (!(type & direction)) continue;
    auto &d = collection->device[collection->count++];
    char *name = nullptr, *address = nullptr;
    OH_AudioDeviceDescriptor_GetDeviceName(descriptor, &name); OH_AudioDeviceDescriptor_GetDeviceAddress(descriptor, &address);
    d.devid = reinterpret_cast<cubeb_devid>(static_cast<uintptr_t>(id) + 1);
    d.device_id = strdup(std::to_string(id).c_str()); d.friendly_name = strdup(name ? name : "OHAudio"); d.group_id = strdup(address ? address : "");
    if (!d.device_id || !d.friendly_name || !d.group_id) { release_devices(ctx, devices); collection_destroy(ctx, collection); return CUBEB_ERROR; }
    d.type = direction; d.state = CUBEB_DEVICE_STATE_ENABLED;
    auto &chosen = input ? in : out;
    d.preferred = std::find(chosen.begin(), chosen.end(), id) != chosen.end() ? CUBEB_DEVICE_PREF_ALL : CUBEB_DEVICE_PREF_NONE;
    d.format = static_cast<cubeb_device_fmt>(CUBEB_DEVICE_FMT_S16NE | CUBEB_DEVICE_FMT_F32NE); d.default_format = CUBEB_DEVICE_FMT_S16NE;
    uint32_t *rates = nullptr, count = 0;
    if (OH_AudioDeviceDescriptor_GetDeviceSampleRates(descriptor, &rates, &count) == 0 && count) {
      d.min_rate = *std::min_element(rates, rates + count); d.max_rate = *std::max_element(rates, rates + count);
      d.default_rate = std::find(rates, rates + count, 48000u) != rates + count ? 48000 : rates[0];
    }
    uint32_t *channels = nullptr; count = 0;
    if (OH_AudioDeviceDescriptor_GetDeviceChannelCounts(descriptor, &channels, &count) == 0 && count) d.max_channels = std::min(2u, *std::max_element(channels, channels + count));
  }
  release_devices(ctx, devices); return CUBEB_OK;
}
static int collection_changed(cubeb *ctx, cubeb_device_type type, cubeb_device_collection_changed_callback callback, void *user) {
  std::lock_guard<std::mutex> lock(ctx->mutex);
  if (type & CUBEB_DEVICE_TYPE_INPUT) { ctx->input_changed = callback; ctx->input_user = user; }
  if (type & CUBEB_DEVICE_TYPE_OUTPUT) { ctx->output_changed = callback; ctx->output_user = user; }
  return CUBEB_OK;
}
static int position(cubeb_stream *stream, uint64_t *out) {
  int64_t frame = 0, timestamp = 0;
  auto code = stream->renderer ? OH_AudioRenderer_GetTimestamp(stream->renderer, CLOCK_MONOTONIC, &frame, &timestamp)
                               : OH_AudioCapturer_GetTimestamp(stream->capturer, CLOCK_MONOTONIC, &frame, &timestamp);
  if (code != AUDIOSTREAM_SUCCESS || frame < 0) return CUBEB_ERROR;
  *out = static_cast<uint64_t>(frame); return CUBEB_OK;
}
static int32_t write_data(OH_AudioRenderer *, void *user, void *buffer, int32_t bytes) {
  auto s = static_cast<cubeb_stream *>(user);
  if (bytes <= 0 || static_cast<uint32_t>(bytes) % s->frame_bytes) { s->failed = true; s->wake.notify_all(); return 0; }
  memset(buffer, 0, bytes);
  long frames = bytes / s->frame_bytes;
  if (!s->running) return 0;
  auto first_frame = s->submitted.fetch_add(frames);
  if (s->failed || s->draining) return 0;
  long wrote = s->data_callback(s, s->user_ptr, nullptr, buffer, frames);
  if (wrote < 0 || wrote > frames) { memset(buffer, 0, bytes); s->failed = true; }
  else {
    s->delivered.fetch_add(static_cast<uint64_t>(wrote));
    if (wrote != frames) { memset(static_cast<char *>(buffer) + wrote * s->frame_bytes, 0, bytes - wrote * s->frame_bytes); s->drain_target = first_frame + wrote; s->draining = true; }
  }
  s->wake.notify_all(); return 0;
}
static int32_t read_data(OH_AudioCapturer *, void *user, void *buffer, int32_t bytes) {
  auto s = static_cast<cubeb_stream *>(user);
  if (bytes <= 0 || static_cast<uint32_t>(bytes) % s->frame_bytes) { s->failed = true; s->wake.notify_all(); return 0; }
  if (!s->running || s->failed || s->draining) return 0;
  if (s->muted) memset(buffer, 0, bytes);
  long frames = bytes / s->frame_bytes;
  long used = s->data_callback(s, s->user_ptr, buffer, nullptr, frames);
  if (used < 0 || used > frames) s->failed = true;
  else { s->delivered.fetch_add(static_cast<uint64_t>(used)); if (used != frames) s->draining = true; }
  s->wake.notify_all(); return 0;
}
template<class T> static int32_t audio_error(T *, void *user, OH_AudioStream_Result) {
  auto s = static_cast<cubeb_stream *>(user); s->failed = true; s->wake.notify_all(); return 0;
}
template<class T> static int32_t interrupted(T *, void *user, OH_AudioInterrupt_ForceType, OH_AudioInterrupt_Hint hint) {
  // Surface forced loss of the audio session. The client must explicitly restart.
  if (hint == AUDIOSTREAM_INTERRUPT_HINT_STOP || hint == AUDIOSTREAM_INTERRUPT_HINT_PAUSE) return audio_error<T>(nullptr, user, AUDIOSTREAM_ERROR_ILLEGAL_STATE);
  return 0;
}
static int stop_native(cubeb_stream *s) {
  return result(s->renderer ? OH_AudioRenderer_Stop(s->renderer) : OH_AudioCapturer_Stop(s->capturer));
}
static void stream_destroy(cubeb_stream *s) {
  { std::lock_guard<std::mutex> lock(s->lifecycle); if (s->running.exchange(false)) stop_native(s); s->closing = true; }
  s->wake.notify_all(); if (s->monitor.joinable()) s->monitor.join();
  if (s->renderer) OH_AudioRenderer_Release(s->renderer);
  if (s->capturer) OH_AudioCapturer_Release(s->capturer);
  delete s;
}
static int stream_init(cubeb *ctx, cubeb_stream **out, char const *, cubeb_devid input_device, cubeb_stream_params *input,
                       cubeb_devid output_device, cubeb_stream_params *output, unsigned int latency,
                       cubeb_data_callback data, cubeb_state_callback state, void *user) {
  // RingRTC opens independent recording and playback streams. Reject a duplex
  // request until clock-drift compensation is implemented; never fake its input.
  if ((input && output) || (!input && !output)) return CUBEB_ERROR_NOT_SUPPORTED;
  auto p = input ? input : output; auto device = input ? input_device : output_device;
  if (!p->channels || p->channels > 2 || p->rate < 8000 || p->rate > 192000 || !data || !state) return CUBEB_ERROR_INVALID_PARAMETER;
  if (p->format != CUBEB_SAMPLE_S16LE && p->format != CUBEB_SAMPLE_FLOAT32LE) return CUBEB_ERROR_INVALID_FORMAT;
  if (device) {
    auto ids = preferred(ctx, input != nullptr); auto id = static_cast<uint32_t>(reinterpret_cast<uintptr_t>(device) - 1);
    if (std::find(ids.begin(), ids.end(), id) == ids.end()) return CUBEB_ERROR_NOT_SUPPORTED;
  }
  auto s = new (std::nothrow) cubeb_stream{}; if (!s) return CUBEB_ERROR;
  s->context = ctx; s->user_ptr = user; s->data_callback = data; s->state_callback = state; s->rate = p->rate;
  s->frame_bytes = p->channels * (p->format == CUBEB_SAMPLE_S16LE ? 2 : 4);
  OH_AudioStreamBuilder *builder = nullptr;
  auto code = OH_AudioStreamBuilder_Create(&builder, input ? AUDIOSTREAM_TYPE_CAPTURER : AUDIOSTREAM_TYPE_RENDERER);
  if (code != AUDIOSTREAM_SUCCESS) { delete s; return CUBEB_ERROR; }
  auto format = p->format == CUBEB_SAMPLE_S16LE ? AUDIOSTREAM_SAMPLE_S16LE : AUDIOSTREAM_SAMPLE_F32LE;
  bool ok = OH_AudioStreamBuilder_SetSamplingRate(builder, p->rate) == AUDIOSTREAM_SUCCESS &&
            OH_AudioStreamBuilder_SetChannelCount(builder, p->channels) == AUDIOSTREAM_SUCCESS &&
            OH_AudioStreamBuilder_SetSampleFormat(builder, format) == AUDIOSTREAM_SUCCESS &&
            OH_AudioStreamBuilder_SetEncodingType(builder, AUDIOSTREAM_ENCODING_TYPE_RAW) == AUDIOSTREAM_SUCCESS &&
            OH_AudioStreamBuilder_SetLatencyMode(builder, AUDIOSTREAM_LATENCY_MODE_FAST) == AUDIOSTREAM_SUCCESS;
  if (input) {
    OH_AudioCapturer_Callbacks callbacks{}; callbacks.OH_AudioCapturer_OnReadData = read_data;
    callbacks.OH_AudioCapturer_OnError = audio_error<OH_AudioCapturer>; callbacks.OH_AudioCapturer_OnInterruptEvent = interrupted<OH_AudioCapturer>;
    ok = ok && OH_AudioStreamBuilder_SetCapturerInfo(builder, AUDIOSTREAM_SOURCE_TYPE_VOICE_COMMUNICATION) == AUDIOSTREAM_SUCCESS &&
         OH_AudioStreamBuilder_SetCapturerCallback(builder, callbacks, s) == AUDIOSTREAM_SUCCESS;
    if (ok) code = OH_AudioStreamBuilder_GenerateCapturer(builder, &s->capturer);
  } else {
    OH_AudioRenderer_Callbacks callbacks{}; callbacks.OH_AudioRenderer_OnWriteData = write_data;
    callbacks.OH_AudioRenderer_OnError = audio_error<OH_AudioRenderer>; callbacks.OH_AudioRenderer_OnInterruptEvent = interrupted<OH_AudioRenderer>;
    ok = ok && OH_AudioStreamBuilder_SetRendererInfo(builder, AUDIOSTREAM_USAGE_VOICE_COMMUNICATION) == AUDIOSTREAM_SUCCESS &&
         OH_AudioStreamBuilder_SetRendererCallback(builder, callbacks, s) == AUDIOSTREAM_SUCCESS;
    if (ok) code = OH_AudioStreamBuilder_GenerateRenderer(builder, &s->renderer);
  }
  OH_AudioStreamBuilder_Destroy(builder);
  if (!ok || code != AUDIOSTREAM_SUCCESS) { stream_destroy(s); return CUBEB_ERROR; }
  s->monitor = std::thread([s] {
    std::unique_lock<std::mutex> lock(s->lifecycle);
    while (!s->closing) {
      s->wake.wait_for(lock, std::chrono::milliseconds(10));
      if (!s->running || s->closing) continue;
      bool done = s->draining && !s->renderer;
      if (s->draining && s->renderer) { uint64_t frame = 0; done = position(s, &frame) == CUBEB_OK && frame >= s->drain_target; }
      if (s->failed || done) {
        auto notification = s->failed ? CUBEB_STATE_ERROR : CUBEB_STATE_DRAINED;
        s->running = false; stop_native(s); lock.unlock(); s->state_callback(s, s->user_ptr, notification); lock.lock();
      }
    }
  });
  *out = s; return CUBEB_OK;
}
static int start(cubeb_stream *s) {
  { std::lock_guard<std::mutex> lock(s->lifecycle);
    if (s->running) return CUBEB_OK;
    if (s->renderer) {
      int64_t frames = 0;
      if (OH_AudioRenderer_GetFramesWritten(s->renderer, &frames) != AUDIOSTREAM_SUCCESS || frames < 0) return CUBEB_ERROR;
      s->submitted = static_cast<uint64_t>(frames);
    }
    s->draining = false; s->failed = false; s->running = true;
    int code = result(s->renderer ? OH_AudioRenderer_Start(s->renderer) : OH_AudioCapturer_Start(s->capturer));
    if (code != CUBEB_OK) { s->running = false; return code; }
  }
  s->state_callback(s, s->user_ptr, CUBEB_STATE_STARTED); return CUBEB_OK;
}
static int stop(cubeb_stream *s) {
  { std::lock_guard<std::mutex> lock(s->lifecycle);
    if (!s->running.exchange(false)) return CUBEB_OK;
    if (stop_native(s) != CUBEB_OK) { s->running = true; return CUBEB_ERROR; }
  }
  s->state_callback(s, s->user_ptr, CUBEB_STATE_STOPPED); return CUBEB_OK;
}
static int latency(cubeb_stream *s, uint32_t *frames) {
  if (!s->renderer) return CUBEB_ERROR_NOT_SUPPORTED;
  uint64_t presented; if (position(s, &presented) != CUBEB_OK) return CUBEB_ERROR;
  int64_t submitted; if (OH_AudioRenderer_GetFramesWritten(s->renderer, &submitted) != AUDIOSTREAM_SUCCESS || submitted < 0) return CUBEB_ERROR;
  *frames = static_cast<uint32_t>(std::min<uint64_t>(UINT32_MAX, static_cast<uint64_t>(submitted) > presented ? submitted - presented : 0)); return CUBEB_OK;
}
static int input_latency(cubeb_stream *, uint32_t *) { return CUBEB_ERROR_NOT_SUPPORTED; }
static int volume(cubeb_stream *s, float value) { return s->renderer ? result(OH_AudioRenderer_SetVolume(s->renderer, value)) : CUBEB_ERROR_NOT_SUPPORTED; }
static int mute(cubeb_stream *s, int value) { if (!s->capturer) return CUBEB_ERROR_NOT_SUPPORTED; s->muted = value != 0; return CUBEB_OK; }
static int max_channels(cubeb *ctx, uint32_t *value) {
  cubeb_device_collection devices{}; int code = enumerate(ctx, CUBEB_DEVICE_TYPE_OUTPUT, &devices); if (code != CUBEB_OK) return code;
  *value = 0; for (size_t i = 0; i < devices.count; ++i) *value = std::max(*value, devices.device[i].max_channels);
  collection_destroy(ctx, &devices); return *value ? CUBEB_OK : CUBEB_ERROR;
}
static int preferred_rate(cubeb *ctx, uint32_t *value) {
  cubeb_device_collection devices{}; int code = enumerate(ctx, CUBEB_DEVICE_TYPE_OUTPUT, &devices); if (code != CUBEB_OK) return code;
  *value = 0; for (size_t i = 0; i < devices.count; ++i) if (devices.device[i].preferred) { *value = devices.device[i].default_rate; break; }
  collection_destroy(ctx, &devices); return *value ? CUBEB_OK : CUBEB_ERROR;
}
static int min_latency(cubeb *, cubeb_stream_params, uint32_t *) { return CUBEB_ERROR_NOT_SUPPORTED; }
static int processing(cubeb *, cubeb_input_processing_params *value) { *value = CUBEB_INPUT_PROCESSING_PARAM_NONE; return CUBEB_OK; }
cubeb_ops const ohos_ops = [] {
  cubeb_ops ops{}; ops.init = ohos_init; ops.get_backend_id = [](cubeb *) { return "ohaudio"; };
  ops.get_max_channel_count = max_channels; ops.get_min_latency = min_latency; ops.get_preferred_sample_rate = preferred_rate;
  ops.get_supported_input_processing_params = processing; ops.enumerate_devices = enumerate; ops.device_collection_destroy = collection_destroy;
  ops.destroy = ohos_destroy; ops.stream_init = stream_init; ops.stream_destroy = stream_destroy; ops.stream_start = start; ops.stream_stop = stop;
  ops.stream_get_position = position; ops.stream_get_latency = latency; ops.stream_get_input_latency = input_latency;
  ops.stream_set_volume = volume; ops.stream_set_input_mute = mute; ops.register_device_collection_changed = collection_changed; return ops;
}();
extern "C" int ohaudio_init(cubeb **context, char const *name) { return ohos_init(context, name); }
