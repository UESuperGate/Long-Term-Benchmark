import { ElementErrorDialog } from '../../../components/ErrorDialog/ErrorDialog'

// features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:104
@ComponentV2
export struct ElementAccountAlreadyLoggedInErrorDialog {
  @Param userId: string = ''
  @Event onClearError: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private message(): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.error_account_already_logged_in').id, this.userId) ?? ''
  }

  build() {
    ElementErrorDialog({
      content: this.message(),
      title: this.str($r('app.string.dialog_title_error')),
      submitText: this.str($r('app.string.action_ok')),
      onSubmit: () => this.onClearError(),
      onDismiss: () => this.onClearError()
    })
  }
}
