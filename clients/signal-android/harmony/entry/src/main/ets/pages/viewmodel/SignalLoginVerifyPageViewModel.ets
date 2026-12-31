@ObservedV2
export class SignalLoginVerifyPageViewModel {
  @Trace accountId: string = '';
  @Trace recoveryKey: string = '';
  @Trace revealed: boolean = false;

  setAccountId(value: string): void {
    this.accountId = value.replace(/[\s-]/g, '').toLowerCase().slice(0, 32);
  }

  setRecoveryKey(value: string): void {
    this.recoveryKey = value.slice(0, 64);
  }

  canContinue(): boolean {
    // TODO(data-layer): use AccountEntropyPool validation and the authenticated account store.
    return this.accountId.length === 32 && /^[0-9a-f]+$/.test(this.accountId) && this.recoveryKey.length === 64;
  }
}
