import { i18n } from '@kit.LocalizationKit';

/** Mirrors Locale deprecated ISO codes patched in RestClientUtils.getRestLocaleParams. */
const DEPRECATED_LANGUAGE_PATCH: Record<string, string> = {
  'iw': 'he',
  'in': 'id',
  'ji': 'yi'
};

export function patchDeviceLanguageCode(languageCode: string): string {
  const normalized = languageCode.trim();
  if (normalized.length === 0) {
    return normalized;
  }
  const base = normalized.split(/[-_]/)[0].toLowerCase();
  const patched = DEPRECATED_LANGUAGE_PATCH[base];
  if (patched !== undefined) {
    if (normalized.includes('-') || normalized.includes('_')) {
      const suffix = normalized.substring(base.length);
      return `${patched}${suffix}`;
    }
    return patched;
  }
  return normalized;
}

/** Equivalent to LanguageUtils.getPatchedCurrentDeviceLanguage for REST locale params. */
export function getPatchedCurrentDeviceLanguage(): string {
  try {
    const raw = i18n.System.getSystemLanguage();
    return patchDeviceLanguageCode(raw);
  } catch (_e) {
    return '';
  }
}

/** RestClientUtils.getRestLocaleParams — legacy v1 uses `locale` only. */
export function getRestLocaleParams(): Record<string, string> {
  const language = getPatchedCurrentDeviceLanguage();
  if (language.length === 0) {
    return {};
  }
  return { 'locale': language };
}