import { PassphraseChangePageViewModel } from './viewmodel/PassphraseChangePageViewModel'

@Builder
export function PassphraseChangePageBuilder() {
  PassphraseChangePage()
}

@ComponentV2
export struct PassphraseChangePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: PassphraseChangePageViewModel = new PassphraseChangePageViewModel()

  build() {
    NavDestination() {
      // SCROLL-CENTER: change_passphrase_activity.xml uses fillViewport and a centered FrameLayout.
      Scroll() {
        Column() {
          if (!this.model.passphraseDisabled) {
            TextInput({ text: this.model.oldPassphrase, placeholder: $r('app.string.change_passphrase_activity__old_passphrase') })
              .type(InputType.Password)
              .onChange((value: string) => { this.model.oldPassphrase = value })
              .margin({ bottom: 10 })
          }
          TextInput({ text: this.model.newPassphrase, placeholder: $r('app.string.change_passphrase_activity__new_passphrase') })
            .type(InputType.Password)
            .onChange((value: string) => { this.model.newPassphrase = value })
          if (this.model.error === 1) {
            Text($r('app.string.PassphraseChangeActivity_passphrases_dont_match_exclamation'))
          } else if (this.model.error === 2) {
            Text($r('app.string.PassphraseChangeActivity_enter_new_passphrase_exclamation'))
          }
          TextInput({ text: this.model.repeatPassphrase, placeholder: $r('app.string.change_passphrase_activity__repeat_new_passphrase') })
            .type(InputType.Password)
            .onChange((value: string) => { this.model.repeatPassphrase = value })
          Row() {
            Button($r('app.string.AddUsernameScreen__cancel'))
              .layoutWeight(1)
              .margin({ right: 7 })
              .onClick(() => { this.pathStack.pop() })
            Button($r('app.string.LinkDeviceFragment__ok'))
              .layoutWeight(1)
              .onClick(() => {
                if (this.model.validate()) {
                  // TODO(data-layer): Invoke the passphrase change service after it is migrated.
                }
              })
          }
          .width('100%')
          .margin({ top: 30 })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
