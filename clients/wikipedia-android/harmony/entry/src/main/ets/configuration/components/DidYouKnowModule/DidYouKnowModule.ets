import { WikiPageTitle } from '../ArticleCard/ArticleCardModels'
import { DidYouKnowItem, DidYouKnowPageSummary } from './DidYouKnowModuleModels'
import { HtmlText } from '../HtmlText/HtmlText'
import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'

function decoded(value: string): string {
  try {
    return decodeURIComponent(value)
  } catch {
    return value
  }
}

@ComponentV2
export struct DidYouKnowListItem {
  @Param wikiSite: string = ''
  @Param dykHtml: string = ''
  @Event onPageClick: (title: WikiPageTitle) => void = () => {}
  @Event onPageOverflowClick: (page: DidYouKnowPageSummary) => void = () => {}
  @BuilderParam pageOverflowContent?: (index: number) => void
  @Param itemIndex: number = 0
  @Local anchor: Position = { x: 0, y: 0 }

  private title(url: string): WikiPageTitle {
    const parts = url.split('#')
    let path = parts[0].replace(/^(https?:)?\/\/[^/]+/, '').replace(/^\.\//, '')
    path = path.replace(/^\/(wiki|[a-z]{2,3}|[a-z]{2,3}-[^/]+)\//, '')
    path = decoded(path).replace(/\?[^?]*=.*/, '')
    let site = this.wikiSite
    const language = path.match(/^([a-z]{2,3}(?:-[a-z]+)?):(.+)$/i)
    if (language) {
      site = language[1]
      path = language[2]
    }
    const title = (path || 'Main Page').replace(/ /g, '_')
    const label = title.replace(/_/g, ' ')
    const fragment = decoded(parts[1] ?? '').replace(/ /g, '_')
    return { text: title, displayText: label, wikiSite: site, fragment: fragment }
  }

  build() {
    Row({ space: 8 }) {
      Text($r('app.string.dyk_question_mark'))
        .fontFamily('serif').fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.white'))
        .width(24).height(24).textAlign(TextAlign.Center).borderRadius(12)
        .linearGradient({ direction: GradientDirection.Bottom,
          colors: [[$r('app.color.blue600'), 0], [$r('app.color.green700'), 1]] })
      Stack({ alignContent: Alignment.TopStart }) {
        HtmlText({
          text: this.dykHtml.replace(/<\/?b(?:\s+[^>]*)?>/g, ''),
          color: wikiTheme.primary, style: { size: 14 }, lineHeight: 20,
          linkInteractionListener: (url: string) => this.onPageClick(this.title(url)),
          onLongClickLink: (url: string) => this.onPageOverflowClick({ title: this.title(url) })
        })
        if (this.pageOverflowContent) {
          Column() {
            this.pageOverflowContent(this.itemIndex)
          }.position(this.anchor)
        }
      }.layoutWeight(1)
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down && event.touches.length > 0) {
          this.anchor = { x: event.touches[0].x, y: event.touches[0].y }
        }
      })
    }.width('100%').alignItems(VerticalAlign.Top).padding({ bottom: 24 })
  }
}

@ComponentV2
export struct DidYouKnowModule {
  @Param wikiSite: string = ''
  @Param dyk: DidYouKnowItem[] = []
  @Event onHideCardClick: () => void = () => {}
  @Event onHideModuleClick: () => void = () => {}
  @Event onPageClick: (title: WikiPageTitle) => void = () => {}
  @Event onFooterClick: () => void = () => {}
  @Event onCardImpression: () => void = () => {}
  @BuilderParam pageOverflowContent?: (index: number) => void
  @Event onPageOverflowClick: (page: DidYouKnowPageSummary, index: number) => void = () => {}
  @Local impressionRatio: number = 1

  @Builder
  cardMenu() {
    Menu() {
      MenuItem({ startIcon: $r('app.media.ic_no_sim_24dp'), content: $r('app.string.menu_feed_card_dismiss') })
        .contentFont({ size: 16 }).contentFontColor(wikiTheme.primary).onClick(this.onHideCardClick)
      MenuItem({ startIcon: $r('app.media.ic_visibility_off_24dp'),
        content: $r('app.string.explore_feed_header_overflow_hide_module_label') })
        .contentFont({ size: 16 }).contentFontColor(wikiTheme.primary).onClick(this.onHideModuleClick)
    }.backgroundColor(wikiTheme.paper)
  }

  build() {
    Column() {
      Row() {
        Text($r('app.string.home_feed_did_you_know_title')).fontSize(24).lineHeight(32)
          .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
          .layoutWeight(1).padding({ left: 16, right: 16 })
        Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .accessibilityText($r('app.string.menu_feed_overflow_label'))
          .accessibilityDescription($r('app.string.menu_feed_overflow_label'))
          .bindMenu(this.cardMenu(), { offset: { x: -16, y: 0 }, backgroundColor: wikiTheme.paper })
      }.width('100%').padding({ top: 8 })
      Text($r('app.string.home_feed_did_you_know_subtitle')).fontColor(wikiTheme.secondary)
        .fontSize(14).lineHeight(20).padding({ left: 16, right: 16, bottom: 16 })
      Column() {
        ForEach(this.dyk.slice(0, 3), (item: DidYouKnowItem, index: number) => {
          DidYouKnowListItem({
            wikiSite: this.wikiSite, dykHtml: item.html, itemIndex: index,
            onPageClick: this.onPageClick, pageOverflowContent: this.pageOverflowContent,
            onPageOverflowClick: (page: DidYouKnowPageSummary) => this.onPageOverflowClick(page, index)
          })
        }, (item: DidYouKnowItem, index: number) => index.toString() + this.wikiSite + item.html)
      }.width('100%').padding({ left: 16, right: 16 })
      Row({ space: 8 }) {
        Text($r('app.string.home_feed_did_you_know_more_label'))
          .fontColor(wikiTheme.progressive).fontWeight(FontWeight.Medium).fontSize(14).lineHeight(20)
        Image($r('app.media.ic_arrow_forward_black_24dp')).width(24).height(24)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive)).matchTextDirection(true)
          .accessibilityText($r('app.string.home_feed_did_you_know_more_label'))
          .accessibilityDescription($r('app.string.home_feed_did_you_know_more_label'))
      }.alignSelf(ItemAlign.End).height(48).padding({ left: 12, right: 12 })
      .margin({ bottom: 16 }).onClick(this.onFooterClick)
    }.width('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
    .onAreaChange((_old: Area, area: Area) => {
      this.impressionRatio = Math.min(1, 150 / Math.max(1, Number(area.height)))
    })
    .onVisibleAreaChange([this.impressionRatio], (visible: boolean, ratio: number) => {
      if (visible && ratio >= this.impressionRatio && this.impressionRatio < 1) {
        this.onCardImpression()
      }
    })
  }
}
