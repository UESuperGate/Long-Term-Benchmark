import { wikiTheme } from './WikiTheme'
import { WikiTopAppBar } from './components/WikiTopAppBar/WikiTopAppBar'
import { DefaultFeedView, DefaultFeedViewPageViewModel } from './viewmodel/DefaultFeedViewPageViewModel'
import { common } from '@kit.AbilityKit'
import { EventPlatform } from '../telemetry/EventPlatform'

@Builder
export function DefaultFeedViewPageBuilder() {
  DefaultFeedViewPage()
}

@ComponentV2
export struct DefaultFeedViewPage {
  @Local private vm: DefaultFeedViewPageViewModel = new DefaultFeedViewPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  aboutToAppear(): void {
    this.vm.load(this.getUIContext().getHostContext() as common.UIAbilityContext)
  }

  private choose(value: DefaultFeedView): void {
    EventPlatform.testKitchen(this.getUIContext().getHostContext() as common.UIAbilityContext,
      'settings', 'click', 'feed_default_view_select', value)
    if (this.vm.select(value)) {
      this.getUIContext().getPromptAction().showToast({
        message: $r('app.string.home_feed_settings_default_view_confirm')
      })
    }
  }

  @Builder
  private choice(value: DefaultFeedView) {
    Row({ space: 8 }) {
      Radio({ value, group: 'defaultFeed' }).checked(this.vm.selection === value)
        .radioStyle({ checkedBackgroundColor: wikiTheme.primary,
          uncheckedBorderColor: wikiTheme.primary })
        .margin({ left: 24, top: 8 }).hitTestBehavior(HitTestMode.None)
      Column() {
        Text(value === 'COMMUNITY' ? $r('app.string.explore_feed_community_tab_label') :
          $r('app.string.explore_feed_for_you_tab_label'))
          .fontSize(16).fontColor(wikiTheme.primary)
        Text(value === 'COMMUNITY' ? $r('app.string.explore_feed_preference_community_content_title') :
          $r('app.string.explore_feed_preference_personalized_content_title'))
          .fontSize(14).fontColor(wikiTheme.secondary).margin({ top: 4 })
      }.layoutWeight(1).padding({ top: 8, bottom: 8, right: 24 })
        .alignItems(HorizontalAlign.Start)
    }.width('100%').alignItems(VerticalAlign.Top).onClick(() => this.choose(value))
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({ title: $r('app.string.home_feed_settings_default_view_title'),
          onNavigationClick: () => this.pathStack.pop() })
        Scroll() {
          Column() {
            this.choice('COMMUNITY')
            this.choice('PERSONALIZED')
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        .backgroundColor(wikiTheme.paper)
    }
    .hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
