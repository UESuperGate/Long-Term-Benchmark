import { TwoFactorVerifyPageViewModel } from './viewmodel/TwoFactorVerifyPageViewModel';

@Builder
export function TwoFactorVerifyPageBuilder() {
  TwoFactorVerifyPage()
}

@ComponentV2
export struct TwoFactorVerifyPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: TwoFactorVerifyPageViewModel = new TwoFactorVerifyPageViewModel();

  @Builder
  private heading() {
    Text($r('app.string.TwoFactorVerifyScreen__two_factor_authentication'))
      .fontSize(28).width('100%')
  }

  @Builder
  private choice() {
    Column({ space: 12 }) {
      Blank().height(40)
      this.heading()
      Text($r('app.string.TwoFactorVerifyScreen__choose_a_method_below_to_verify_your_account'))
        .fontSize(16).margin({ top: 4, bottom: 28 })
      Column() {
        Text($r('app.string.TwoFactorVerifyScreen__passkey')).fontSize(16)
        Text($r('app.string.TwoFactorVerifyScreen__tap_to_use_your_device_biometrics_or_fido2_passkey')).fontSize(14)
      }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
      .onClick(() => {
        // TODO(data-layer): request a fresh challenge and invoke the device passkey provider.
        this.vm.dialog = 'passkey';
      })
      if (this.vm.hasAuthenticatorApp) {
        Column() {
          Text($r('app.string.TwoFactorVerifyScreen__authenticator_app')).fontSize(16)
          Text($r('app.string.TwoFactorVerifyScreen__enter_a_one_time_code_generated_by_your_authenticator_app')).fontSize(14)
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
        .onClick(() => this.vm.selectAuthenticator())
      }
      Blank().height(24)
    }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 24, right: 24 })
  }

  @Builder
  private codeEntry() {
    Column() {
      Blank().height(40)
      Image($r('app.media.image_totp_phone')).alignSelf(ItemAlign.Center)
      Blank().height(32)
      this.heading()
      Text($r('app.string.TwoFactorVerifyScreen__to_continue_enter_the_6_digit_code_from_your_authenticator_app'))
        .fontSize(16).margin({ top: 16, bottom: 32 })
      // TODO(data-layer): replace with the shared CodeEntryField and submit the six-digit code.
      TextInput({ text: this.vm.code }).type(InputType.Number).maxLength(6)
        .enabled(!this.vm.submitting)
        .onChange((value: string) => { this.vm.code = value; this.vm.codeError = ''; })
      if (this.vm.codeError === 'incorrect') {
        Text($r('app.string.TwoFactorVerifyScreen__incorrect_code')).padding({ top: 8, bottom: 8 })
      } else if (this.vm.codeError === 'network') {
        Text($r('app.string.TwoFactorVerifyScreen__couldnt_reach_signal')).padding({ top: 8, bottom: 8 })
      }
      Blank().height(24)
    }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 24, right: 24 })
  }

  build() {
    NavDestination() {
      Column() {
        if (this.vm.step === 'loading') {
          Column() { LoadingProgress() }.justifyContent(FlexAlign.Center).layoutWeight(1).width('100%')
        } else {
          Scroll() {
            if (this.vm.step === 'choice') { this.choice() } else { this.codeEntry() }
          }.align(Alignment.TopStart).layoutWeight(1).width('100%')
        }
        Button($r('app.string.TwoFactorVerifyScreen__cancel'), { type: ButtonType.Normal })
          .onClick(() => this.pathStack.pop()).margin(16)
        if (this.vm.dialog === 'passkey') {
          Text($r('app.string.TwoFactorVerifyScreen__something_went_wrong_with_your_passkey'))
            .onClick(() => { this.vm.dialog = ''; })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
    .onBackPressed(() => { if (!this.vm.back()) { this.pathStack.pop(); } return true; })
  }
}
