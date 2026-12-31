import { SignalLoginVerifyPageViewModel } from './viewmodel/SignalLoginVerifyPageViewModel';

@Builder
export function SignalLoginVerifyPageBuilder() { SignalLoginVerifyPage() }

@ComponentV2
export struct SignalLoginVerifyPage {
  @Local model: SignalLoginVerifyPageViewModel = new SignalLoginVerifyPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => { this.pathStack.pop(); })
        }.width('100%')
        Scroll() {
          Column() {
            Image($r('app.media.image_signal_login_ring')).width(72).height(72)
            Text($r('app.string.SignalLoginCredentialEntryScreen__signal_login'))
              .fontSize(28).margin({ top: 20 }).textAlign(TextAlign.Center)
            Text($r('app.string.SignalLoginCredentialEntryScreen__enter_your_signal_login_to_verify_you_still_know_it'))
              .fontColor($r('app.color.signal_colorOnSurfaceVariant')).textAlign(TextAlign.Center).margin({ top: 12 })
            TextInput({ text: this.model.accountId, placeholder: $r('app.string.SignalLoginCredentialEntryScreen__account_id') })
              .onChange((value: string) => { this.model.setAccountId(value); }).margin({ top: 32 })
            Row() {
              TextInput({ text: this.model.recoveryKey, placeholder: $r('app.string.SignalLoginCredentialEntryScreen__recovery_key') })
                .type(this.model.revealed ? InputType.Normal : InputType.Password)
                .onChange((value: string) => { this.model.setRecoveryKey(value); }).layoutWeight(1)
              Button(this.model.revealed ? $r('app.string.SignalLoginCredentialEntryScreen__hide_recovery_key') :
                $r('app.string.SignalLoginCredentialEntryScreen__show_recovery_key'))
                .onClick(() => { this.model.revealed = !this.model.revealed; })
            }.width('100%').margin({ top: 12 })
          }.width('100%').padding({ left: 24, right: 24 })
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        Row() {
          Button($r('app.string.SignalLoginCredentialEntryScreen__need_help')).onClick(() => {
            // UNWIRED: SignalLoginVerifyActivity.kt:85-86 — browser help requires integration.
          })
          Blank()
          Button($r('app.string.SignalLoginCredentialEntryScreen__next')).enabled(this.model.canContinue()).onClick(() => {
            // TODO(data-layer): verify the credentials and return RESULT_OK only after successful verification.
          })
        }.width('100%').padding({ left: 24, right: 24, bottom: 16 })
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.signal_background_primary'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
