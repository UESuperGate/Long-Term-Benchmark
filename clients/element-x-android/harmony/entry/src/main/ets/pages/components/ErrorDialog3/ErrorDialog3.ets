import { ElementErrorDialog } from '../../../components/ErrorDialog/ErrorDialog'

@ComponentV2
export struct ErrorDialog3 {
  @Param message?: string = undefined
  @Event onClearError?: () => void

  private content(): string {
    return this.message ?? this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.error_unknown').id) ?? ''
  }

  build() {
    ElementErrorDialog({
      content: this.content(),
      onSubmit: () => this.onClearError?.(),
      onDismiss: () => this.onClearError?.()
    })
  }
}
