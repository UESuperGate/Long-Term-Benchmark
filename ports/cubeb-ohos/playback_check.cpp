// SPDX-License-Identifier: ISC
// Integration probe: real silent playback, lifecycle and permission rejection.
#include <cubeb/cubeb.h>
#include <atomic>
#include <chrono>
#include <cstring>
#include <memory>
#include <string>
#include <thread>

struct PlaybackCheck {
  std::atomic<unsigned> callbacks{0}, started{0}, stopped{0}, drained{0}, errors{0};
  std::atomic<bool> drain{false};
  std::atomic<bool> expect_muted{false};
  std::atomic<unsigned> nonzero_muted{0};
};
static long data(cubeb_stream *,void *user,void const *input,void *output,long frames) {
  auto check=static_cast<PlaybackCheck*>(user);++check->callbacks;
  if(output)std::memset(output,0,frames*2);
  if(input && check->expect_muted){auto samples=static_cast<int16_t const*>(input);for(long i=0;i<frames;i++)if(samples[i]){++check->nonzero_muted;break;}}
  return check->drain?0:frames;
}
static void state(cubeb_stream *,void *user,cubeb_state value) {
  auto c=static_cast<PlaybackCheck*>(user);
  if(value==CUBEB_STATE_STARTED)++c->started;
  if(value==CUBEB_STATE_STOPPED)++c->stopped;
  if(value==CUBEB_STATE_DRAINED)++c->drained;
  if(value==CUBEB_STATE_ERROR)++c->errors;
}
template<class F>static bool wait(F predicate) {
  for(int i=0;i<800;i++){if(predicate())return true;std::this_thread::sleep_for(std::chrono::milliseconds(10));}
  return false;
}
std::string cubeb_playback_check(bool capture) {
  cubeb *raw=nullptr;if(cubeb_init(&raw,"OHOS audio validation","ohaudio")!=CUBEB_OK)return "FAIL cubeb init";
  std::unique_ptr<cubeb,decltype(&cubeb_destroy)> context(raw,cubeb_destroy);
  if(std::string(cubeb_get_backend_id(raw))!="ohaudio")return "FAIL wrong backend";
  cubeb_stream_params params{};params.format=CUBEB_SAMPLE_S16LE;params.rate=48000;params.channels=1;params.layout=CUBEB_LAYOUT_MONO;
  PlaybackCheck check;cubeb_stream *stream=nullptr;
  int result=cubeb_stream_init(raw,&stream,"OHOS silence",nullptr,nullptr,nullptr,&params,480,data,state,&check);
  if(result!=CUBEB_OK)return "FAIL output init "+std::to_string(result);
  std::unique_ptr<cubeb_stream,decltype(&cubeb_stream_destroy)> owner(stream,cubeb_stream_destroy);
  if(cubeb_stream_set_volume(stream,0.5f)!=CUBEB_OK)return "FAIL volume";
  if(cubeb_stream_start(stream)!=CUBEB_OK)return "FAIL output start";
  if(!wait([&]{return check.callbacks>=10 || check.errors>0;}) || check.errors)return "FAIL output callbacks";
  uint64_t before=0;if(cubeb_stream_get_position(stream,&before)!=CUBEB_OK)return "FAIL position";
  std::this_thread::sleep_for(std::chrono::milliseconds(100));uint64_t after=0;
  if(cubeb_stream_get_position(stream,&after)!=CUBEB_OK || after<=before)return "FAIL position not advancing";
  uint32_t latency=0;if(cubeb_stream_get_latency(stream,&latency)!=CUBEB_OK || latency>48000)return "FAIL output latency";
  if(cubeb_stream_stop(stream)!=CUBEB_OK)return "FAIL output stop";
  auto stopped=check.callbacks.load();std::this_thread::sleep_for(std::chrono::milliseconds(100));
  if(check.callbacks!=stopped)return "FAIL callback after stop";
  if(cubeb_stream_start(stream)!=CUBEB_OK)return "FAIL output restart";
  if(!wait([&]{return check.callbacks>stopped+5 || check.errors>0;}) || check.errors)return "FAIL restarted callbacks";
  check.drain=true;if(!wait([&]{return check.drained>0 || check.errors>0;}) || check.errors)return "FAIL drain";
  if(check.started!=2 || check.stopped!=1 || check.drained!=1)return "FAIL state sequence";
  owner.reset();
  // No audio samples leave the callback or are saved by this diagnostic.
  cubeb_stream *input=nullptr;int denied=cubeb_stream_init(raw,&input,"permission denied",nullptr,&params,nullptr,nullptr,480,data,state,&check);
  if(!capture && denied==CUBEB_OK){cubeb_stream_destroy(input);return "FAIL capture unexpectedly allowed";}
  std::string capture_result="capture permission denied="+std::to_string(denied);
  if(capture){
    if(denied!=CUBEB_OK)return "FAIL permitted capture init "+std::to_string(denied);
    // Drop the permission probe stream; call-pattern needs a fresh capturer.
    cubeb_stream_destroy(input);input=nullptr;
    std::this_thread::sleep_for(std::chrono::milliseconds(200));
    // RingRTC call pattern first: independent input + output together (not cubeb duplex).
    PlaybackCheck out_check,in_check;
    cubeb_stream *out_stream=nullptr,*in_stream=nullptr;
    if(cubeb_stream_init(raw,&in_stream,"OHOS call-in",nullptr,&params,nullptr,nullptr,480,data,state,&in_check)!=CUBEB_OK)
      return "FAIL concurrent input init";
    std::unique_ptr<cubeb_stream,decltype(&cubeb_stream_destroy)> in_owner(in_stream,cubeb_stream_destroy);
    if(cubeb_stream_init(raw,&out_stream,"OHOS call-out",nullptr,nullptr,nullptr,&params,480,data,state,&out_check)!=CUBEB_OK)
      return "FAIL concurrent output init";
    std::unique_ptr<cubeb_stream,decltype(&cubeb_stream_destroy)> out_owner(out_stream,cubeb_stream_destroy);
    if(cubeb_stream_set_volume(out_stream,0.25f)!=CUBEB_OK)return "FAIL concurrent volume";
    if(cubeb_stream_start(in_stream)!=CUBEB_OK)return "FAIL concurrent input start";
    if(!wait([&]{return in_check.callbacks>=20 || in_check.errors>0;}) || in_check.errors)
      return "FAIL concurrent input warm-up cb="+std::to_string(in_check.callbacks.load());
    auto in_before_out=in_check.callbacks.load();
    if(cubeb_stream_start(out_stream)!=CUBEB_OK)return "FAIL concurrent output start";
    if(!wait([&]{return out_check.callbacks>=20 || out_check.errors>0 || in_check.errors>0;})
       || out_check.errors || in_check.errors)
      return "FAIL concurrent output warm-up out="+std::to_string(out_check.callbacks.load());
    auto out_mid=out_check.callbacks.load(),in_mid=in_check.callbacks.load();
    if(in_mid<=in_before_out)
      return "FAIL concurrent input stalled when output started in="+std::to_string(in_mid);
    std::this_thread::sleep_for(std::chrono::milliseconds(300));
    if(out_check.callbacks<=out_mid || in_check.callbacks<=in_mid)
      return "FAIL concurrent streams stalled out="+std::to_string(out_check.callbacks.load())
        +" in="+std::to_string(in_check.callbacks.load());
    auto concurrent_in=in_check.callbacks.load(),concurrent_out=out_check.callbacks.load();
    if(cubeb_stream_stop(in_stream)!=CUBEB_OK)return "FAIL concurrent input stop";
    if(cubeb_stream_stop(out_stream)!=CUBEB_OK)return "FAIL concurrent output stop";
    // Serial mute/restart already covered by ringrtc-app-capture-v3d; this probe is the call-pattern pair.
    capture_result="capture callbacks="+std::to_string(concurrent_in)+" concurrent-with-output"
      +"; concurrent input_cb="+std::to_string(concurrent_in)
      +" output_cb="+std::to_string(concurrent_out)+" call-pattern";
  }
  return "PASS OHAudio output position="+std::to_string(after)+" latency="+std::to_string(latency)+" start-stop-restart-drain; "+capture_result;
}
