import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { OnboardingItem, OnboardingListItem } from '../configuration/components/OnboardingListItem/OnboardingListItem'
import { TwoButtonBottomBar } from '../configuration/components/TwoButtonBottomBar/TwoButtonBottomBar'
import { ExploreFeedUpdatePromptPageViewModel } from './viewmodel/ExploreFeedUpdatePromptPageViewModel'
import { common } from '@kit.AbilityKit'
import { EventPlatform } from '../telemetry/EventPlatform'

@Builder
export function ExploreFeedUpdatePromptPageBuilder() {
  ExploreFeedUpdatePromptPage()
}

@ComponentV2
export struct ExploreFeedUpdatePromptPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ExploreFeedUpdatePromptPageViewModel = new ExploreFeedUpdatePromptPageViewModel()

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    this.vm.markShown(context)
    EventPlatform.testKitchen(context, 'feed_announce', 'impression')
  }

  private useDefaults(): void {
    EventPlatform.testKitchen(this.getUIContext().getHostContext() as common.UIAbilityContext,
      'feed_announce', 'click', 'accept_default')
    this.pathStack.pop(true)
  }

  private customizeFeed(): void {
    // Android sends RESULT_OK to Home, opens Personalization, then finishes this activity.
    EventPlatform.testKitchen(this.getUIContext().getHostContext() as common.UIAbilityContext,
      'feed_announce', 'click', 'customize_feed')
    this.pathStack.pop(true)
    this.pathStack.pushPathByName('PersonalizationPage', {} as RoutePayload)
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column() {
            Text($r('app.string.explore_feed_new_update_prompt_title'))
              .fontSize(32).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
              .textAlign(TextAlign.Center).width('100%')
              .padding({ top: 58, bottom: 32 })
            ForEach(this.vm.items, (item: OnboardingItem, index: number) => {
              OnboardingListItem({ item: item }).width('100%').margin({ bottom: 24 })
            }, (item: OnboardingItem, index: number) => index.toString())
          }.width('100%').padding({ left: 24, right: 24 }).alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        TwoButtonBottomBar({
          primaryButtonText: $r('app.string.explore_feed_new_update_prompt_primary_button_text'),
          secondaryButtonText: $r('app.string.explore_feed_new_update_prompt_secondary_button_text'),
          onPrimaryOnClick: () => this.customizeFeed(),
          onSecondaryOnClick: () => this.useDefaults()
        }).width('100%').padding(16)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        .backgroundColor(wikiTheme.paper)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
      .onBackPressed(() => { this.pathStack.pop(true); return true })
  }
}
