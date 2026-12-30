import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct SearchEmptyView {
  @Param emptyTexTitle: ResourceStr = ''

  build() {
    Column({ space: 4 }) {
      Image($r('app.media.outline_search_24')).width(96).height(96).padding(20)
        .backgroundColor(wikiTheme.background).borderRadius(48).supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
      Text(this.emptyTexTitle).fontSize(16).fontColor(wikiTheme.placeholder)
    }.justifyContent(FlexAlign.Center)
  }
}
