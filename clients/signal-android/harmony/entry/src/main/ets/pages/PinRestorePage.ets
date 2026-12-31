import { PinRestorePageViewModel } from './viewmodel/PinRestorePageViewModel';

@Builder
export function PinRestorePageBuilder() { PinRestorePage() }

@ComponentV2
export struct PinRestorePage {
  @Local model: PinRestorePageViewModel = new PinRestorePageViewModel();
  @Local dialog: number = 0;
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Scroll() {
        Column() {
          Row() {
            Blank()
            Button($r('app.string.PinRestoreEntryFragment_skip'))
              .onClick(() => { this.dialog = 1; })
          }.width('100%')
          Column() {
            Text($r('app.string.RegistrationLockFragment__enter_your_pin')).fontSize(28).width('100%')
            Text($r('app.string.RegistrationLockFragment__enter_the_pin_you_created'))
              .fontColor($r('app.color.signal_colorOnSurfaceVariant')).constraintSize({ minHeight: 66 })
              .margin({ top: 12 }).width('100%')
            TextInput({ text: this.model.pin })
              .type(this.model.alphanumeric ? InputType.Password : InputType.NUMBER_PASSWORD)
              .textAlign(TextAlign.Center).margin({ top: 16 })
              .onChange((value: string) => { this.model.pin = value; this.model.message = 0; })
              .onSubmit(() => { this.model.submit(); })
            if (this.model.incorrect) {
              Text($r('app.string.PinRestoreEntryFragment_incorrect_pin')).margin({ top: 8 }).width('100%').textAlign(TextAlign.Center)
              Button($r('app.string.PinRestoreEntryFragment_need_help')).width('100%').onClick(() => { this.dialog = 2; })
            }
            if (this.model.message === 1) {
              Text($r('app.string.RegistrationActivity_you_must_enter_your_registration_lock_PIN'))
            } else if (this.model.message === 2) {
              Text($r('app.string.RegistrationActivity_your_pin_has_at_least_d_digits_or_characters', 4))
            } else if (this.model.message === 3) {
              Text($r('app.string.RegistrationActivity_error_connecting_to_service'))
            }
            Button($r('app.string.RegistrationLockFragment__switch_keyboard')).width('100%')
              .onClick(() => { this.model.toggleKeyboard(); })
          }.padding({ left: 24, right: 24 }).width('100%').alignItems(HorizontalAlign.Start)
          Blank()
          Row() {
            Blank()
            Button($r('app.string.RegistrationActivity_continue')).onClick(() => { this.model.submit(); })
          }.width('100%').padding({ left: 32, right: 32, bottom: 16 })
          if (this.dialog !== 0) {
            Column() {
              Text(this.dialog === 1 ? $r('app.string.PinRestoreEntryFragment_skip_pin_entry') :
                $r('app.string.PinRestoreEntryFragment_need_help'))
              Text(this.dialog === 1 ? $r('app.string.PinRestoreEntryFragment_if_you_cant_remember_your_pin') :
                $r('app.string.PinRestoreEntryFragment_your_pin_is_a_d_digit_code', 4))
              Button($r('app.string.PinRestoreEntryFragment_create_new_pin')).onClick(() => {
                this.dialog = 0;
                // TODO(data-layer): record the forgotten/skipped recovery decision before navigation.
                this.pathStack.replacePathByName('CreateSvrPinPage', { isForgotPin: true });
              })
              if (this.dialog === 2) {
                Button($r('app.string.PinRestoreEntryFragment_contact_support')).onClick(() => {
                  // UNWIRED: PinRestoreEntryFragment.java:186 — support email integration required.
                })
              }
              Button($r('app.string.PinRestoreEntryFragment_cancel')).onClick(() => { this.dialog = 0; })
            }.padding(24).width('100%')
          }
        }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%').align(Alignment.TopStart)
    }.hideTitleBar(true).backgroundColor($r('app.color.signal_background_primary'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}
