/** Android StorageUtilsProvider companion DIALOG_FRAGMENT_TAG. */
export const STORAGE_NOTIFICATION_DIALOG_TAG: string = 'storage-utils-dialog-fragment';

export class StorageNotificationDialogConfig {
  isInternalStorageSettingsResolved: boolean = false;
  sourceDescription: string = 'editor';

  constructor(isInternalStorageSettingsResolved: boolean, sourceDescription: string) {
    this.isInternalStorageSettingsResolved = isInternalStorageSettingsResolved;
    this.sourceDescription = sourceDescription;
  }
}

export enum StorageNotificationPendingAction {
  NONE = 'NONE',
  DISMISS = 'DISMISS',
  DISMISS_AND_OPEN_STORAGE_SETTINGS = 'DISMISS_AND_OPEN_STORAGE_SETTINGS'
}