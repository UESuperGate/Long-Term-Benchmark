import { WikipediaApp } from '../WikipediaApp';
import { Cancellable, Task } from '../sdk/Sdk';

export class PrefsIoUtil {
  static getInt(key: string, defaultValue: number): number {
    return WikipediaApp.instance().prefsIo.getInt(key, defaultValue);
  }

  static setInt(key: string, value: number): void {
    WikipediaApp.instance().prefsIo.setInt(key, value);
  }

  static getBoolean(key: string, defaultValue: boolean): boolean {
    return WikipediaApp.instance().prefsIo.getBoolean(key, defaultValue);
  }

  static setBoolean(key: string, value: boolean): void {
    WikipediaApp.instance().prefsIo.setBoolean(key, value);
  }

  static getString(key: string, defaultValue: string | null): string | null {
    return WikipediaApp.instance().prefsIo.getString(key, defaultValue);
  }

  static setString(key: string, value: string | null): void {
    WikipediaApp.instance().prefsIo.setString(key, value);
  }
}

export class PreferenceKeys {
  static readonly SYNC_READING_LISTS: string = 'syncReadingLists';
  static readonly SEMANTIC_SEARCH_ENABLED: string = 'semanticSearchEnabled';
  static readonly SEMANTIC_SEARCH_FIRST_USE: string = 'semanticSearchFirstUse';
  static readonly SEMANTIC_SEARCH_OVERRIDE_LANGUAGE: string = 'semanticSearchOverrideSupportedLanguage';
  static readonly SEMANTIC_SEARCH_IS_TEST_ACTIVE: string = 'semanticSearchIsTestActive';
  static readonly SEMANTIC_SEARCH_SETTINGS_CATEGORY: string = 'semanticSearchSettingsCategory';
}

export class Prefs {
  static appInstallId(): string {
    return WikipediaApp.instance().appInstallID;
  }

  static isSemanticSearchEnabled(): boolean {
    return PrefsIoUtil.getBoolean(PreferenceKeys.SEMANTIC_SEARCH_ENABLED, true);
  }

  static setSemanticSearchEnabled(value: boolean): void {
    PrefsIoUtil.setBoolean(PreferenceKeys.SEMANTIC_SEARCH_ENABLED, value);
  }

  static isSemanticSearchFirstUse(): boolean {
    return PrefsIoUtil.getBoolean(PreferenceKeys.SEMANTIC_SEARCH_FIRST_USE, true);
  }

  static setSemanticSearchFirstUse(value: boolean): void {
    PrefsIoUtil.setBoolean(PreferenceKeys.SEMANTIC_SEARCH_FIRST_USE, value);
  }

  static semanticSearchLanguageOverride(): boolean {
    return PrefsIoUtil.getBoolean(PreferenceKeys.SEMANTIC_SEARCH_OVERRIDE_LANGUAGE, false);
  }

  static setSemanticSearchLanguageOverride(value: boolean): void {
    PrefsIoUtil.setBoolean(PreferenceKeys.SEMANTIC_SEARCH_OVERRIDE_LANGUAGE, value);
  }

  static semanticSearchIsTestActive(): boolean {
    return PrefsIoUtil.getBoolean(PreferenceKeys.SEMANTIC_SEARCH_IS_TEST_ACTIVE, false);
  }

  static setSemanticSearchIsTestActive(value: boolean): void {
    PrefsIoUtil.setBoolean(PreferenceKeys.SEMANTIC_SEARCH_IS_TEST_ACTIVE, value);
  }

  static observeKeys(keys: string[], listener: Task): Cancellable {
    return WikipediaApp.instance().prefsIo.observeKeys(keys, listener);
  }
}
