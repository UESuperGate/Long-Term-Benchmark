import { ElementErrorDialog } from '../../../components/ErrorDialog/ErrorDialog'

// features/login/impl/src/main/kotlin/io/element/android/features/login/impl/login/LoginModeView.kt:86
@ComponentV2
export struct ElementUnauthorizedAccountProviderErrorDialog {
  @Param applicationName: string = ''
  @Param providerTitle: string = ''
  @Event onClearError: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private message(): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.screen_change_server_error_unauthorized_homeserver').id,
      this.applicationName, this.providerTitle) ?? ''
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
