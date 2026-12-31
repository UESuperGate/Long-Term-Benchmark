import { EditPostActivityDialogViewModel } from '../../viewmodel/EditPostActivityDialogViewModel';

@ComponentV2
struct EditPostActivityDialogButton {
  @Param label: ResourceStr = '';
  @Event onTap: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Text(this.label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.colorPrimary'))
        .textCase(TextCase.UpperCase)
        .width('100%')
        .textAlign(TextAlign.Start)
    }
    .backgroundColor(Color.Transparent)
    .borderRadius(4)
    .constraintSize({ minHeight: 48 })
    .padding({ left: 8, right: 8 })
    .layoutWeight(1)
    .onClick(() => {
      this.onTap();
    })
  }
}

/** MaterialAlertDialogBuilder when account.emailVerified is false before publish (EditPostActivity.kt:2233). */
@ComponentV2
export struct EditPostActivityDialog {
  /** WordPress.com account email; empty uses editor_confirm_email_prompt_message. */
  @Param accountEmail: string = '';
  @Event onSaveDraftAndFinish: () => void = () => {};
  @Event onResendVerificationEmail: () => void = () => {};
  @Local private vm: EditPostActivityDialogViewModel = new EditPostActivityDialogViewModel();

  aboutToAppear(): void {
    const resourceManager = this.getUIContext().getHostContext()?.resourceManager;
    this.vm.start(this.accountEmail, resourceManager);
  }

  build() {
    Column() {
      Text($r('app.string.editor_confirm_email_prompt_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.prepublishing_action_type_enabled_color'))
        .opacity(0.87)
        .width('100%')
        .padding({ left: 24, right: 24, top: 18 })
      Text(this.vm.messageText)
        .fontSize(16)
        .fontColor($r('app.color.reader_improvements_recommended_section_text'))
        .width('100%')
        .padding({ left: 24, right: 24, top: 16, bottom: 18 })
      Row() {
        EditPostActivityDialogButton({
          label: $r('app.string.editor_confirm_email_prompt_negative'),
          onTap: () => {
            this.onResendVerificationEmail();
          }
        })
        EditPostActivityDialogButton({
          label: $r('app.string.ok'),
          onTap: () => {
            this.onSaveDraftAndFinish();
          }
        })
      }
      .width('100%')
      .justifyContent(FlexAlign.Start)
      .padding({ top: 2, bottom: 2 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}