import { SupportHelperDialogPendingAction } from '../../model/SupportHelperDialog/SupportHelperDialogTypes';
import { SupportHelperDialogViewModel } from '../../viewmodel/SupportHelperDialogViewModel';

/**
 * Support identity Material alert (support_email_and_name_dialog.xml + SupportHelper.kt:30-58).
 * Host mounts via PromptAction.openCustomDialog; see units/SupportHelperDialog.json requests.
 */
@ComponentV2
export struct SupportHelperDialog {
  @Param emailSuggestion: string = '';
  @Param nameSuggestion: string = '';
  @Param isNameInputHidden: boolean = false;
  @Event onDismiss: () => void = () => {};
  @Event onEmailAndNameSelected: (email: string, name: string) => void = (_email: string, _name: string) => {};

  @Local private vm: SupportHelperDialogViewModel = new SupportHelperDialogViewModel();

  aboutToAppear(): void {
    this.vm.init(this.emailSuggestion, this.nameSuggestion, this.isNameInputHidden);
  }

  @Monitor('vm.pendingAction')
  private onPendingAction(): void {
    const action = this.vm.consumePendingAction();
    if (action === SupportHelperDialogPendingAction.NONE) {
      return;
    }
    if (action === SupportHelperDialogPendingAction.DISMISS) {
      this.onDismiss();
      return;
    }
    if (action === SupportHelperDialogPendingAction.CONFIRMED) {
      this.onEmailAndNameSelected(this.vm.confirmedEmail, this.vm.confirmedName);
      this.onDismiss();
    }
  }

  build() {
    Column() {
      Text(this.vm.isNameInputHidden
        ? $r('app.string.support_identity_input_dialog_enter_email')
        : $r('app.string.support_identity_input_dialog_enter_email_and_name'))
        .fontSize($r('app.float.text_sz_large'))
        .fontColor($r('app.color.reader_improvements_recommended_section_text'))
        .opacity(0.74)
        .width('100%')
        .margin({ bottom: $r('app.float.margin_dialog') })

      TextInput({
        text: this.vm.email,
        placeholder: $r('app.string.support_identity_input_dialog_email_label')
      })
        .type(InputType.Email)
        .width('100%')
        .margin({ bottom: $r('app.float.margin_large') })
        .onChange((value: string) => { this.vm.onEmailChanged(value); })

      if (this.vm.showEmailError) {
        Text($r('app.string.invalid_email_message'))
          .fontSize($r('app.float.text_sz_medium'))
          .fontColor($r('app.color.m3_sys_color_light_error'))
          .width('100%')
          .margin({ bottom: $r('app.float.margin_large') })
      }

      if (!this.vm.isNameInputHidden) {
        TextInput({
          text: this.vm.name,
          placeholder: $r('app.string.support_identity_input_dialog_name_label')
        })
          .type(InputType.Normal)
          .maxLength(50)
          .width('100%')
          .onChange((value: string) => { this.vm.onNameChanged(value); })
      }

      Row() {
        Button({ type: ButtonType.Normal }) {
          Text($r('app.string.cancel'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.colorPrimary'))
            .textCase(TextCase.UpperCase)
        }
        .backgroundColor(Color.Transparent)
        .onClick(() => { this.vm.onCancelPressed(); })
        Button({ type: ButtonType.Normal }) {
          Text($r('app.string.ok'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.colorPrimary'))
            .textCase(TextCase.UpperCase)
        }
        .backgroundColor(Color.Transparent)
        .margin({ left: 8 })
        .onClick(() => { this.vm.onOkPressed(); })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .margin({ top: $r('app.float.margin_dialog') })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding($r('app.float.margin_dialog'))
    .backgroundColor($r('app.color.m3_sys_color_light_surface'))
  }
}