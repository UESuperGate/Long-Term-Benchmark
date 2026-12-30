import { common } from '@kit.AbilityKit'
import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { AppButton } from '../configuration/components/AppButton/AppButton'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { YearInReviewOnboardingPageViewModel } from './viewmodel/YearInReviewOnboardingPageViewModel'

@Builder
export function YearInReviewOnboardingPageBuilder() {
  YearInReviewOnboardingPage()
}

@ComponentV2
export struct YearInReviewOnboardingPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: YearInReviewOnboardingPageViewModel = new YearInReviewOnboardingPageViewModel()
  @Local menuOpen: boolean = false
  @Local showLoginDialog: boolean = false

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    this.vm.markVisited(context)
    this.vm.load(context)
  }

  private resolve(value: ResourceStr): string {
    return typeof value === 'string' ? value : this.getUIContext().getHostContext()?.resourceManager.getStringSync(value) ?? ''
  }

  private external(resource: ResourceStr): void {
    (this.getUIContext().getHostContext() as common.UIAbilityContext)?.openLink(this.resolve(resource)).catch(() => {})
  }

  private close(): void {
    this.pathStack.pop(false)
  }

  private proceed(): void {
    this.showLoginDialog = false
    this.pathStack.pop(true)
    this.pathStack.pushPathByName('YearInReviewPage', {} as RoutePayload)
  }

  private explore(): void {
    if (this.vm.isLoggedIn) {
      this.proceed()
    } else {
      this.showLoginDialog = true
    }
  }

  private login(): void {
    this.showLoginDialog = false
    this.pathStack.pushPathByName('LoginPage', { login_request_source: 'YEAR_IN_REVIEW' } as RoutePayload, (popInfo) => {
      if (popInfo.result === 1 || popInfo.result === true) {
        this.vm.loginSucceeded(this.getUIContext().getHostContext() as common.UIAbilityContext)
        this.proceed()
      }
    })
  }

  @Builder
  private cover() {
    // TODO(data-layer) Play the supplied rawfile/year_in_review.riv cover with its coverTitle/bodyCopy inputs.
    Column({ space: 16 }) {
      Text(this.vm.isDataRich ? $r('app.string.yir_intro_headline') : $r('app.string.yir_community_intro_headline'))
        .fontSize(34).fontWeight(FontWeight.Bold).fontColor($r('app.color.white')).textAlign(TextAlign.Center)
      Text(this.vm.isDataRich ? $r('app.plural.yir_intro_supporting', this.vm.visitedDaysCount,
        this.vm.visitedDaysCount, 2026) : $r('app.string.yir_community_intro_supporting'))
        .fontSize(18).fontColor($r('app.color.white')).textAlign(TextAlign.Center)
    }.width('100%').padding({ left: 24, right: 24 }).alignItems(HorizontalAlign.Center)
  }

  @Builder
  private topBar() {
    Row() {
      Image($r('app.media.ic_close_black_24dp')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(this.vm.state === 'error' ? wikiTheme.primary : $r('app.color.white')))
        .margin({ left: 16, right: 16 }).onClick(() => this.close())
      Blank().layoutWeight(1)
      Image($r('app.media.ic_more_vert_white_24dp')).width(24).height(24).supportSvg2(true)
        .colorFilter(tintFilter(this.vm.state === 'error' ? wikiTheme.primary : $r('app.color.white')))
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
  private menuItem(icon: Resource, text: ResourceStr, action: () => void) {
    Row({ space: 12 }) {
      Image(icon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
      Text(text).fontSize(16).fontColor(wikiTheme.primary)
    }.height(48).padding({ left: 16, right: 16 }).width('100%').onClick(() => {
      this.menuOpen = false
      action()
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.vm.state === 'error') {
          WikiErrorView({ errorType: 'generic', retryForGenericError: true,
            retryClickListener: () => this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext),
            backClickListener: () => this.close() })
            .align(Alignment.Center).margin({ left: 16, right: 16 })
        } else {
          Column() {
            if (this.vm.state === 'loading') {
              LoadingProgress().width(40).height(40).color(wikiTheme.progressive)
            } else {
              this.cover()
            }
          }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            .linearGradient({ angle: 180, colors: [
              [$r('app.color.yir_cover_stop_0'), 0], [$r('app.color.yir_cover_stop_1'), 0.3],
              [$r('app.color.yir_cover_stop_2'), 0.48], [$r('app.color.yir_cover_stop_3'), 0.63],
              [$r('app.color.yir_cover_stop_4'), 0.82], [$r('app.color.yir_cover_stop_5'), 1]
            ] })
          if (this.vm.state === 'success') {
            Column() {
              AppButton({ action: () => this.explore() }) {
                Text($r('app.string.year_in_review_announcement_explore')).fontSize(14)
                  .fontColor(wikiTheme.paper)
              }
            }.width('100%').height('100%').justifyContent(FlexAlign.End)
              .alignItems(HorizontalAlign.Center).padding(16).hitTestBehavior(HitTestMode.Transparent)
          }
        }
        this.topBar()
        if (this.showLoginDialog) {
          Column() {
            WikipediaAlertDialog({
              title: this.vm.isDataRich ? $r('app.string.year_in_review_login_dialog_title_data') :
                $r('app.string.year_in_review_login_dialog_title_nodata'),
              message: this.vm.isDataRich ? $r('app.string.year_in_review_login_dialog_body_data') :
                $r('app.string.year_in_review_login_dialog_body_nodata'),
              confirmButtonText: $r('app.string.year_in_review_login_dialog_positive'),
              dismissButtonText: $r('app.string.year_in_review_login_dialog_negative'),
              onDismissRequest: () => { this.showLoginDialog = false },
              onConfirmButtonClick: () => this.login(),
              onDismissButtonClick: () => this.proceed()
            })
          }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            .backgroundColor($r('app.color.yir_cover_scrim'))
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
