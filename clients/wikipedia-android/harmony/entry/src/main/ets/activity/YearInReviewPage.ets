import { common } from '@kit.AbilityKit'
import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { YearInReviewSlide } from './model/YearInReviewPage/YearInReviewSlide'
import { YearInReviewPageViewModel } from './viewmodel/YearInReviewPageViewModel'
import { DonateDialog } from '../support/components/DonateDialog/DonateDialog'

@Builder
export function YearInReviewPageBuilder() {
  YearInReviewPage()
}

@ComponentV2
export struct YearInReviewPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: YearInReviewPageViewModel = new YearInReviewPageViewModel()
  @Local current: number = 0
  @Local menuOpen: boolean = false
  @Local donationOpen: boolean = false

  @Builder
  private donationSheet() {
    DonateDialog({ args: { campaignId: `appmenu_yir_${this.vm.slides[this.current]?.id ?? 'end'}`,
      fromYiR: true, languageCode: 'en' }, onDismiss: () => { this.donationOpen = false },
      onWebDonate: (url: string) => { this.donationOpen = false; this.external(url) } })
  }

  aboutToAppear(): void {
    this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext)
  }

  private resolve(value: ResourceStr): string {
    return typeof value === 'string' ? value : this.getUIContext().getHostContext()?.resourceManager.getStringSync(value) ?? ''
  }

  private external(value: ResourceStr): void {
    (this.getUIContext().getHostContext() as common.UIAbilityContext)?.openLink(this.resolve(value)).catch(() => {})
  }

  private endAction(code: string): void {
    if (code === 'games') {
      this.pathStack.pushPathByName('GamesHubPage', { source: 'YEAR_IN_REVIEW' } as RoutePayload)
    } else if (code === 'customize') {
      this.pathStack.pushPathByName('PersonalizationPage', { showInterestsOnly: true } as RoutePayload)
    } else if (code === 'store') {
      this.external($r('app.string.year_in_review_store_discount_url'))
    } else if (code === 'quiz') {
      this.external($r('app.string.year_in_review_quiz_url', 'en'))
    }
  }

  @Builder
  private menuItem(icon: Resource, label: ResourceStr, action: () => void) {
    Row({ space: 12 }) {
      Image(icon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
      Text(label).fontSize(16).fontColor(wikiTheme.primary)
    }.height(48).padding({ left: 16, right: 16 }).width('100%').onClick(() => {
      this.menuOpen = false
      action()
    })
  }

  @Builder
  private topBar() {
    Row() {
      Image($r('app.media.ic_close_black_24dp')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(this.current === this.vm.slides.length - 1 ? $r('app.color.black') : $r('app.color.white')))
        .margin({ left: 16, right: 16 }).onClick(() => this.pathStack.pop())
      Blank().layoutWeight(1)
      Image($r('app.media.ic_wikipedia_w')).width(28).height(28).supportSvg2(true)
        .colorFilter(tintFilter(this.current === this.vm.slides.length - 1 ? $r('app.color.black') : $r('app.color.white')))
      Blank().layoutWeight(1)
      Image($r('app.media.ic_more_vert_white_24dp')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(this.current === this.vm.slides.length - 1 ? $r('app.color.black') : $r('app.color.white')))
        .margin({ left: 16, right: 16 }).onClick(() => { this.menuOpen = !this.menuOpen })
    }.height(64).width('100%')
    if (this.menuOpen) {
      Column() {
        this.menuItem($r('app.media.baseline_info_24'), $r('app.string.year_in_review_learn_more'), () =>
          this.external($r('app.string.year_in_review_media_wiki_url')))
        this.menuItem($r('app.media.baseline_info_24'), $r('app.string.year_in_review_about_your_insights'), () =>
          this.external($r('app.string.year_in_review_media_wiki_faq_url')))
        this.menuItem($r('app.media.ic_chat_24dp'), $r('app.string.year_in_review_share_feedback'), () =>
          this.external('mailto:?subject=' + encodeURIComponent(this.resolve($r('app.string.year_in_review_feedback_email_subject')))))
      }.backgroundColor(wikiTheme.paper).align(Alignment.TopEnd).margin({ top: 64, right: 16 })
    }
  }

  @Builder
  private statSlide(slide: YearInReviewSlide) {
    Column({ space: 24 }) {
      Text(slide.headline).fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.white'))
        .textAlign(TextAlign.Center).lineHeight(26)
      if (slide.value.length > 0) {
        Text(slide.value).fontSize(40).fontWeight(FontWeight.Bold).fontColor($r('app.color.white'))
          .textAlign(TextAlign.Center)
      }
      Text(slide.body).fontSize(18).fontColor($r('app.color.white')).textAlign(TextAlign.Center).lineHeight(22)
      if (slide.id === 'you_matter' && this.vm.isDonationEligible) {
        Button() {
          Row() {
            Image($r('app.media.ic_heart_24')).width(20).height(20).supportSvg2(true)
            Text($r('app.string.year_in_review_donate')).fontSize(14).margin({ left: 4 })
          }
        }.backgroundColor($r('app.color.black')).fontColor($r('app.color.white')).onClick(() => { this.donationOpen = true })
      }
    }.height('100%').width('100%').justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center).padding({ left: 24, right: 24 })
      .linearGradient({ angle: 180, colors: [
        [$r('app.color.yir_slide_top'), 0], [$r('app.color.yir_slide_middle'), 0.48],
        [$r('app.color.yir_slide_bottom'), 1]
      ] })
  }

  @Builder
  private endCard(headline: ResourceStr, supporting: ResourceStr, action: ResourceStr, code: string) {
    Column({ space: 8 }) {
      Text(headline).fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.black'))
        .textAlign(TextAlign.Center).lineHeight(24)
      Text(supporting).fontSize(15).fontColor(wikiTheme.secondary)
        .textAlign(TextAlign.Center).lineHeight(20)
      Button(action).fontSize(14).backgroundColor(wikiTheme.progressive).fontColor($r('app.color.white'))
        .margin({ top: 16 }).onClick(() => this.endAction(code))
    }.width('100%').height('100%').padding({ left: 16, right: 16, top: 20, bottom: 16 })
      .alignItems(HorizontalAlign.Center).justifyContent(FlexAlign.SpaceBetween)
      .backgroundColor($r('app.color.white')).borderRadius(16)
  }

  @Builder
  private endSlide() {
    Scroll() {
      Column({ space: 12 }) {
        Image($r('app.media.w_puzzle')).width(100).height(100).margin({ top: 84 })
        Text($r('app.string.yir_closing_headline')).fontSize(30).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.white')).textAlign(TextAlign.Center).lineHeight(34)
          .margin({ top: 24, left: 16, right: 16 })
        Text($r('app.string.yir_closing_supporting')).fontSize(15).fontColor($r('app.color.white'))
          .textAlign(TextAlign.Center).lineHeight(20).margin({ left: 16, right: 16 })
        if (this.vm.isPersonalized && this.vm.canShareHighlights) {
          Button() {
            Row() {
              Image($r('app.media.ic_share')).width(20).height(20).supportSvg2(true)
              Text($r('app.string.yir_closing_share_action')).margin({ left: 4 })
            }
          }.backgroundColor(wikiTheme.progressive).fontColor($r('app.color.white')).margin({ bottom: 24 })
        }
        Swiper() {
          if (this.vm.isDonor) {
            this.endCard($r('app.string.yir_store_discount_headline'),
              $r('app.plural.yir_store_discount_supporting', 15, 15),
              $r('app.string.yir_store_discount_action'), 'store')
          }
          this.endCard($r('app.string.yir_games_headline'), $r('app.string.yir_games_supporting'),
            $r('app.string.yir_games_action'), 'games')
          this.endCard($r('app.string.yir_customize_home_headline'), $r('app.string.yir_customize_home_supporting'),
            $r('app.string.yir_customize_home_action'), 'customize')
          this.endCard($r('app.string.yir_quiz_headline'), $r('app.string.yir_quiz_supporting'),
            $r('app.string.yir_quiz_action'), 'quiz')
        }.width('100%').height(230).indicator(false).loop(false)
          .padding({ left: 32, right: 32 }).margin({ top: 24, bottom: 24 })
      }.width('100%').alignItems(HorizontalAlign.Center)
    }.width('100%').height('100%').align(Alignment.TopStart)
      .backgroundColor($r('app.color.yir_end_background'))
  }

  @Builder
  private progressMarker() {
    if (this.vm.slides.length > 1) {
      Column() {
        Blank().layoutWeight(this.current)
        Row().width(4).height(32).backgroundColor($r('app.color.white'))
          .border({ width: 0.5, color: $r('app.color.black'), radius: 2 })
        Blank().layoutWeight(this.vm.slides.length - this.current - 1)
      }.width(4).height('75%').align(Alignment.End).margin({ right: 1, top: 64 })
        .hitTestBehavior(HitTestMode.None)
    }
  }

  @Builder
  private bottomBar() {
    Row() {
      Row({ space: 4 }) {
        Image($r('app.media.ic_share')).width(20).height(20).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.white')))
        Text($r('app.string.menu_page_article_share')).fontSize(14).fontColor($r('app.color.white'))
      }.opacity(this.vm.canShareHighlights ? 1 : 0.5)
      Blank().layoutWeight(1)
      if (this.vm.isDonationEligible && this.current < this.vm.slides.length - 1 &&
        this.vm.slides[this.current].id !== 'you_matter') {
        Row({ space: 4 }) {
          Image($r('app.media.ic_heart_24')).width(20).height(20).supportSvg2(true)
            .colorFilter(tintFilter($r('app.color.white')))
          Text($r('app.string.year_in_review_donate')).fontSize(14).fontColor($r('app.color.white'))
        }.onClick(() => { this.donationOpen = true })
      }
    }.width('100%').height(52).padding({ left: 16, right: 16, top: 8 })
      .backgroundColor($r('app.color.black'))
  }

  build() {
    NavDestination() {
      if (this.vm.state === 'error') {
        WikiErrorView({ errorType: 'generic', retryForGenericError: true,
          retryClickListener: () => this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext),
          backClickListener: () => this.pathStack.pop() })
      } else if (this.vm.state === 'loading') {
        LoadingProgress().width(40).height(40).color(wikiTheme.progressive)
      } else {
        Column() {
          Stack({ alignContent: Alignment.TopStart }) {
            Swiper() {
              ForEach(this.vm.slides, (slide: YearInReviewSlide) => {
                if (slide.kind === 'end') {
                  this.endSlide()
                } else {
                  this.statSlide(slide)
                }
              }, (slide: YearInReviewSlide) => slide.id + ':' + slide.kind)
            }.width('100%').height('100%').vertical(true).indicator(false).loop(false)
              .onChange((index: number) => { this.current = index })
            this.topBar()
            this.progressMarker()
          }.width('100%').layoutWeight(1)
          this.bottomBar()
        }.width('100%').height('100%')
        .bindSheet(this.donationOpen, this.donationSheet(), {
          showClose: false, dragBar: true, backgroundColor: wikiTheme.paper,
          onDisappear: () => { this.donationOpen = false }
        })
      }
    }.hideTitleBar(true).backgroundColor($r('app.color.black'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
