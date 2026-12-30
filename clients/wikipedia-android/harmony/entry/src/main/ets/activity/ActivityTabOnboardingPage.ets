import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { OnboardingListItem, OnboardingItem } from '../configuration/components/OnboardingListItem/OnboardingListItem'
import { TwoButtonBottomBar } from '../configuration/components/TwoButtonBottomBar/TwoButtonBottomBar'
import { ActivityTabOnboardingPageViewModel } from './viewmodel/ActivityTabOnboardingPageViewModel'

@Builder
export function ActivityTabOnboardingPageBuilder() {
  ActivityTabOnboardingPage()
}

@ComponentV2
export struct ActivityTabOnboardingPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ActivityTabOnboardingPageViewModel = new ActivityTabOnboardingPageViewModel()

  private learnMore(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    this.vm.markShown(context)
    const url = context?.resourceManager.getStringSync($r('app.string.activity_tab_url')) ?? ''
    if (url) {
      context?.openLink(url).catch(() => {})
    }
  }

  private continueToActivity(): void {
    this.vm.markShown(this.getUIContext().getHostContext() as common.UIAbilityContext)
    this.pathStack.pop(true)
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column() {
            Text($r('app.string.activity_tab_onboarding_screen_title'))
              .fontSize(32).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
              .textAlign(TextAlign.Center).width('100%')
              .padding({ top: 58, bottom: 32 })
            ForEach(this.vm.items, (item: OnboardingItem, index: number) => {
              OnboardingListItem({ item: item }).width('100%').margin({ bottom: 24 })
            }, (item: OnboardingItem, index: number) => index.toString())
          }.width('100%').padding({ left: 24, right: 24 }).alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        TwoButtonBottomBar({
          primaryButtonText: $r('app.string.onboarding_continue'),
          secondaryButtonText: $r('app.string.activity_tab_menu_info'),
          onPrimaryOnClick: () => this.continueToActivity(),
          onSecondaryOnClick: () => this.learnMore()
        }).width('100%').padding(16)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        .backgroundColor(wikiTheme.paper)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
      .onBackPressed(() => { this.pathStack.pop(false); return true })
  }
}
