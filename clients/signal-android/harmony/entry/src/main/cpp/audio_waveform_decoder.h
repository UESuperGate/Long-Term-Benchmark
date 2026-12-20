#pragma once
#include <multimedia/player_framework/native_avcodec_audiodecoder.h>
#include <multimedia/player_framework/native_avdemuxer.h>
#include <multimedia/player_framework/native_avsource.h>
#include <multimedia/player_framework/native_avmemory.h>
#include <multimedia/player_framework/native_avformat.h>
#include <array>
#include <algorithm>
#include <cmath>
#include <condition_variable>
#include <cstring>
#include <mutex>
#include <stdexcept>
#include <chrono>
#include <vector>

// Runs off the UI thread. The caller owns an open file descriptor throughout.
namespace signal_audio {
struct Waveform {
    int64_t durationUs = 0;
    std::vector<uint8_t> bars = std::vector<uint8_t>(100);
};
class Decoder {
    OH_AVSource *source = nullptr;
    OH_AVDemuxer *demuxer = nullptr;
    OH_AVCodec *codec = nullptr;
    OH_AVFormat *format = nullptr;
    uint32_t track = 0;
    int32_t rate = 0, channels = 0;
    int64_t duration = 0;
    bool done = false, failed = false, started = false;
    std::mutex mutex;
    std::condition_variable ready;
    std::array<long double, 100> sums{};
    std::array<uint64_t, 100> counts{};
    int generatorVersion;
    std::array<uint64_t, 46> legacySums{}, legacyCounts{};
    void fail() { failed = true; done = true; ready.notify_all(); }
    static void error(OH_AVCodec *, int32_t, void *ctx) {
        auto &s = *static_cast<Decoder *>(ctx);
        std::lock_guard<std::mutex> lock(s.mutex); s.fail();
    }
    static void changed(OH_AVCodec *, OH_AVFormat *f, void *ctx) {
        auto &s = *static_cast<Decoder *>(ctx);
        std::lock_guard<std::mutex> lock(s.mutex);
        int32_t sampleFormat = -1;
        if (!OH_AVFormat_GetIntValue(f, OH_MD_KEY_AUD_SAMPLE_RATE, &s.rate) ||
            !OH_AVFormat_GetIntValue(f, OH_MD_KEY_AUD_CHANNEL_COUNT, &s.channels) ||
            !OH_AVFormat_GetIntValue(f, OH_MD_KEY_AUDIO_SAMPLE_FORMAT, &sampleFormat) ||
            sampleFormat != SAMPLE_S16LE || s.rate <= 0 || s.channels <= 0) s.fail();
    }
    static void input(OH_AVCodec *codec, uint32_t index, OH_AVMemory *data, void *ctx) {
        auto &s = *static_cast<Decoder *>(ctx);
        OH_AVCodecBufferAttr info{};
        {
            std::lock_guard<std::mutex> lock(s.mutex);
            if (s.done) return;
            if (OH_AVDemuxer_ReadSample(s.demuxer, s.track, data, &info) != AV_ERR_OK) {
                s.fail(); return;
            }
        }
        if (OH_AudioDecoder_PushInputData(codec, index, info) != AV_ERR_OK) error(codec, 0, ctx);
    }
    static void output(OH_AVCodec *codec, uint32_t index, OH_AVMemory *data,
                       OH_AVCodecBufferAttr *info, void *ctx) {
        auto &s = *static_cast<Decoder *>(ctx);
        {
            std::lock_guard<std::mutex> lock(s.mutex);
            if (!s.done && info && data && info->size > 0) {
                auto *bytes = OH_AVMemory_GetAddr(data);
                if (!bytes || info->offset < 0 || info->size < 0 ||
                    static_cast<int64_t>(info->offset) + info->size > OH_AVMemory_GetSize(data)) s.fail();
                else {
                    if (s.generatorVersion != 8300) {
                        int64_t bar = static_cast<int64_t>(static_cast<long double>(info->pts) * 46 / s.duration);
                        uint64_t cap = std::max<int64_t>(1, s.duration / 46 / 10000);
                        if (bar >= 0 && bar < 46 && (s.generatorVersion == 7402 || s.legacyCounts[bar] < cap)) {
                            uint64_t sum = 0;
                            for (int i = 0; i + 1 < info->size; i += 8) {
                                const uint8_t *b = bytes + info->offset + i;
                                // Match the native-endian PCM buffers returned by MediaCodec.
                                int16_t decoded;
                                std::memcpy(&decoded, b, sizeof(decoded));
                                int sample = decoded;
                                sum += std::abs(sample);
                            }
                            s.legacySums[bar] += sum;
                            s.legacyCounts[bar] += info->size / 2;
                        }
                    }
                    int frames = info->size / 2 / s.channels;
                    for (int f = 0; f < frames; ++f) {
                        int64_t time = info->pts + static_cast<int64_t>(f) * 1000000 / s.rate;
                        int64_t bar = static_cast<int64_t>(static_cast<long double>(time) * 100 / s.duration);
                        if (bar < 0 || bar >= 100) continue;
                        for (int ch = 0; ch < s.channels; ++ch) {
                            int16_t sample;
                            std::memcpy(&sample, bytes + info->offset + (f * s.channels + ch) * 2, 2);
                            s.sums[bar] += static_cast<int64_t>(sample) * sample;
                            s.counts[bar]++;
                        }
                    }
                }
            }
            if (info && (info->flags & AVCODEC_BUFFER_FLAGS_EOS)) { s.done = true; s.ready.notify_all(); }
        }
        OH_AudioDecoder_FreeOutputData(codec, index);
    }
public:
    explicit Decoder(int version = 8300): generatorVersion(version) {
        if (version != 7402 && version != 8284 && version != 8300) throw std::runtime_error("Unknown waveform version");
    }
    ~Decoder() {
        if (codec) { if (started) OH_AudioDecoder_Stop(codec); OH_AudioDecoder_Destroy(codec); }
        if (demuxer) OH_AVDemuxer_Destroy(demuxer);
        if (format) OH_AVFormat_Destroy(format);
        if (source) OH_AVSource_Destroy(source);
    }
    Waveform decode(int fd, int64_t offset, int64_t bytes) {
        if (source || offset < 0 || bytes <= 0) throw std::runtime_error("Invalid audio source");
        source = OH_AVSource_CreateWithFD(fd, offset, bytes);
        if (!source) throw std::runtime_error("Cannot open audio source");
        auto *metadata = OH_AVSource_GetSourceFormat(source);
        int32_t tracks = 0;
        if (metadata) {
            OH_AVFormat_GetIntValue(metadata, OH_MD_KEY_TRACK_COUNT, &tracks);
            OH_AVFormat_GetLongValue(metadata, OH_MD_KEY_DURATION, &duration);
            OH_AVFormat_Destroy(metadata);
        }
        for (int32_t i = 0; i < tracks; ++i) {
            auto *candidate = OH_AVSource_GetTrackFormat(source, i);
            int32_t type = -1;
            if (candidate && OH_AVFormat_GetIntValue(candidate, OH_MD_KEY_TRACK_TYPE, &type) && type == MEDIA_TYPE_AUD) {
                format = candidate; track = i; break;
            }
            if (candidate) OH_AVFormat_Destroy(candidate);
        }
        const char *mime = nullptr;
        if (format) {
            int64_t trackDuration = 0;
            if (OH_AVFormat_GetLongValue(format, OH_MD_KEY_DURATION, &trackDuration) && trackDuration > 0) duration = trackDuration;
        }
        if (!format || !OH_AVFormat_GetStringValue(format, OH_MD_KEY_CODEC_MIME, &mime) ||
            duration <= 0 ||
            !OH_AVFormat_GetIntValue(format, OH_MD_KEY_AUD_SAMPLE_RATE, &rate) || rate <= 0 ||
            !OH_AVFormat_GetIntValue(format, OH_MD_KEY_AUD_CHANNEL_COUNT, &channels) || channels <= 0)
            throw std::runtime_error("Missing audio track format");
        demuxer = OH_AVDemuxer_CreateWithSource(source);
        codec = OH_AudioDecoder_CreateByMime(mime);
        OH_AVCodecAsyncCallback callbacks{error, changed, input, output};
        OH_AVFormat_SetIntValue(format, OH_MD_KEY_AUDIO_SAMPLE_FORMAT, SAMPLE_S16LE);
        if (!demuxer || !codec || OH_AVDemuxer_SelectTrackByID(demuxer, track) != AV_ERR_OK ||
            OH_AudioDecoder_SetCallback(codec, callbacks, this) != AV_ERR_OK ||
            OH_AudioDecoder_Configure(codec, format) != AV_ERR_OK || OH_AudioDecoder_Prepare(codec) != AV_ERR_OK)
            throw std::runtime_error("Cannot configure audio decoder");
        started = true;
        if (OH_AudioDecoder_Start(codec) != AV_ERR_OK) throw std::runtime_error("Cannot start audio decoder");
        std::unique_lock<std::mutex> lock(mutex);
        if (!ready.wait_for(lock, std::chrono::seconds(60), [this] { return done; })) { done = true; failed = true; }
        if (failed) throw std::runtime_error("Audio decode failed or timed out");
        Waveform result; result.durationUs = duration;
        if (generatorVersion != 8300) {
            result.bars.resize(46);
            std::array<float, 46> levels{};
            float maximum = 0;
            for (size_t i = 0; i < 46; ++i) if (legacyCounts[i]) {
                levels[i] = legacySums[i] / static_cast<float>(legacyCounts[i]);
                maximum = std::max(maximum, levels[i]);
            }
            for (size_t i = 0; i < 46; ++i) result.bars[i] = maximum > 0 ? static_cast<uint8_t>(255.f * (levels[i] / maximum)) : 0;
            return result;
        }
        for (size_t i = 0; i < 100; ++i) {
            if (!counts[i] || sums[i] == 0) continue;
            double energy = sums[i] / counts[i] / (32768.L * 32768.L);
            result.bars[i] = static_cast<uint8_t>(std::clamp(std::round(255 * std::max(0., 10 * std::log10(energy) + 60) / 60), 0., 255.));
        }
        return result;
    }
};
}
