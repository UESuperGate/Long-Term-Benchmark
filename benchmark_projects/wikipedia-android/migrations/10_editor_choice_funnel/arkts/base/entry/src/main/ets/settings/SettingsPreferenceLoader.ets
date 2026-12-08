/* Port of settings/SettingsPreferenceLoader.kt (r/50600), reduced to the preferences of this slice. */
import { Preference, PreferencesXml } from './Preference';
import { PreferenceKeys } from './PreferenceKeys';

export interface PreferenceScreenHolder {
  preferences: Preference[];
}

export class SettingsPreferenceLoader {
  private fragment: PreferenceScreenHolder;

  constructor(fragment: PreferenceScreenHolder) {
    this.fragment = fragment;
  }

  private findPreference(key: string): Preference {
    const found = this.fragment.preferences.find((it: Preference) => it.key === key);
    if (found === undefined) {
      throw new Error(`missing preference ${key}`);
    }
    return found;
  }

  loadPreferences(): void {
    this.fragment.preferences = PreferencesXml.inflate();
    this.findPreference(PreferenceKeys.SYNC_READING_LISTS).summary = null;
    this.findPreference('selectedAppIcon').isVisible = false;
  }
}
