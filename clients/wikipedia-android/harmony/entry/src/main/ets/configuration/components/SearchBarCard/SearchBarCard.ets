import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct SearchBarCard {
  @Param text: ResourceStr = ''
  @Event onSearchClick: () => void = () => {}

  build() {
    Row({ space: 16 }) {
      Image($r('app.media.outline_search_24')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
      Text(this.text).fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1)
    }.height(56).width('100%').justifyContent(FlexAlign.Start).borderRadius(28)
    .padding({ left: 16, right: 16 }).backgroundColor(wikiTheme.background).onClick(this.onSearchClick)
  }
}
