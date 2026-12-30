import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct HistorySeparator {
  @Param date: ResourceStr = ''

  build() {
    Text(this.date).width('100%').padding({ left: 16, top: 16, bottom: 4 })
      .fontSize(16).fontColor(wikiTheme.primary)
  }
}
