/*
 * Port of edit/EditorChoiceDialog.kt (r/50610). The Compose content (EditorChoiceContent and its remembered state) is
 * kept as EditorChoiceContent; string resources are replaced by their resource names.
 */
import { WikipediaApp } from '../WikipediaApp';
import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { Instrument, ShownDialog } from '../sdk/Sdk';
import { Prefs } from '../settings/Prefs';

export const EDITOR_CHOICE_VE: number = 0;
export const EDITOR_CHOICE_SOURCE: number = 1;

export class EditorChoiceDialogConfig {
  dialogTitle: string;
  confirmButtonText: string;
  isInSettingsScreen: boolean;

  constructor(dialogTitle: string, confirmButtonText: string, isInSettingsScreen: boolean) {
    this.dialogTitle = dialogTitle;
    this.confirmButtonText = confirmButtonText;
    this.isInSettingsScreen = isInSettingsScreen;
  }
}

function instrument(): Instrument {
  return TestKitchenAdapter.client().getInstrument('apps-editing');
}

export type EditorChoiceResult = (editorChoice: number, dontShowAgain: boolean) => void;

export function showEditorChoiceDialog(isSettingsScreen: boolean, onResult: EditorChoiceResult): void {
  let dialogConfig: EditorChoiceDialogConfig;
  if (isSettingsScreen) {
    instrument().submitInteraction('click', 'settings', 'editing_method');
    dialogConfig = new EditorChoiceDialogConfig('editor_select_title_settings_screen', 'editor_select_save_btn_settings_screen', true);
  } else {
    instrument().submitInteraction('impression', 'edit_choice_select');
    dialogConfig = new EditorChoiceDialogConfig('editor_select_dialog_title', 'editor_select_dialog_continue', false);
  }

  const dialog: EditorChoiceContent = new EditorChoiceContent(Prefs.editorModeChoice, dialogConfig,
    () => {
      if (!isSettingsScreen) {
        instrument().submitInteraction('click', 'edit_choice_select', 'edit_choice_cancel');
      } else {
        instrument().submitInteraction('click', 'settings', 'cancel_editing_button');
      }
      WikipediaApp.instance().dialogs.dismiss(dialog);
    },
    (editorChoice: number, dontShowAgain: boolean) => {
      if (!isSettingsScreen) {
        const context: Record<string, Object> = {
          'edit_choice': editorChoice === EDITOR_CHOICE_VE ? 'visual' : 'source',
          'is_default': dontShowAgain
        };
        instrument().submitInteraction('click', 'edit_choice_select', 'edit_choice_submit', context);
      } else {
        instrument().submitInteraction('click', 'settings', editorChoice === EDITOR_CHOICE_VE ? 'visual_editing' : 'source_editing');
      }
      onResult(editorChoice, dontShowAgain);
      WikipediaApp.instance().dialogs.dismiss(dialog);
    });
  WikipediaApp.instance().dialogs.show(dialog);
}

/** The dialog content: two editor options (radio group), the "don't show again" checkbox outside settings, and buttons. */
export class EditorChoiceContent implements ShownDialog {
  dialogConfigData: EditorChoiceDialogConfig;
  selectedEditor: number;
  dontShowAgain: boolean = false;
  private onCancel: () => void;
  private onConfirm: EditorChoiceResult;

  constructor(initialChoice: number, dialogConfigData: EditorChoiceDialogConfig, onCancel: () => void,
    onConfirm: EditorChoiceResult) {
    this.selectedEditor = initialChoice;
    this.dialogConfigData = dialogConfigData;
    this.onCancel = onCancel;
    this.onConfirm = onConfirm;
  }

  dialogKind(): string {
    return 'editorChoice';
  }

  showsDontShowAgain(): boolean {
    return !this.dialogConfigData.isInSettingsScreen;
  }

  /** The visual editor option shows an "open in new" icon outside settings. */
  shouldShowOpenInNewIcon(): boolean {
    return !this.dialogConfigData.isInSettingsScreen;
  }

  selectEditor(choice: number): void {
    this.selectedEditor = choice;
  }

  toggleDontShowAgain(): void {
    if (this.showsDontShowAgain()) {
      this.dontShowAgain = !this.dontShowAgain;
    }
  }

  clickCancel(): void {
    this.onCancel();
  }

  clickConfirm(): void {
    this.onConfirm(this.selectedEditor, this.dontShowAgain);
  }
}
