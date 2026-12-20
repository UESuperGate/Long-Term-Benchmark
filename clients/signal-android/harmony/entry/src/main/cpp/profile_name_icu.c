/* SPDX-License-Identifier: AGPL-3.0-only
 * Port of the pinned Android ProfileName/StringUtil/CharacterIterable/CJKVUtil
 * semantics. Uses actual platform ICU character boundaries and Unicode block
 * properties; record the ICU version rather than claim identical OS Unicode.
 * This independent NAPI library does not change libsignal or its ABI.
 */
#include <napi/native_api.h>
#include <unicode/ubrk.h>
#include <unicode/uchar.h>
#include <unicode/utf16.h>
#include <unicode/uversion.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct { UChar *data; size_t allocated; int32_t start, length; } NamePart;
static void release(NamePart *part) {
    if (part->data) { memset(part->data, 0, part->allocated * sizeof(UChar)); free(part->data); }
    part->data = NULL;
}
static napi_value fail(napi_env env, const char *message) { napi_throw_error(env, NULL, message); return NULL; }
static int read_part(napi_env env, napi_value value, NamePart *part) {
    size_t length = 0, copied = 0;
    if (napi_get_value_string_utf16(env, value, NULL, 0, &length) != napi_ok || length > INT32_MAX) return 0;
    part->allocated = length + 1;
    part->data = malloc(part->allocated * sizeof(UChar));
    if (!part->data || napi_get_value_string_utf16(env, value, (char16_t *)part->data, part->allocated, &copied) != napi_ok) return 0;
    part->length = (int32_t)copied;
    return 1;
}
// Java/Okio UTF-8 sizing: isolated UTF-16 surrogates encode as one '?' byte.
static int64_t java_utf8_size(const UChar *text, int32_t length) {
    int64_t size = 0;
    for (int32_t i = 0; i < length; ++i) {
        uint16_t value = text[i];
        if (value < 0x80) ++size;
        else if (value < 0x800) size += 2;
        else if (U16_IS_LEAD(value) && i + 1 < length && U16_IS_TRAIL(text[i + 1])) { size += 4; ++i; }
        else if (U16_IS_SURROGATE(value)) ++size;
        else size += 3;
    }
    return size;
}
static int normalize(NamePart *part) {
    int32_t end = part->length;
    while (part->start < end && part->data[part->start] <= 0x20) ++part->start;
    while (end > part->start && part->data[end - 1] <= 0x20) --end;
    part->length = end - part->start;
    const UChar *text = part->data + part->start;
    if (java_utf8_size(text, part->length) <= 128) return 1;
    UErrorCode error = U_ZERO_ERROR;
    UBreakIterator *iterator = ubrk_open(UBRK_CHARACTER, NULL, text, part->length, &error);
    if (!iterator || U_FAILURE(error)) { if (iterator) ubrk_close(iterator); return 0; }
    int32_t previous = ubrk_first(iterator), kept = 0, next;
    int64_t bytes = 0;
    while ((next = ubrk_next(iterator)) != UBRK_DONE) {
        int64_t addition = java_utf8_size(text + previous, next - previous);
        if (bytes + addition > 128) break;
        bytes += addition; kept = next; previous = next;
    }
    ubrk_close(iterator); part->length = kept;
    return 1;
}
static int cjkv_codepoint(UChar32 value) {
    if (value == 0x20 || u_hasBinaryProperty(value, UCHAR_IDEOGRAPHIC)) return 1;
    switch (ublock_getCode(value)) {
        case UBLOCK_CJK_UNIFIED_IDEOGRAPHS: case UBLOCK_CJK_UNIFIED_IDEOGRAPHS_EXTENSION_A:
        case UBLOCK_CJK_UNIFIED_IDEOGRAPHS_EXTENSION_B: case UBLOCK_CJK_COMPATIBILITY:
        case UBLOCK_CJK_COMPATIBILITY_FORMS: case UBLOCK_CJK_COMPATIBILITY_IDEOGRAPHS:
        case UBLOCK_CJK_COMPATIBILITY_IDEOGRAPHS_SUPPLEMENT: case UBLOCK_CJK_RADICALS_SUPPLEMENT:
        case UBLOCK_CJK_SYMBOLS_AND_PUNCTUATION: case UBLOCK_ENCLOSED_CJK_LETTERS_AND_MONTHS:
        case UBLOCK_KANGXI_RADICALS: case UBLOCK_IDEOGRAPHIC_DESCRIPTION_CHARACTERS:
        case UBLOCK_HIRAGANA: case UBLOCK_KATAKANA: case UBLOCK_KATAKANA_PHONETIC_EXTENSIONS:
        case UBLOCK_HANGUL_JAMO: case UBLOCK_HANGUL_COMPATIBILITY_JAMO: case UBLOCK_HANGUL_SYLLABLES:
            return 1;
        default: return 0;
    }
}
static int cjkv_part(const NamePart *part) {
    const UChar *text = part->data + part->start;
    for (int32_t offset = 0; offset < part->length;) {
        UChar32 value; U16_NEXT(text, offset, part->length, value);
        if (!cjkv_codepoint(value)) return 0;
    }
    return 1;
}
static int text_property(napi_env env, napi_value result, const char *key, const UChar *text, size_t length) {
    napi_value value;
    return napi_create_string_utf16(env, (const char16_t *)text, length, &value) == napi_ok &&
        napi_set_named_property(env, result, key, value) == napi_ok;
}
static napi_value from_parts(napi_env env, napi_callback_info info) {
    size_t count = 2; napi_value args[2], result = NULL; NamePart given = {0}, family = {0};
    if (napi_get_cb_info(env, info, &count, args, NULL, NULL) != napi_ok || count != 2)
        return fail(env, "Two Signal profile name strings are required");
    if (!read_part(env, args[0], &given) || !read_part(env, args[1], &family) || !normalize(&given) || !normalize(&family)) {
        release(&given); release(&family); return fail(env, "Signal profile name normalization failed");
    }
    int is_cjkv = (given.length || family.length) && cjkv_part(&given) && cjkv_part(&family);
    UChar serialized[257] = {0}, joined[257] = {0};
    size_t serialized_length = 0, joined_length = 0;
    if (given.length) {
        memcpy(serialized, given.data + given.start, given.length * sizeof(UChar)); serialized_length = given.length;
        if (family.length) { ++serialized_length; memcpy(serialized + serialized_length, family.data + family.start, family.length * sizeof(UChar)); serialized_length += family.length; }
    }
    const NamePart *first = is_cjkv ? &family : &given, *second = is_cjkv ? &given : &family;
    if (first->length) { memcpy(joined, first->data + first->start, first->length * sizeof(UChar)); joined_length = first->length; }
    if (second->length) { if (joined_length) joined[joined_length++] = 0x20; memcpy(joined + joined_length, second->data + second->start, second->length * sizeof(UChar)); joined_length += second->length; }
    napi_value flag, version; UVersionInfo number; char version_text[U_MAX_VERSION_STRING_LENGTH];
    u_getVersion(number); u_versionToString(number, version_text);
    int okay = napi_create_object(env, &result) == napi_ok &&
        text_property(env, result, "givenName", given.data + given.start, given.length) &&
        text_property(env, result, "familyName", family.data + family.start, family.length) &&
        text_property(env, result, "serializedName", serialized, serialized_length) &&
        text_property(env, result, "joinedName", joined, joined_length) &&
        napi_get_boolean(env, is_cjkv, &flag) == napi_ok && napi_set_named_property(env, result, "isCJKV", flag) == napi_ok &&
        napi_create_string_utf8(env, version_text, NAPI_AUTO_LENGTH, &version) == napi_ok && napi_set_named_property(env, result, "icuVersion", version) == napi_ok;
    release(&given); release(&family); memset(serialized, 0, sizeof(serialized)); memset(joined, 0, sizeof(joined));
    return okay ? result : fail(env, "Signal profile name result allocation failed");
}
static napi_value initialize(napi_env env, napi_value exports) {
    napi_property_descriptor property = {"fromParts", NULL, from_parts, NULL, NULL, NULL, napi_default, NULL};
    if (napi_define_properties(env, exports, 1, &property) != napi_ok) return NULL;
    return exports;
}
static napi_module module = {1, 0, NULL, initialize, "signal_profile_name", NULL, {0}};
__attribute__((constructor)) static void register_module(void) { napi_module_register(&module); }
