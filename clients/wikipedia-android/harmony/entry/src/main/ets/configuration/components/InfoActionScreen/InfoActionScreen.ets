import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct InfoActionScreen {
  @Param title: ResourceStr = ''
  @Param message: ResourceStr = ''
  @Event onCloseClick: () => void = () => {}
  @BuilderParam previewContent?: () => void
  @BuilderParam bottomContent: () => void

  build() {
    Column() {
      Row() {
        Text(this.title).layoutWeight(1).fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
        Image($r('app.media.ic_close_black_24dp')).width(40).height(40).padding(8)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(this.onCloseClick)
      }.width('100%').margin({ bottom: 8 })
      Scroll() {
        Column() {
          Text(this.message).fontSize(16).fontColor(wikiTheme.secondary).width('100%')
          if (this.previewContent) {
            Stack() {
              this.previewContent()
            }.width('100%').height(190).borderRadius(12).clip(true).margin({ top: 12, bottom: 12 })
          }
          this.bottomContent()
        }.width('100%')
      }.align(Alignment.TopStart)
    }.padding({ left: 16, right: 16, top: 24 }).width('100%')
  }
}
