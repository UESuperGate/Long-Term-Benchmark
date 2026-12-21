#ifndef TELEGRAM_AUDIO_RESAMPLER_DSP_H
#define TELEGRAM_AUDIO_RESAMPLER_DSP_H

#include <cstdint>

namespace telegram_native {

struct AudioResamplePlan {
  bool valid;
  int32_t input_rate_hz;
  int32_t output_rate_hz;
  int32_t output_frames;
  double speed_ratio;
};

inline AudioResamplePlan compute_audio_resample_plan(int32_t in_frames, int32_t in_rate, int32_t out_rate, double speed) {
  if (in_frames <= 0 || in_rate <= 0 || out_rate <= 0 || speed <= 0.1 || speed > 4.0) {
    return {false, in_rate, out_rate, 0, speed};
  }
  double scaled = (static_cast<double>(in_frames) * static_cast<double>(out_rate)) /
                  (static_cast<double>(in_rate) * speed);
  int32_t out_frames = static_cast<int32_t>(scaled + 0.5);
  if (out_frames < 1) {
    out_frames = 1;
  }
  return {true, in_rate, out_rate, out_frames, speed};
}

inline void clamp_code_span(int32_t text_len, int32_t offset, int32_t length, int32_t& out_offset, int32_t& out_length) {
  if (text_len <= 0) {
    out_offset = 0;
    out_length = 0;
    return;
  }
  int32_t o = offset < 0 ? 0 : (offset > text_len ? text_len : offset);
  int32_t avail = text_len - o;
  int32_t l = length < 0 ? 0 : (length > avail ? avail : length);
  out_offset = o;
  out_length = l;
}

}  // namespace telegram_native

#endif
