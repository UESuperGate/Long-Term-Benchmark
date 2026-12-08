/* Port of settings/Prefs.kt (r/50610), reduced to the preferences of this slice. */
import { WikipediaApp } from '../WikipediaApp';
import { EDITOR_CHOICE_VE } from '../edit/EditorChoiceDialog';
import { PrefsIo } from '../sdk/Sdk';
import { PreferenceKeys } from './PreferenceKeys';

function io(): PrefsIo {
  return WikipediaApp.instance().prefsIo;
}

export class Prefs {
  static get totalAnonDescriptionsEdited(): number {
    return io().getInt(PreferenceKeys.TOTAL_ANON_DESCRIPTIONS_EDITED, 0);
  }

  static set totalAnonDescriptionsEdited(value: number) {
    io().setInt(PreferenceKeys.TOTAL_ANON_DESCRIPTIONS_EDITED, value);
  }

  static get autoShowEditNotices(): boolean {
    return io().getBoolean(PreferenceKeys.AUTO_SHOW_EDIT_NOTICES, true);
  }

  static set autoShowEditNotices(value: boolean) {
    io().setBoolean(PreferenceKeys.AUTO_SHOW_EDIT_NOTICES, value);
  }

  static get isReadingListSyncEnabled(): boolean {
    return io().getBoolean(PreferenceKeys.SYNC_READING_LISTS, false);
  }

  static set isReadingListSyncEnabled(enabled: boolean) {
    io().setBoolean(PreferenceKeys.SYNC_READING_LISTS, enabled);
  }

  static get editTypingSuggestions(): boolean {
    return io().getBoolean(PreferenceKeys.EDIT_TYPING_SUGGESTIONS, true);
  }

  static set editTypingSuggestions(value: boolean) {
    io().setBoolean(PreferenceKeys.EDIT_TYPING_SUGGESTIONS, value);
  }

  static get editorModeChoice(): number {
    return io().getInt(PreferenceKeys.EDITOR_MODE_CHOICE, EDITOR_CHOICE_VE);
  }

  static set editorModeChoice(value: number) {
    io().setInt(PreferenceKeys.EDITOR_MODE_CHOICE, value);
  }

  static get editorModeChoiceShowDialog(): boolean {
    return io().getBoolean(PreferenceKeys.EDITOR_MODE_CHOICE_SHOW_DIALOG, true);
  }

  static set editorModeChoiceShowDialog(value: boolean) {
    io().setBoolean(PreferenceKeys.EDITOR_MODE_CHOICE_SHOW_DIALOG, value);
  }
}
