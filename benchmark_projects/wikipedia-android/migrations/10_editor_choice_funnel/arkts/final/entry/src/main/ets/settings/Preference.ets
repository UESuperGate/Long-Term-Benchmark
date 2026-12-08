/* Stand-in for the preference framework: the preferences of res/xml/preferences.xml (r/50610) shown by the settings screen. */
import { PreferenceKeys } from './PreferenceKeys';

export type PreferenceClickListener = (preference: Preference) => boolean;

export class Preference {
  key: string;
  title: string;
  isVisible: boolean = true;
  summary: string | null = null;
  onPreferenceClickListener: PreferenceClickListener | null = null;

  constructor(key: string, title: string) {
    this.key = key;
    this.title = title;
  }

  performClick(): void {
    if (this.onPreferenceClickListener !== null) {
      this.onPreferenceClickListener(this);
    }
  }
}

export class PreferencesXml {
  /** The general preferences, in screen order. */
  static inflate(): Preference[] {
    return [
      new Preference(PreferenceKeys.SYNC_READING_LISTS, 'preference_title_sync_reading_lists_from_account'),
      new Preference('appThemeChooser', 'preference_title_app_theme'),
      new Preference(PreferenceKeys.EDITOR_MODE_CHOICE, 'editor_select_title_settings_screen'),
      new Preference('selectedAppIcon', 'settings_app_icon_title')
    ];
  }
}
