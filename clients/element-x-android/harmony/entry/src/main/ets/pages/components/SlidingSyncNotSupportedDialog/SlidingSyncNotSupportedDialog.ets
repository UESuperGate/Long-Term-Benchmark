import { ElementConfirmationDialog } from '../../../components/ConfirmationDialog/ConfirmationDialog'

// features/login/impl/src/main/kotlin/io/element/android/features/login/impl/dialogs/SlidingSyncNotSupportedDialog.kt:22
@ComponentV2
export struct ElementSlidingSyncNotSupportedDialog {
  @Param applicationName: string = ''
  @Event onLearnMoreClick: () => void = () => {}
  @Event onDismiss: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private message(): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.screen_change_server_error_no_sliding_sync_message').id,
      this.applicationName) ?? ''
  }

  build() {
    ElementConfirmationDialog({
      title: this.str($r('app.string.dialog_title_error')),
      content: this.message(),
      submitText: this.str($r('app.string.action_learn_more')),
      cancelText: this.str($r('app.string.action_cancel')),
      onSubmitClick: () => this.onLearnMoreClick(),
      onCancelClick: () => this.onDismiss(),
      onDismiss: () => this.onDismiss()
    })
  }
}
