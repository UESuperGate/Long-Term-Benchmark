import { ElementConfirmationDialog } from '../../../components/ConfirmationDialog/ConfirmationDialog'

// features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:71
@ComponentV2
export struct ElementProRequiredDialog {
  @Param providerTitle: string = ''
  @Param applicationId: string = ''
  @Event onOpenStore: (applicationId: string) => void = () => {}
  @Event onDismiss: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private message(): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.screen_change_server_error_element_pro_required_message').id,
      this.providerTitle) ?? ''
  }

  build() {
    ElementConfirmationDialog({
      title: this.str($r('app.string.screen_change_server_error_element_pro_required_title')),
      content: this.message(),
      submitText: this.str($r('app.string.screen_change_server_error_element_pro_required_action_android')),
      onSubmitClick: () => { this.onOpenStore(this.applicationId); this.onDismiss() },
      onDismiss: () => this.onDismiss()
    })
  }
}
