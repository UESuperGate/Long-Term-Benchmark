import { WPMediaUtilsDialogPendingAction } from '../model/WPMediaUtilsDialog/WPMediaUtilsDialogTypes';

/**
 * WPMediaUtils.showSDCardRequiredDialog — positive OK only dismisses (WPMediaUtils.java:327-337).
 */
@ObservedV2
export class WPMediaUtilsDialogViewModel {
  @Trace pendingAction: WPMediaUtilsDialogPendingAction = WPMediaUtilsDialogPendingAction.NONE;

  consumePendingAction(): WPMediaUtilsDialogPendingAction {
    const action = this.pendingAction;
    this.pendingAction = WPMediaUtilsDialogPendingAction.NONE;
    return action;
  }

  onOkPressed(): void {
    this.pendingAction = WPMediaUtilsDialogPendingAction.DISMISS;
  }
}