import { ElementErrorDialog } from '../../../components/ErrorDialog/ErrorDialog'

// features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:50
@ComponentV2
export struct ElementUnsupportedAuthenticationErrorDialog {
  @Event onClearError: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  build() {
    ElementErrorDialog({
      content: this.str($r('app.string.screen_login_error_unsupported_authentication')),
      title: this.str($r('app.string.dialog_title_error')),
      submitText: this.str($r('app.string.action_ok')),
      onSubmit: () => this.onClearError(),
      onDismiss: () => this.onClearError()
    })
  }
}
