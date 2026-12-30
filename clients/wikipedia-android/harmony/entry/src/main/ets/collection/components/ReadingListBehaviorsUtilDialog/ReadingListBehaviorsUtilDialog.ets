import { wikiTheme } from '../../../configuration/WikiTheme'
import { ReadingListBehaviorsUtilDialogViewModel } from '../../viewmodel/ReadingListBehaviorsUtilDialogViewModel'

// The host opens this content with openCustomDialog and supplies the Material 3 backboard.
@ComponentV2
export struct ReadingListBehaviorsUtilDialog {
  @Require @Param listTitle: string
  @Event onConfirm: () => void = () => {}
  @Event onDismiss: () => void = () => {}
  @Local private vm: ReadingListBehaviorsUtilDialogViewModel = new ReadingListBehaviorsUtilDialogViewModel()

  aboutToAppear(): void {
    this.vm.initialize(this.listTitle)
  }

  @Monitor('listTitle')
  private onTitleChanged(): void {
    this.vm.initialize(this.listTitle)
  }

  private confirm(): void {
    this.onConfirm()
    this.onDismiss()
  }

  build() {
    Column() {
      Text(this.vm.message(this.getUIContext())).fontSize(14).lineHeight(20)
        .fontColor(wikiTheme.secondary).width('100%')
        .padding({ left: 24, right: 24, top: 24, bottom: 24 })
      Row({ space: 8 }) {
        Button($r('app.string.reading_list_delete_dialog_cancel_button_text'))
          .buttonStyle(ButtonStyleMode.TEXTUAL).fontSize(14).fontColor(wikiTheme.progressive)
          .onClick(() => this.onDismiss())
        Button($r('app.string.reading_list_delete_dialog_ok_button_text'))
          .buttonStyle(ButtonStyleMode.TEXTUAL).fontSize(14).fontColor(wikiTheme.progressive)
          .onClick(() => this.confirm())
      }.width('100%').justifyContent(FlexAlign.End)
        .padding({ left: 24, right: 24, bottom: 16 })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
