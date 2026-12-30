import { common } from '@kit.AbilityKit'
import { wikiTheme, WikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { InitialOnboardingPageViewModel } from './viewmodel/InitialOnboardingPageViewModel'
import { showDarkSystemBars, restoreSystemBars, SystemBarSnapshot } from '../configuration/SystemBars'

@Builder
export function InitialOnboardingPageBuilder() {
  InitialOnboardingPage()
}

@ComponentV2
export struct InitialOnboardingPage {
  private pathStack: NavPathStack = new NavPathStack()
  private vm: InitialOnboardingPageViewModel = new InitialOnboardingPageViewModel()
  private introTheme: WikiTheme = new WikiTheme()
  @Local viewport: number = 0
  private previousBars?: SystemBarSnapshot
  private barsVisible: boolean = false

  aboutToAppear(): void {
    this.introTheme.select(2)
    this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext)
  }

  @Computed
  get theme(): WikiTheme {
    return this.vm.step === 0 ? this.introTheme : wikiTheme
  }

  private openLink(link: string): void {
    this.vm.visit(this.getUIContext().getHostContext() as common.UIAbilityContext, link)
  }

  @Builder
  heading(title: Resource) {
    Text(title).fontSize(28).lineHeight(36).fontWeight(FontWeight.Medium)
      .fontColor(this.theme.primary).width('100%').padding({ left: 24, right: 24, top: 16, bottom: 16 })
  }

  @Builder
  bodyText(label: Resource) {
    Text(label).fontSize(16).lineHeight(24).fontColor(this.theme.primary)
      .width('100%').padding({ left: 24, right: 24 })
  }

  @Builder
  intro() {
    Column() {
      Column() {
        Image($r('app.media.feed_header_wordmark')).width(20 * 196.84 / 29.84).height(20)
          .supportSvg2(true).colorFilter(tintFilter(this.introTheme.primary))
          .accessibilityText($r('app.string.app_name_prod')).accessibilityDescription($r('app.string.app_name_prod')).margin({ top: 24, bottom: 40 })
        this.heading($r('app.string.onboarding_fresh_install_knowledge_title'))
        this.bodyText($r('app.string.onboarding_fresh_install_knowledge_text'))
        Row() {
          Text($r('app.string.onboarding_fresh_install_knowledge_learn_more'))
            .width('100%').fontSize(16).lineHeight(24).fontWeight(FontWeight.Bold)
            .fontColor(this.introTheme.progressive).onClick(() => this.openLink('about'))
        }.width('100%').padding(24)
      }.width('100%')
      Image($r('app.media.ic_onboarding_knowledge')).width('100%').aspectRatio(360 / 242)
        .objectFit(ImageFit.Contain)
    }.width('100%').constraintSize({ minHeight: this.viewport }).justifyContent(FlexAlign.SpaceBetween)
  }

  @Builder
  languageList() {
    List({ space: 16 }) {
      ForEach(this.vm.languages, (code: string, index: number) => {
        ListItem() {
          Column() {
            if (index === 0) {
              Divider().strokeWidth(0.5).color(wikiTheme.border).margin({ bottom: 16 })
            }
            Text(this.vm.displayName(code)).fontSize(16).lineHeight(24)
              .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
            if (index === 0) {
              Text($r('app.string.onboarding_app_languages_primary')).fontSize(14)
                .lineHeight(20).fontColor(wikiTheme.secondary)
            }
            Divider().strokeWidth(0.5).color(wikiTheme.border).margin({ top: 16 })
          }.width('100%').alignItems(HorizontalAlign.Start)
        }
      }, (code: string, index: number) => code + ':' + index.toString())
    }.id('onboarding_language_list').height(120).width('100%').padding({ left: 24, right: 24 })
    .margin({ top: 16 }).scrollBar(BarState.Auto).scrollBarColor(wikiTheme.inactive)
    .nestedScroll({ scrollForward: NestedScrollMode.SELF_FIRST, scrollBackward: NestedScrollMode.SELF_FIRST })
    Text($r('app.string.onboarding_app_languages_add_button'))
      .fontSize(16).lineHeight(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.progressive)
      .margin({ left: 24, right: 24 }).padding({ top: 24, bottom: 24 })
      .onClick(() => this.vm.editLanguages(this.pathStack))
  }

  @Builder
  details(picture: Resource, title: Resource) {
    Column() {
      Row() {
        Image(picture).width(124).height(124).objectFit(ImageFit.Contain).accessibilityText(title).accessibilityDescription(title)
      }.width('100%').justifyContent(FlexAlign.Center).margin({ bottom: 24 })
      this.heading(title)
      if (this.vm.step === 1) {
        Column() {
          HtmlText({
            text: this.getUIContext().getHostContext()?.resourceManager.getStringSync(
              $r('app.string.onboarding_data_privacy_text').id) ?? '',
            style: { size: 16 }, lineHeight: 24, color: wikiTheme.primary, linkStyle: wikiTheme.progressive,
            linkBold: true,
            linkInteractionListener: (url: string) => this.openLink(url)
          })
        }.width('100%').padding({ left: 24, right: 24 }).alignItems(HorizontalAlign.Start)
      } else {
        this.bodyText($r('app.string.onboarding_app_languages_text'))
        this.languageList()
      }
    }.width('100%').constraintSize({ minHeight: this.viewport })
    .alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center)
  }

  build() {
    NavDestination() {
      Column() {
        if (this.vm.step === 0) {
          Scroll() {
            this.intro()
          }.align(Alignment.TopStart).width('100%').layoutWeight(1).scrollBar(BarState.Off)
            .onAreaChange((_, area) => { this.viewport = Number(area.height) })
        } else if (this.vm.step === 1) {
          Scroll() {
            this.details($r('app.media.ic_onboarding_puzzle'), $r('app.string.onboarding_data_privacy_title'))
          }.align(Alignment.TopStart).width('100%').layoutWeight(1).scrollBar(BarState.Off)
            .onAreaChange((_, area) => { this.viewport = Number(area.height) })
        } else {
          Scroll() {
            this.details($r('app.media.yir_puzzle_stone'), $r('app.string.onboarding_app_languages_title'))
          }.align(Alignment.TopStart).width('100%').layoutWeight(1).scrollBar(BarState.Off)
            .onAreaChange((_, area) => { this.viewport = Number(area.height) })
        }
        if (this.vm.step !== 0) {
          Divider().strokeWidth(1).color(wikiTheme.border)
        }
        Row() {
          Image($r('app.media.ic_arrow_forward_black_24dp')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(this.theme.progressive))
            .accessibilityText($r('app.string.nav_item_forward')).accessibilityDescription($r('app.string.nav_item_forward')).onClick(() => this.vm.next(this.pathStack))
        }.width('100%').justifyContent(FlexAlign.End)
      }.width('100%').height('100%')
      .background(this.theme.paper, {
        ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM]
      })
    }.hideTitleBar(true).backgroundColor(this.theme.paper)
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
    .onShown(() => {
      this.barsVisible = true
      void showDarkSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext)
        .then((previous: SystemBarSnapshot | undefined) => {
          this.previousBars = previous
          if (!this.barsVisible) void restoreSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext, previous)
        })
    })
    .onHidden(() => {
      this.barsVisible = false
      void restoreSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext, this.previousBars)
    })
  }
}
