import { wikiTheme } from '../../WikiTheme'

@ComponentV2
export struct FilterHeader {
  @Param title: ResourceStr = ''
  @Param watchlist: boolean = false

  build() {
    Column() {
      Text(this.title).height(48).fontSize(16).fontWeight(FontWeight.Medium)
        .fontColor(wikiTheme.progressive).padding({ left: 24 })
      Divider().strokeWidth(0.5).color(wikiTheme.border)
    }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: this.watchlist ? 0 : 16 })
    .backgroundColor(this.watchlist ? wikiTheme.background : Color.Transparent)
  }
}
