import {
  LOCALE_QUERY_PARAM,
  UNDERSCORE_LOCALE_QUERY_PARAM,
  WPCOM_V2_PATH_PREFIX,
  WPCOM_V3_PATH_PREFIX
} from './WpNetworkConstants';
import { getPatchedCurrentDeviceLanguage } from './LanguageUtils';

/** WPComRestClientUtils.getLocaleParamName */
export function getLocaleParamName(url: string): string {
  if (url.includes(WPCOM_V2_PATH_PREFIX) || url.includes(WPCOM_V3_PATH_PREFIX)) {
    return UNDERSCORE_LOCALE_QUERY_PARAM;
  }
  return LOCALE_QUERY_PARAM;
}

export function appendLocaleQuery(url: string, existingQuery?: Record<string, string>): Record<string, string> {
  const merged: Record<string, string> = {};
  if (existingQuery !== undefined) {
    const keys = Object.keys(existingQuery);
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      merged[k] = existingQuery[k];
    }
  }
  const paramName = getLocaleParamName(url);
  if (merged[paramName] === undefined || merged[paramName].length === 0) {
    const language = getPatchedCurrentDeviceLanguage();
    if (language.length > 0) {
      merged[paramName] = language;
    }
  }
  return merged;
}