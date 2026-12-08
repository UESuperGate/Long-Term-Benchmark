import { WikipediaApp } from '../WikipediaApp';
import { HostedActivity, ShownDialog } from '../sdk/Sdk';

export interface HostedDialog extends ShownDialog {
  getHostActivity(): HostedActivity | null;
}

export class ExclusiveBottomSheetPresenter {
  static show(dialog: ShownDialog): void {
    const shown = WikipediaApp.instance().dialogs.shown();
    if (shown !== null) {
      WikipediaApp.instance().dialogs.dismiss(shown);
    }
    WikipediaApp.instance().dialogs.show(dialog);
  }

  static getCurrentBottomSheet(activity: HostedActivity | null = null): ShownDialog | null {
    const current = WikipediaApp.instance().dialogs.shown();
    if (current === null) {
      return null;
    }
    if (activity === null) {
      return current;
    }
    const maybeHosted = current as Object as HostedDialog;
    if (typeof maybeHosted.getHostActivity === 'function') {
      const owner = maybeHosted.getHostActivity();
      if (owner !== null && owner !== activity) {
        return null;
      }
    }
    return current;
  }

  static dismiss(dialog: ShownDialog): void {
    WikipediaApp.instance().dialogs.dismiss(dialog);
  }
}
