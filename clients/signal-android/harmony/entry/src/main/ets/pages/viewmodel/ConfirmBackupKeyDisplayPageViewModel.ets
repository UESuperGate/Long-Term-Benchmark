import {
  formatBackupKeyChunks,
  isBackupKeyMatch,
  normalizeEnteredKey,
  shouldShowIncorrectKeyError
} from '../model/ConfirmBackupKeyDisplayPage/AccountEntropyPoolUtils';

@ObservedV2
export class ConfirmBackupKeyDisplayPageViewModel {
  // TODO(data-layer): read SignalStore.account.accountEntropyPool.displayValue.
  @Trace backupKey: string =
    'ABCD1234EFGH5678IJKL9012MNOP3456QRST7890UVWX1234YZAB5678CDEF9012GHIJ';

  @Trace enteredBackupKey: string = '';

  @Trace showError: boolean = false;

  @Trace showSafetySheet: boolean = false;

  @Trace bottomBarElevated: boolean = false;

  isBackupKeyValid(): boolean {
    return isBackupKeyMatch(this.enteredBackupKey, this.backupKey);
  }

  onEnteredKeyChange(raw: string): void {
    this.enteredBackupKey = normalizeEnteredKey(raw);
    this.showError = shouldShowIncorrectKeyError(this.enteredBackupKey, this.backupKey);
  }

  displayEnteredKey(): string {
    return formatBackupKeyChunks(this.enteredBackupKey);
  }

  openSafetySheet(): void {
    if (this.isBackupKeyValid()) {
      this.showSafetySheet = true;
    }
  }

  onSheetDismissed(): void {
    this.showSafetySheet = false;
    // TODO(data-layer): SignalStore.backup.lastVerifyKeyTime = System.currentTimeMillis()
  }

  onSheetContinue(): void {
    this.showSafetySheet = false;
    // TODO(data-layer): update backup verify flags per ConfirmBackupKeyDisplayFragment.kt:22-24
  }

  onScrollForwardAvailable(canScrollForward: boolean): void {
    this.bottomBarElevated = canScrollForward;
  }
}