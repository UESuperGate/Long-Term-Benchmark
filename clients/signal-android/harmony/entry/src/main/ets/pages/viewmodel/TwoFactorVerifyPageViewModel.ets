@ObservedV2
export class TwoFactorVerifyPageViewModel {
  // TODO(data-layer): load the account's enrolled methods and update this state.
  @Trace step: string = 'loading';
  // STATE-CONST: Enrolled methods are not available until repository integration.
  @Trace hasAuthenticatorApp: boolean = false;
  @Trace canReturnToMethodChoice: boolean = false;
  // STATE-CONST: Verification requests are not available until repository integration.
  @Trace submitting: boolean = false;
  @Trace codeError: string = '';
  @Trace dialog: string = '';
  @Trace code: string = '';

  selectAuthenticator(): void {
    this.canReturnToMethodChoice = true;
    this.step = 'code';
  }

  back(): boolean {
    if (this.step === 'code' && this.canReturnToMethodChoice) {
      this.code = '';
      this.codeError = '';
      this.step = 'choice';
      return true;
    }
    return false;
  }
}
