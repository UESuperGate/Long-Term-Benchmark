#pragma once
#include "audio_waveform_decoder.h"
#include <napi/native_api.h>
#include <string>
#include <memory>
#include <unistd.h>

struct AudioWaveformWork {
    napi_deferred deferred{};
    napi_async_work work{};
    int fd = -1;
    int64_t offset = 0, length = 0;
    int32_t generatorVersion = 8300;
    signal_audio::Waveform result;
    std::string error;
    ~AudioWaveformWork() { if (fd >= 0) close(fd); }
};
static napi_value decode_audio_waveform(napi_env env, napi_callback_info info) {
    size_t argc = 4; napi_value args[4];
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    auto job = std::make_unique<AudioWaveformWork>();
    int32_t originalFd = -1;
    if ((argc != 3 && argc != 4) || napi_get_value_int32(env, args[0], &originalFd) != napi_ok ||
        napi_get_value_int64(env, args[1], &job->offset) != napi_ok ||
        napi_get_value_int64(env, args[2], &job->length) != napi_ok ||
        job->offset < 0 || job->length <= 0 || (job->fd = dup(originalFd)) < 0) {
        napi_throw_error(env, nullptr, "Invalid audio file descriptor or range"); return nullptr;
    }
    if (argc == 4 && napi_get_value_int32(env, args[3], &job->generatorVersion) != napi_ok) {
        napi_throw_error(env, nullptr, "Invalid waveform generator version"); return nullptr;
    }
    napi_value promise, name;
    napi_create_promise(env, &job->deferred, &promise);
    napi_create_string_utf8(env, "decodeAudioWaveform", NAPI_AUTO_LENGTH, &name);
    auto execute = [](napi_env, void *data) {
        auto &s = *static_cast<AudioWaveformWork *>(data);
        try { signal_audio::Decoder decoder(s.generatorVersion); s.result = decoder.decode(s.fd, s.offset, s.length); }
        catch (const std::exception &error) { s.error = error.what(); }
    };
    auto complete = [](napi_env env, napi_status status, void *data) {
        std::unique_ptr<AudioWaveformWork> s(static_cast<AudioWaveformWork *>(data));
        napi_value value;
        if (status != napi_ok || !s->error.empty()) {
            napi_value message;
            napi_create_string_utf8(env, s->error.empty() ? "Audio decoding canceled" : s->error.c_str(), NAPI_AUTO_LENGTH, &message);
            napi_create_error(env, nullptr, message, &value);
            napi_reject_deferred(env, s->deferred, value);
        } else {
            std::string text = "{\"durationUs\":" + std::to_string(s->result.durationUs) + ",\"bars\":[";
            for (size_t i = 0; i < s->result.bars.size(); ++i) {
                if (i) text += ',';
                text += std::to_string(s->result.bars[i]);
            }
            text += "],\"senderProvided\":false}";
            napi_create_string_utf8(env, text.c_str(), text.size(), &value);
            napi_resolve_deferred(env, s->deferred, value);
        }
        napi_delete_async_work(env, s->work);
    };
    if (napi_create_async_work(env, nullptr, name, execute, complete, job.get(), &job->work) != napi_ok) {
        napi_throw_error(env, nullptr, "Cannot allocate audio worker"); return nullptr;
    }
    if (napi_queue_async_work(env, job->work) != napi_ok) {
        napi_delete_async_work(env, job->work);
        napi_throw_error(env, nullptr, "Cannot queue audio worker"); return nullptr;
    }
    job.release();
    return promise;
}
