import { ElementErrorDialog } from '../../../components/ErrorDialog/ErrorDialog'

@ComponentV2
export struct ErrorDialog5 {
  @Event onClearError?: () => void

  build() {
    ElementErrorDialog({
      content: this.getUIContext().getHostContext()?.resourceManager.getStringSync(
        $r('app.string.error_account_creation_not_possible').id) ?? '',
      onSubmit: () => this.onClearError?.(),
      onDismiss: () => this.onClearError?.()
    })
  }
}
