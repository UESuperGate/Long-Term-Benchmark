import { WikipediaApp } from '../WikipediaApp';
import { ShownDialog } from '../sdk/Sdk';

export class ExclusiveBottomSheetPresenter {
  static show(dialog: ShownDialog): void {
    const shown = WikipediaApp.instance().dialogs.shown();
    if (shown !== null) {
      WikipediaApp.instance().dialogs.dismiss(shown);
    }
    WikipediaApp.instance().dialogs.show(dialog);
  }

  static getCurrentBottomSheet(): ShownDialog | null {
    return WikipediaApp.instance().dialogs.shown();
  }

  static dismiss(dialog: ShownDialog): void {
    WikipediaApp.instance().dialogs.dismiss(dialog);
  }
}
