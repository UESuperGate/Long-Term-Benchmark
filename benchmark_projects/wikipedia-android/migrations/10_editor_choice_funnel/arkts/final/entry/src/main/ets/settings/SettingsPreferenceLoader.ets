/* Port of settings/SettingsPreferenceLoader.kt (r/50610), reduced to the preferences of this slice. */
import { EDITOR_CHOICE_VE, showEditorChoiceDialog } from '../edit/EditorChoiceDialog';
import { Preference, PreferencesXml } from './Preference';
import { PreferenceKeys } from './PreferenceKeys';
import { Prefs } from './Prefs';
import { RemoteConfig } from './RemoteConfig';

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
    const editorPref = this.findPreference(PreferenceKeys.EDITOR_MODE_CHOICE);
    const isVisualEditorEnabled = this.updateVisualEditorPreference(editorPref);
    if (isVisualEditorEnabled) {
      editorPref.onPreferenceClickListener = (prefs: Preference): boolean => {
        showEditorChoiceDialog(true, (editorChoice: number, dontShowAgain: boolean) => {
          Prefs.editorModeChoice = editorChoice;
          prefs.summary = editorChoice === EDITOR_CHOICE_VE ? 'editor_select_dialog_ve_title' : 'editor_select_dialog_source_title';
        });
        return true;
      };
    }
    this.findPreference('selectedAppIcon').isVisible = false;
  }

  updateVisualEditorPreference(visualEditorPref: Preference | null = null): boolean {
    const pref = visualEditorPref ?? this.findPreference(PreferenceKeys.EDITOR_MODE_CHOICE);
    const android = RemoteConfig.config().androidv1;
    const isVisualEditorEnabled = android !== null && android.visualEditorEnabled === true;
    if (!isVisualEditorEnabled) {
      pref.isVisible = false;
      return false;
    }
    pref.isVisible = true;
    pref.summary = Prefs.editorModeChoice === EDITOR_CHOICE_VE ? 'editor_select_dialog_ve_title' : 'editor_select_dialog_source_title';
    return true;
  }
}
