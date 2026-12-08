import { Preference } from './Preference';
import { SettingsPreferenceLoader } from './SettingsPreferenceLoader';

export class SettingsFragment {
  preferences: Preference[] = [];
  private preferenceLoader: SettingsPreferenceLoader;

  constructor() {
    this.preferenceLoader = new SettingsPreferenceLoader(this);
  }

  onCreate(): void {
    this.preferenceLoader.loadPreferences();
  }

  onResume(): void {
    // base has no semantic search preference updates
  }

  findPreference(key: string): Preference | null {
    for (let i = 0; i < this.preferences.length; i++) {
      if (this.preferences[i].key === key) {
        return this.preferences[i];
      }
    }
    return null;
  }
}
