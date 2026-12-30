import { ElementConfirmationDialog } from '../../../components/ConfirmationDialog/ConfirmationDialog'

@ComponentV2
export struct ConfirmationDialog2 {
  @Param linkText: string = ''
  @Param linkUrl: string = ''
  @Event onConfirm?: () => void
  @Event onDismiss?: () => void

  private message(): string {
    const visibleText = this.linkText.includes('\u202E') ? this.linkText + '\u202D' : this.linkText
    const safeUrl = this.linkUrl.replace(/[\u202D\u202E]/g, '')
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.dialog_confirm_link_message').id, visibleText, safeUrl) ?? ''
  }

  build() {
    ElementConfirmationDialog({
      title: this.getUIContext().getHostContext()?.resourceManager.getStringSync(
        $r('app.string.dialog_confirm_link_title').id) ?? '',
      content: this.message(),
      submitText: this.getUIContext().getHostContext()?.resourceManager.getStringSync(
        $r('app.string.action_continue').id) ?? '',
      onSubmitClick: () => this.onConfirm?.(),
      onDismiss: () => this.onDismiss?.()
    })
  }
}
