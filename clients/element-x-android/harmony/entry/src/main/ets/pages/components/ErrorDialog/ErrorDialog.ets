import { ElementErrorDialog } from '../../../components/ErrorDialog/ErrorDialog'

@ComponentV2
export struct ErrorDialog {
  @Param content?: string = undefined
  @Event onClearError?: () => void

  private message(): string {
    return this.content ?? this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.screen_change_server_error_invalid_homeserver').id) ?? ''
  }

  build() {
    ElementErrorDialog({
      content: this.message(),
      onSubmit: () => this.onClearError?.(),
      onDismiss: () => this.onClearError?.()
    })
  }
}
