import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { HtmlText } from '../../../configuration/components/HtmlText/HtmlText'
import { PageItemView } from '../../../configuration/components/PageItemView/PageItemView'
import { WikiErrorView } from '../../../configuration/components/WikiErrorView/WikiErrorView'
import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'

@ComponentV2
export struct CategoryDialog {
  @Require @Param pageTitle: WikiPageTitle
  @Param categories: WikiPageTitle[] = []
  @Param loading: boolean = false
  @Param errorMessage: string = ''
  @Event onDismiss: () => void = () => {}
  @Event onOpenCategory: (category: WikiPageTitle) => void = () => {}

  private categoryName(item: WikiPageTitle): string {
    const name = item.displayText ?? item.text
    return name.replace(/^Category:/i, '')
  }

  private rtl(): boolean {
    const site = this.pageTitle.wikiSite
    const code = site.match(/^https?:\/\/([a-z-]+)\./)?.[1] ?? site
    return ['ar', 'fa', 'he', 'ur'].includes(code)
  }

  @Builder
  private header() {
    Row({ space: 20 }) {
      Image($r('app.media.ic_category_black_24dp')).width(24).height(24)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
      Column({ space: 4 }) {
        Text($r('app.string.action_item_categories')).fontSize(20)
          .fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        HtmlText({ text: this.pageTitle.displayText ?? this.pageTitle.text,
          style: { size: 16 }, color: wikiTheme.primary, maxLines: 1 })
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .alignItems(VerticalAlign.Center)
  }

  build() {
    Column() {
      this.header()
      Divider().color(wikiTheme.border).strokeWidth(0.5)
      if (this.loading) {
        Row() {
          LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.errorMessage.length > 0) {
        Column() {
          WikiErrorView({ caught: this.errorMessage, backClickListener: () => this.onDismiss() })
            .width('100%')
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.categories.length === 0) {
        Text($r('app.string.page_no_categories')).fontSize(16).fontColor(wikiTheme.primary)
          .width('100%').padding({ left: 16, right: 16, top: 16 })
        Blank().layoutWeight(1)
      } else {
        List() {
          ForEach(this.categories, (item: WikiPageTitle) => {
            ListItem() {
              PageItemView({ title: this.categoryName(item), titleTypeface: FontWeight.Normal,
                imageVisible: false, action: () => this.onOpenCategory(item) })
                .width('100%').padding({ left: 16, right: 16 })
            }
          }, (item: WikiPageTitle) => `${item.wikiSite}:${item.text}:${item.displayText ?? ''}`)
        }.width('100%').layoutWeight(1).scrollBar(BarState.Auto)
          .divider({ strokeWidth: 0.5, color: wikiTheme.border })
      }
    }.width('100%').height('100%').constraintSize({ minHeight: 320 })
      .alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
      .direction(this.rtl() ? Direction.Rtl : Direction.Ltr)
  }
}
