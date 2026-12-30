import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

@ComponentV2
export struct WikiTopAppBar {
  @Param title: ResourceStr = ''
  @Event onNavigationClick: () => void = () => {}
  @Param titleStyle: Font = { size: 24, weight: FontWeight.Bold }
  @Param elevation: number = 0
  @BuilderParam actions?: () => void

  build() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(this.onNavigationClick)
        .accessibilityText($r('app.string.search_back_button_content_description')).accessibilityDescription($r('app.string.search_back_button_content_description'))
      Text(this.title).font(this.titleStyle).lineHeight(24).fontColor(wikiTheme.primary)
        .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ left: 4 })
      if (this.actions) {
        this.actions()
      }
    }.width('100%').height(64).padding({ left: 4, right: 4 }).shadow({ radius: this.elevation })
    .background(wikiTheme.paper, { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
  }
}
