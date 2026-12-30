import { ElementRetryDialog } from '../../../components/RetryDialog/RetryDialog'

@ComponentV2
export struct RetryDialog {
  @Param title?: string = undefined
  @Param content: string = ''
  @Param retryText?: string = undefined
  @Param dismissText?: string = undefined
  @Event onRetry?: () => void
  @Event onDismiss?: () => void

  build() {
    ElementRetryDialog({
      title: this.title,
      content: this.content,
      retryText: this.retryText,
      dismissText: this.dismissText,
      onRetry: () => this.onRetry?.(),
      onDismiss: () => this.onDismiss?.()
    })
  }
}
