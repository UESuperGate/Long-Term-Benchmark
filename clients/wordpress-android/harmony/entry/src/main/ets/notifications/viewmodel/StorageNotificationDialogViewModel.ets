import {
  StorageNotificationDialogConfig,
  StorageNotificationPendingAction
} from '../model/StorageNotificationDialog/StorageNotificationDialogTypes';

@ObservedV2
export class StorageNotificationDialogViewModel {
  @Trace isInternalStorageSettingsResolved: boolean = false;
  @Trace pendingAction: StorageNotificationPendingAction = StorageNotificationPendingAction.NONE;

  private sourceDescription: string = 'editor';
  private hasTrackedShown: boolean = false;
  private dismissedByButton: boolean = false;

  start(config: StorageNotificationDialogConfig): void {
    this.isInternalStorageSettingsResolved = config.isInternalStorageSettingsResolved;
    this.sourceDescription = config.sourceDescription;
    this.pendingAction = StorageNotificationPendingAction.NONE;
    this.dismissedByButton = false;
    if (!this.hasTrackedShown) {
      this.trackEvent('STORAGE_WARNING_SHOWN');
      this.hasTrackedShown = true;
    }
  }

  consumePendingAction(): StorageNotificationPendingAction {
    const action = this.pendingAction;
    this.pendingAction = StorageNotificationPendingAction.NONE;
    return action;
  }

  onPositiveClick(): void {
    this.dismissedByButton = true;
    this.trackEvent('STORAGE_WARNING_ACKNOWLEDGED');
    if (this.isInternalStorageSettingsResolved) {
      this.pendingAction = StorageNotificationPendingAction.DISMISS_AND_OPEN_STORAGE_SETTINGS;
    } else {
      this.pendingAction = StorageNotificationPendingAction.DISMISS;
    }
  }

  onDontShowAgainClick(): void {
    this.dismissedByButton = true;
    this.persistShouldShowStorageWarning(false);
    this.trackEvent('STORAGE_WARNING_DONT_SHOW_AGAIN');
    this.pendingAction = StorageNotificationPendingAction.DISMISS;
  }

  onNegativeClick(): void {
    this.dismissedByButton = true;
    this.trackEvent('STORAGE_WARNING_CANCELED');
    this.pendingAction = StorageNotificationPendingAction.DISMISS;
  }

  /** Android DialogFragment.onCancel — back / outside cancel without a button. */
  onDialogCanceled(): void {
    if (!this.dismissedByButton) {
      this.trackEvent('STORAGE_WARNING_CANCELED');
    }
  }

  okButtonLabel(): Resource {
    if (this.isInternalStorageSettingsResolved) {
      return $r('app.string.storage_utils_dialog_ok_button');
    }
    return $r('app.string.ok');
  }

  private persistShouldShowStorageWarning(_shouldShow: boolean): void {
    // TODO(data-layer): AppPrefs.setShouldShowStorageWarning(_shouldShow)
  }

  private trackEvent(_statName: string): void {
    // TODO(data-layer): AnalyticsUtils.trackStorageWarningDialogEvent with source + isStorageSettingsResolved
  }
}