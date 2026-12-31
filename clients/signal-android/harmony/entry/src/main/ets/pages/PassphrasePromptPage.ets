import { promptAction } from '@kit.ArkUI';
import { PassphrasePromptPageViewModel } from './viewmodel/PassphrasePromptPageViewModel';

interface PassphrasePromptParams {
  screenLockEnabled?: boolean;
}

@Builder
export function PassphrasePromptPageBuilder() {
  PassphrasePromptPage();
}

@ComponentV2
export struct PassphrasePromptPage {
  @Local private model: PassphrasePromptPageViewModel = new PassphrasePromptPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private openHelpDialog(): void {
    promptAction.showDialog({
      title: $r('app.string.prompt_passphrase_activity__unlock_signal'),
      message: $r('app.string.prompt_passphrase_activity__screen_lock_is_on'),
      buttons: [
        { text: $r('app.string.prompt_passphrase_activity__contact_support'), color: $r('app.color.signal_colorPrimary') },
        { text: $r('app.string.fw_ok'), color: $r('app.color.signal_colorPrimary') },
      ],
    }).then(() => {
    }).catch(() => {
    });
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        Column() {
          Text($r('app.string.prompt_passphrase_activity__unlock_signal'))
            .fontSize(24)
          if (!this.model.screenLockEnabled) {
            Row() {
              TextInput({ text: this.model.passphrase, placeholder: $r('app.string.PassphrasePromptActivity_enter_passphrase') })
                .type(this.model.showPassword ? InputType.Normal : InputType.Password)
                .height(45)
                .layoutWeight(1)
                .onChange((value: string) => { this.model.passphrase = value; })
                .onSubmit(() => { this.model.submitPassphrase(); })
              Image(this.model.showPassword ? $r('app.media.ic_visibility_off_24dp') : $r('app.media.ic_visibility_24dp'))
                .width(40).height(30).padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .onClick(() => { this.model.toggleVisibility(); })
              Image($r('app.media.symbol_arrow_right_24'))
                .width(39).height(34).padding({ left: 5, right: 10, top: 5, bottom: 5 })
                .accessibilityText($r('app.string.PassphrasePromptActivity_ok_button_content_description'))
                .accessibilityDescription($r('app.string.PassphrasePromptActivity_ok_button_content_description'))
                .onClick(() => { this.model.submitPassphrase(); })
            }.width('100%').padding({ left: 50, right: 50 }).margin({ top: 60 })
          }
        }
        .width('100%').height('100%').justifyContent(FlexAlign.Center).padding({ bottom: 36 })

        Row() {
          Blank()
          Text($r('app.string.preferences__submit_debug_log'))
            .onClick(() => { this.pathStack.pushPathByName('SubmitDebugLogPage', null); })
        }.width('100%').margin({ top: 20 })

        if (this.model.screenLockEnabled) {
          Column() {
            if (this.model.authenticationFailed) {
              Text($r('app.string.prompt_passphrase_activity__use_your_android_device'))
                .fontColor($r('app.color.signal_colorOnSurfaceVariant'))
                .textAlign(TextAlign.Center).padding({ left: 72, right: 72 }).margin({ bottom: 32 })
                .onClick(() => { this.openHelpDialog(); })
            }
            Button(this.model.authenticationFailed ? $r('app.string.prompt_passphrase_activity__try_again') : $r('app.string.prompt_passphrase_activity__unlock'))
              .onClick(() => { this.model.requestDeviceUnlock(); })
          }.width('100%').height('100%').justifyContent(FlexAlign.End).padding({ bottom: 16 })
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as PassphrasePromptParams | undefined;
      this.model.setScreenLockEnabled(params?.screenLockEnabled === true);
    })
  }
}