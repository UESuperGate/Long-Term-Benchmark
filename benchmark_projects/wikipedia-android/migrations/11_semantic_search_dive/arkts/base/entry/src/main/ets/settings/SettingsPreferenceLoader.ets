import { PreferencesXml } from './Preference';
import { SettingsFragment } from './SettingsFragment';

export class SettingsPreferenceLoader {
  private fragment: SettingsFragment;

  constructor(fragment: SettingsFragment) {
    this.fragment = fragment;
  }

  loadPreferences(): void {
    this.fragment.preferences = PreferencesXml.inflate();
  }
}
