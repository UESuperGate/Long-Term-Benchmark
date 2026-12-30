import { ElementErrorDialog } from '../../../components/ErrorDialog/ErrorDialog'

// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncActionView.kt:50
@ComponentV2
export struct ElementAsyncActionErrorDialog {
  @Param title: string = ''
  @Param content: string = ''
  @Event onErrorDismiss: () => void = () => {}

  build() {
    ElementErrorDialog({
      title: this.title,
      content: this.content,
      onSubmit: () => this.onErrorDismiss(),
      onDismiss: () => this.onErrorDismiss()
    })
  }
}
