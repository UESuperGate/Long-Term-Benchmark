import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { HtmlText } from '../../../configuration/components/HtmlText/HtmlText'
import { GameResultArticle } from '../../model/OnThisDayGameResultPage/GameResultArticle'

@ComponentV2
export struct OnThisDayGameArticleSheet {
  @Require @Param article: GameResultArticle
  @Event onImageClick: () => void = () => {}
  @Event onSave: () => void = () => {}
  @Event onShare: () => void = () => {}
  @Event onRead: () => void = () => {}

  build() {
    Scroll() {
      Column() {
        Column() {}.width(32).height(4).borderRadius(2).backgroundColor(wikiTheme.inactive)
          .margin({ top: 8, bottom: 8 })
        Text(this.article.displayTitle).fontSize(24).lineHeight(32).fontFamily('serif')
          .fontColor(wikiTheme.primary).textAlign(TextAlign.Center).margin({ top: 24 })
        if (this.article.description.length > 0) {
          Text(this.article.description).fontSize(14).fontColor(wikiTheme.placeholder)
            .textAlign(TextAlign.Center).margin({ top: 8 })
        }
        if (this.article.thumbnailUrl.length > 0) {
          Image(this.article.thumbnailUrl).objectFit(ImageFit.Cover).width(250).height(250)
            .borderRadius(12).margin({ top: 12 }).onClick(() => this.onImageClick())
        } else {
          HtmlText({ text: this.article.extractHtml.length > 0 ? this.article.extractHtml : this.article.description,
            color: wikiTheme.primary, style: { size: 16 }, maxLines: 8 })
            .width(250).height(250).padding(16).margin({ top: 12 })
            .backgroundColor(wikiTheme.background).borderRadius(12)
        }
        Row({ space: 12 }) {
          Image($r('app.media.ic_bookmark_border_white_24dp')).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.primary)).width(44).height(44).padding(10)
            .borderRadius(24).backgroundColor(wikiTheme.background)
            .accessibilityDescription($r('app.string.menu_page_add_to_default_list'))
            .onClick(() => this.onSave())
          Image($r('app.media.ic_share')).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.primary)).width(44).height(44).padding(10)
            .borderRadius(24).backgroundColor(wikiTheme.background)
            .accessibilityDescription($r('app.string.share_via')).onClick(() => this.onShare())
          Button() {
            Row({ space: 8 }) {
              Image($r('app.media.ic_article_ltr_ooui')).supportSvg2(true)
                .colorFilter(tintFilter($r('app.color.white'))).width(20).height(20)
              Text($r('app.string.on_this_day_game_article_read_button')).fontColor($r('app.color.white'))
            }
          }.backgroundColor(wikiTheme.progressive).onClick(() => this.onRead())
        }.margin({ top: 16 })
        Text($r('app.string.on_this_day_game_article_related_event_title'))
          .fontSize(18).fontColor(wikiTheme.primary).margin({ top: 64, bottom: 12 })
        Column() {
          Text(this.article.relatedEvent).fontSize(14).fontColor(wikiTheme.primary)
            .maxLines(4).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
          Row({ space: 8 }) {
            Image(this.article.correct ? $r('app.media.check_circle_24px') : $r('app.media.ic_cancel_24px'))
              .supportSvg2(true).width(24).height(24)
            Text(this.article.correct ? $r('app.string.on_this_day_game_article_answer_correct_stats_message') :
              $r('app.string.on_this_day_game_article_answer_incorrect_stats_message'))
              .fontSize(14).fontColor(wikiTheme.placeholder)
          }
        }.width('100%').height(145).padding(16).alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.background)
          .borderRadius(12)
      }.width('100%').padding({ left: 16, right: 16 }).alignItems(HorizontalAlign.Center)
    }.width('100%').height('100%').align(Alignment.TopStart)
  }
}
