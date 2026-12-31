import resourceManager from '@ohos.resourceManager';
import {
  WPPermissionDeniedMessageFormatter,
  WPPermissionDeniedMessageParts,
  WPPermissionUtilsDialogPendingAction
} from '../model/WPPermissionUtilsDialog/WPPermissionUtilsDialogTypes';

@ObservedV2
export class WPPermissionUtilsDialogViewModel {
  @Trace pendingAction: WPPermissionUtilsDialogPendingAction = WPPermissionUtilsDialogPendingAction.NONE;
  @Trace message: WPPermissionDeniedMessageParts = new WPPermissionDeniedMessageParts();

  bindPermissionLabel(
    permissionLabel: ResourceStr,
    manager: resourceManager.ResourceManager | undefined
  ): void {
    if (manager === undefined) {
      this.message = new WPPermissionDeniedMessageParts();
      return;
    }
    this.message = WPPermissionDeniedMessageFormatter.format(manager, permissionLabel);
  }

  consumePendingAction(): WPPermissionUtilsDialogPendingAction {
    const action = this.pendingAction;
    this.pendingAction = WPPermissionUtilsDialogPendingAction.NONE;
    return action;
  }

  onNotNowPressed(): void {
    this.pendingAction = WPPermissionUtilsDialogPendingAction.DISMISS;
  }

  onEditPermissionsPressed(): void {
    this.pendingAction = WPPermissionUtilsDialogPendingAction.OPEN_APP_SETTINGS;
  }
}