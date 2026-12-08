import { PreferenceKeys, PrefsIoUtil } from './Prefs';

export type PreferenceClickListener = (preference: Preference) => boolean;
export type PreferenceChangeListener = (preference: Preference, newValue: Object) => boolean;

export class Preference {
  readonly key: string;
  isVisible: boolean;
  summary: string | null;
  isChecked: boolean = false;
  onPreferenceClickListener: PreferenceClickListener | null = null;
  onPreferenceChangeListener: PreferenceChangeListener | null = null;

  constructor(key: string, isVisible: boolean = true, summary: string | null = null) {
    this.key = key;
    this.isVisible = isVisible;
    this.summary = summary;
  }

  performClick(): boolean {
    if (this.onPreferenceClickListener !== null) {
      return this.onPreferenceClickListener(this);
    }
    return false;
  }
}

export class SwitchPreference extends Preference {
  constructor(key: string, defaultValue: boolean = false) {
    super(key, true, null);
    this.isChecked = defaultValue;
  }

  setCheckedValue(newValue: boolean): void {
    const allowed = this.onPreferenceChangeListener !== null
      ? this.onPreferenceChangeListener(this, newValue as Object)
      : true;
    if (allowed) {
      this.isChecked = newValue;
      PrefsIoUtil.setBoolean(this.key, newValue);
    }
  }
}

export class PreferencesXml {
  static inflate(): Preference[] {
    return [
      new Preference(PreferenceKeys.SEMANTIC_SEARCH_SETTINGS_CATEGORY),
      new SwitchPreference(PreferenceKeys.SEMANTIC_SEARCH_ENABLED, true),
      new Preference(PreferenceKeys.SYNC_READING_LISTS)
    ];
  }
}
