@ObservedV2
export class PassphrasePromptPageViewModel {
  // TODO(data-layer): Bind the screen-lock preference and authentication service.
  @Trace screenLockEnabled: boolean = false;
  @Trace passphrase: string = '';
  @Trace showPassword: boolean = false;
  // STATE-CONST: The platform authentication callback has not yet been integrated.
  authenticationFailed: boolean = false;

  setScreenLockEnabled(enabled: boolean): void {
    this.screenLockEnabled = enabled;
  }

  toggleVisibility(): void {
    this.showPassword = !this.showPassword;
  }

  submitPassphrase(): void {
    // TODO(data-layer): Delegate authentication without retaining the secret.
    this.passphrase = '';
  }

  requestDeviceUnlock(): void {
    // TODO(data-layer): Request device authentication and reflect its result.
  }
}
