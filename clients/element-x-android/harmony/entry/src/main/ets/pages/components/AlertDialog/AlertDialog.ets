import { ElementAlertDialogContent } from '../../../components/AlertDialogContent/AlertDialogContent'

// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/dialogs/AlertDialog.kt:27
@ComponentV2
export struct ElementAlertDialog {
  @Param content: string = ''
  @Param title?: string = undefined
  @Param submitText?: string = undefined
  @Event onDismiss: () => void = () => {}

  private defaultSubmitText(): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync($r('app.string.action_ok').id) ?? ''
  }

  build() {
    // HIT-TEST: blocks-input: BasicAlertDialog is modal and blocks the host until dismissed.
    Stack({ alignContent: Alignment.Center }) {
      Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
        .onClick(() => this.onDismiss())
      ElementAlertDialogContent({
        content: this.content,
        title: this.title,
        submitText: this.submitText ?? this.defaultSubmitText(),
        onSubmitClick: () => this.onDismiss()
      })
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Block)
  }
}
