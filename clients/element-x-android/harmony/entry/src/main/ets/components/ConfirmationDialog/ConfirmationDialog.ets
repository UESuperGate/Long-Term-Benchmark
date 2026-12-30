import { ElementAlertDialogContent } from '../AlertDialogContent/AlertDialogContent'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/dialogs/ConfirmationDialog.kt
@ComponentV2
export struct ElementConfirmationDialog {
  @Param content?: string = undefined
  @Event onSubmitClick?: () => void
  @Event onDismiss?: () => void
  @Param title?: string = undefined
  @Param submitText?: string = undefined
  @Param cancelText?: string = undefined
  @Param destructiveSubmit: boolean = false
  @Param thirdButtonText?: string = undefined
  @Event onCancelClick?: () => void
  @Event onThirdButtonClick?: () => void
  @BuilderParam icon?: () => void

  build() {
    Stack() {
      Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color')).onClick(() => this.onDismiss?.())
      Column() {
        ElementAlertDialogContent({ content: this.content, title: this.title, submitText: this.submitText,
          cancelText: this.cancelText ?? this.getUIContext().getHostContext()?.resourceManager.getStringSync($r('app.string.action_cancel').id),
          thirdButtonText: this.thirdButtonText, destructiveSubmit: this.destructiveSubmit, icon: this.icon,
          onSubmitClick: () => this.onSubmitClick?.(), onCancelClick: () => {
            if (this.onCancelClick) { this.onCancelClick() } else { this.onDismiss?.() }
          }, onThirdButtonClick: () => this.onThirdButtonClick?.() })
      }.padding(20).hitTestBehavior(HitTestMode.Block)
    }.width('100%').height('100%')
  }
}
