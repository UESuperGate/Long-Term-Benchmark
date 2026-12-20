/* ReaderPostRenderer.isRTL uses Java Bidi DEFAULT_LEFT_TO_RIGHT and
 * isRightToLeft() || isMixed(). ICU is the native platform implementation;
 * report its runtime version separately from Android reference evidence.
 */
#include <napi/native_api.h>
#include <unicode/ubidi.h>
#include <unicode/uversion.h>
#include <stdint.h>
#include <stdlib.h>

static napi_value failure(napi_env env, const char *message) {
    napi_throw_error(env, NULL, message);
    return NULL;
}
static napi_value analyze(napi_env env, napi_callback_info info) {
    size_t count = 1, length = 0;
    napi_value input;
    if (napi_get_cb_info(env, info, &count, &input, NULL, NULL) != napi_ok || count != 1)
        return failure(env, "A Reader HTML string is required");
    if (napi_get_value_string_utf16(env, input, NULL, 0, &length) != napi_ok || length > INT32_MAX)
        return failure(env, "Invalid Reader HTML string");
    UChar *text = malloc((length + 1) * sizeof(UChar));
    if (text == NULL) return failure(env, "Reader text allocation failed");
    size_t copied = 0;
    if (napi_get_value_string_utf16(env, input, (char16_t *)text, length + 1, &copied) != napi_ok) {
        free(text); return failure(env, "Reader text conversion failed");
    }
    UErrorCode error = U_ZERO_ERROR;
    UBiDi *bidi = ubidi_openSized((int32_t)copied, 0, &error);
    if (bidi == NULL || U_FAILURE(error)) {
        if (bidi != NULL) ubidi_close(bidi);
        free(text); return failure(env, "Reader bidirectional analysis failed");
    }
    ubidi_setPara(bidi, text, (int32_t)copied, UBIDI_DEFAULT_LTR, NULL, &error);
    if (U_FAILURE(error)) {
        ubidi_close(bidi); free(text);
        return failure(env, "Reader bidirectional analysis failed");
    }
    UBiDiDirection direction = ubidi_getDirection(bidi);
    ubidi_close(bidi); free(text);
    UVersionInfo version;
    char version_text[U_MAX_VERSION_STRING_LENGTH];
    u_getVersion(version); u_versionToString(version, version_text);
    napi_value result, rtl, raw_direction, runtime;
    napi_create_object(env, &result);
    napi_get_boolean(env, direction == UBIDI_RTL || direction == UBIDI_MIXED, &rtl);
    napi_create_int32(env, (int32_t)direction, &raw_direction);
    napi_create_string_utf8(env, version_text, NAPI_AUTO_LENGTH, &runtime);
    napi_set_named_property(env, result, "rtlOrMixed", rtl);
    napi_set_named_property(env, result, "direction", raw_direction);
    napi_set_named_property(env, result, "icuVersion", runtime);
    return result;
}
static napi_value initialize(napi_env env, napi_value exports) {
    napi_property_descriptor property = {"analyze", NULL, analyze, NULL, NULL, NULL, napi_default, NULL};
    napi_define_properties(env, exports, 1, &property);
    return exports;
}
static napi_module module = {1, 0, NULL, initialize, "wordpress_reader_bidi", NULL, {0}};
__attribute__((constructor)) static void register_module(void) { napi_module_register(&module); }
