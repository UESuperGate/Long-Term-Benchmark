import { ElementErrorDialog } from '../../../components/ErrorDialog/ErrorDialog'

@ComponentV2
export struct ErrorDialog7 {
  @Event onClearError?: () => void

  build() {
    ElementErrorDialog({
      content: this.getUIContext().getHostContext()?.resourceManager.getStringSync(
        $r('app.string.error_unknown').id) ?? '',
      onSubmit: () => this.onClearError?.(),
      onDismiss: () => this.onClearError?.()
    })
  }
}
