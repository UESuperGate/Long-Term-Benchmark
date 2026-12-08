/* Port of settings/SettingsFragment.kt (r/50610), reduced to creating and resuming the preferences. */
import { Preference } from './Preference';
import { PreferenceScreenHolder, SettingsPreferenceLoader } from './SettingsPreferenceLoader';

export class SettingsFragment implements PreferenceScreenHolder {
  preferences: Preference[] = [];
  private preferenceLoader: SettingsPreferenceLoader;

  constructor() {
    this.preferenceLoader = new SettingsPreferenceLoader(this);
  }

  onCreate(): void {
    this.preferenceLoader.loadPreferences();
  }

  onResume(): void {
    this.preferenceLoader.updateVisualEditorPreference();
  }

  findPreference(key: string): Preference | null {
    return this.preferences.find((it: Preference) => it.key === key) ?? null;
  }
}
