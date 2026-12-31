import { CreateSvrPinPageViewModel } from './viewmodel/CreateSvrPinPageViewModel';
import { ConfirmSvrPinNavParams } from './NavigationParams';

interface CreateSvrPinParams { isPinChange?: boolean; isForgotPin?: boolean; }

@Builder
export function CreateSvrPinPageBuilder() { CreateSvrPinPage() }

@ComponentV2
export struct CreateSvrPinPage {
  @Local model: CreateSvrPinPageViewModel = new CreateSvrPinPageViewModel();
  // STATE-UNREAD: Integration must bind this flag to PinOptOutDialog.
  @Local showDisable: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Scroll() {
        Column() {
          Row() {
            Blank()
            if (this.model.canDisable) {
              Button($r('app.string.KbsSplashFragment__disable_pin'))
                .onClick(() => { this.showDisable = true; }) // OVERLAY: PinOptOutDialog
            }
          }.width('100%')
          Column({ space: 16 }) {
            Text(this.model.isPinChange ? $r('app.string.CreateKbsPinFragment__create_a_new_pin') :
              $r('app.string.CreateKbsPinFragment__create_your_pin'))
              .fontSize(28).width('100%')
            Text(this.model.isPinChange ?
              $r('app.string.CreateKbsPinFragment__you_can_choose_a_new_pin_as_long_as_this_device_is_registered') :
              $r('app.string.CreateKbsPinFragment__pins_can_help_you_restore_your_account'))
              .fontColor($r('app.color.signal_text_secondary')).constraintSize({ minHeight: 66 }).width('100%')
            Text($r('app.string.KbsSplashFragment__learn_more'))
              .onClick(() => {
                // UNWIRED: BaseSvrPinFragment.java:81 — browser link awaits integration
              })
            TextInput({ text: this.model.pin })
              .type(this.model.alphanumeric ? InputType.Password : InputType.NUMBER_PASSWORD)
              .textAlign(TextAlign.Center)
              .onChange((value: string) => { this.model.pin = value; this.model.weak = false; })
            if (this.model.weak) {
              Text($r('app.string.CreateKbsPinFragment__choose_a_stronger_pin'))
                .fontColor($r('app.color.red_500')).width('100%').textAlign(TextAlign.Center)
            } else {
              Text($r('app.string.create_svr_pin_length_hint')).width('100%').textAlign(TextAlign.Center)
            }
            Button(this.model.alphanumeric ? $r('app.string.BaseKbsPinFragment__create_numeric_pin') :
              $r('app.string.BaseKbsPinFragment__create_alphanumeric_pin'))
              .width('100%').onClick(() => { this.model.toggleKeyboard(); })
          }.padding({ left: 24, right: 24 }).alignItems(HorizontalAlign.Start).width('100%')
          Blank()
          Row() {
            Blank()
            Button($r('app.string.BaseKbsPinFragment__next'))
              .enabled(this.model.canContinue())
              .onClick(() => {
                if (this.model.validate()) {
                  const p: ConfirmSvrPinNavParams = {
                    userEntry: this.model.pin,
                    keyboard: this.model.alphanumeric ? 'ALPHA_NUMERIC' : 'NUMERIC',
                    isPinChange: this.model.isPinChange
                  };
                  this.pathStack.pushPathByName('ConfirmSvrPinPage', p);
                }
              })
          }.width('100%').padding({ right: 24, bottom: 16 })
        }.width('100%').constraintSize({ minHeight: '100%' }).alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%').align(Alignment.TopStart)
    }.hideTitleBar(true).backgroundColor($r('app.color.signal_background_primary')).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as CreateSvrPinParams;
      if (params) this.model.isPinChange = params.isPinChange ?? false;
      // TODO(data-layer): redirect to PassphrasePromptPage when key cache is locked.
    })
  }
}
