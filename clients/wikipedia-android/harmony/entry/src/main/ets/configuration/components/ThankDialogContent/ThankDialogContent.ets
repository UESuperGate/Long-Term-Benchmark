import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct ThankDialogContent {

  build() {
    Column() {
      Image($r('app.media.ic_thank_illustration')).width(180).height(100)
      Text($r('app.string.thank_dialog_title_text')).fontSize(20).fontWeight(FontWeight.Bold).lineHeight(28)
        .fontColor(wikiTheme.primary).width('100%').margin({ top: 16 })
      Text($r('app.string.thank_dialog_text')).fontSize(16).lineHeight(24)
        .fontColor(wikiTheme.secondary).width('100%').margin({ top: 8 })
    }.width('100%').padding(24)
  }
}
