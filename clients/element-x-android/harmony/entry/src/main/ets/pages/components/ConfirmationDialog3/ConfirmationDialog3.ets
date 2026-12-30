import { ElementConfirmationDialog } from '../../../components/ConfirmationDialog/ConfirmationDialog'

// features/poll/api/src/main/kotlin/io/element/android/features/poll/api/pollcontent/PollContentView.kt:114
@ComponentV2
export struct ElementEndPollConfirmationDialog {
  @Event onConfirm: () => void = () => {}
  @Event onDismiss: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  build() {
    ElementConfirmationDialog({
      content: this.str($r('app.string.common_poll_end_confirmation')),
      submitText: this.str($r('app.string.action_ok')),
      cancelText: this.str($r('app.string.action_cancel')),
      onSubmitClick: () => { this.onConfirm(); this.onDismiss() },
      onDismiss: () => this.onDismiss()
    })
  }
}
