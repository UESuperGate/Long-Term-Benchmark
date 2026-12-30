import { ElementConfirmationDialog } from '../../../components/ConfirmationDialog/ConfirmationDialog'

// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/dialogs/SaveChangesDialog.kt:19
@ComponentV2
export struct ElementSaveChangesDialog {
  @Param title?: string = undefined
  @Param content?: string = undefined
  @Param submitText?: string = undefined
  @Param cancelText?: string = undefined
  @Event onSaveClick: () => void = () => {}
  @Event onDiscardClick: () => void = () => {}
  @Event onDismiss: () => void = () => {}

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  build() {
    ElementConfirmationDialog({
      title: this.title ?? this.str($r('app.string.dialog_unsaved_changes_title')),
      content: this.content ?? this.str($r('app.string.dialog_unsaved_changes_description')),
      submitText: this.submitText ?? this.str($r('app.string.action_save')),
      cancelText: this.cancelText ?? this.str($r('app.string.action_discard')),
      onSubmitClick: () => this.onSaveClick(),
      onCancelClick: () => this.onDiscardClick(),
      onDismiss: () => this.onDismiss()
    })
  }
}
