import { ElementConfirmationDialog } from '../ConfirmationDialog/ConfirmationDialog'

@ComponentV2
export struct ElementRetryDialog {
  @Param content?: string = undefined
  @Event onRetry?: () => void
  @Event onDismiss?: () => void
  @Param title?: string = undefined
  @Param retryText?: string = undefined
  @Param dismissText?: string = undefined

  build() {
    ElementConfirmationDialog({
      title: this.title ?? this.getUIContext().getHostContext()?.resourceManager.getStringSync($r('app.string.dialog_title_error').id),
      content: this.content,
      submitText: this.retryText ?? this.getUIContext().getHostContext()?.resourceManager.getStringSync($r('app.string.action_retry').id),
      cancelText: this.dismissText,
      onDismiss: () => this.onDismiss?.(),
      onSubmitClick: () => this.onRetry?.()
    })
  }
}
