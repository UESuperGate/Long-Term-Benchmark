import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'
import { WikiCard } from '../WikiCard/WikiCard'
import { HtmlText } from '../HtmlText/HtmlText'
import { WikiPageTitle } from './ArticleCardModels'
@ComponentV2
export struct ArticleCard {
  @Require @Param item: WikiPageTitle
  @Param isSelected: boolean = false
  @Event onItemClick: (item: WikiPageTitle) => void = () => {}

  build() {
    WikiCard({ elevation: 0, shape: 16, borderOptions: { width: 1, color: wikiTheme.border },
      containerColor: this.isSelected ? $r('app.color.blue300_15') : wikiTheme.paper,
      action: () => this.onItemClick(this.item) }) {
      Column() {
        if (this.item.thumbUrl) {
          Image(this.item.thumbUrl).width('100%').height(108).borderRadius(16)
            .backgroundColor(wikiTheme.border).objectFit(ImageFit.Cover)
        }
        Column({ space: 2 }) {
          HtmlText({ text: this.item.displayText ?? this.item.text, style: { size: 16 } })
          Row({ space: 8 }) {
            if (this.item.description) {
              Column() {
                HtmlText({ text: this.item.description, maxLines: 3, color: wikiTheme.secondary })
              }.layoutWeight(1)
            } else {
              Blank()
            }
            if (this.isSelected) {
              Image($r('app.media.check_circle_24px')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            } else {
              Blank().width(24).height(24)
            }
          }.width('100%').alignItems(VerticalAlign.Bottom)
        }.width('100%').padding(8).alignItems(HorizontalAlign.Start)
      }.width('100%')
    }
  }
}
