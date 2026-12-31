import { BackupKeySaveErrorKind, BackupKeySaveErrorState, BackupKeySaveState } from '../model/ForgotBackupKeyPage/BackupKeySaveState';

@ObservedV2
export class ForgotBackupKeyPageViewModel {
  // TODO(data-layer): read SignalStore.account.accountEntropyPool.displayValue.
  @Trace backupKey: string =
    'ABCD1234EFGH5678IJKL9012MNOP3456QRST7890UVWX1234YZAB5678CDEF9012GHIJ';

  @Trace keySaveState: BackupKeySaveState = null;

  @Trace showExitBackupDialog: boolean = false;

  @Trace showSaveSuccessMessage: boolean = false;

  // TODO(data-layer): mirror SignalCredentialManager.isSupported(context).
  readonly passwordManagerSupported: boolean = true;

  readonly canOpenPasswordManagerSettings: boolean = true;

  formattedBackupKey(): string {
    const chunks: string[] = [];
    for (let i = 0; i < this.backupKey.length; i += 4) {
      chunks.push(this.backupKey.substring(i, i + 4));
    }
    return chunks.join('  ');
  }

  subtitleResource(): Resource {
  // TODO(data-layer): when SignalStore.backup.newLocalBackupsEnabled use MessageBackupsKeyRecordScreen__this_key_is_the_same_as_your_on_device_recovery_key.
    return $r('app.string.MessageBackupsKeyRecordScreen__this_key_is_required_to_recover');
  }

  onBackupKeySaveRequested(): void {
    this.keySaveState = 'requesting_confirmation';
  }

  onBackupKeySaveConfirmed(): void {
    this.keySaveState = 'awaiting_credential_manager';
    // TODO(data-layer): invoke credential / password-manager save; onBackupKeySaveCompleted drives success or onBackupKeySaveError.
    this.onBackupKeySaveSuccess();
  }

  onBackupKeySaveStateCleared(): void {
    this.keySaveState = null;
  }

  onBackupKeySaveUserCanceled(): void {
    this.keySaveState = null;
  }

  onBackupKeySaveSuccess(): void {
    this.keySaveState = 'success';
    this.showSaveSuccessMessage = true;
    this.onBackupKeySaveStateCleared();
  }

  onBackupKeySaveError(errorType: BackupKeySaveErrorKind): void {
    const errorState: BackupKeySaveErrorState = { kind: 'error', errorType };
    this.keySaveState = errorState;
  }

  copyKeyRequested(): void {
    // TODO(data-layer): Util.copyToClipboardSensitive — wired at integration with pasteboard.
  }
}