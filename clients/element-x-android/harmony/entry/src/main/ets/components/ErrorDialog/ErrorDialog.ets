import { ElementAlertDialogContent } from '../AlertDialogContent/AlertDialogContent'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/dialogs/ErrorDialog.kt
@ComponentV2
export struct ElementErrorDialog {
  @Param content?: string = undefined
  @Event onSubmit?: () => void
  @Param title?: string = undefined
  @Param submitText?: string = undefined
  @Event onDismiss?: () => void
  @Param canDismiss: boolean = true

  build() {
    Stack() {
      Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color')).onClick(() => {
        if (this.canDismiss) { this.onDismiss?.() }
      })
      Column() {
        ElementAlertDialogContent({ title: this.title ?? this.getUIContext().getHostContext()?.resourceManager.getStringSync($r('app.string.dialog_title_error').id),
          content: this.content, submitText: this.submitText, onSubmitClick: () => {
            if (this.onSubmit) { this.onSubmit() } else { this.onDismiss?.() }
          } })
      }.padding(20).hitTestBehavior(HitTestMode.Block)
    }.width('100%').height('100%')
  }
}
