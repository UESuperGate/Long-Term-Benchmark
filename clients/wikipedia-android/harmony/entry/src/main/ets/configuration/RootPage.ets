import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from './WikiTheme'
import { WikiTopAppBar } from './components/WikiTopAppBar/WikiTopAppBar'
import { SettingsRow } from './components/SettingsRow/SettingsRow'
import { SettingsSection } from './components/SettingsSection/SettingsSection'
import { EventPlatform } from '../telemetry/EventPlatform'
import { common } from '@kit.AbilityKit'

@Builder
export function RootPageBuilder() {
  RootPage()
}

@ComponentV2
export struct RootPage {
  private pathStack: NavPathStack = new NavPathStack()

  private stringValue(resource: Resource): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(resource.id)
  }

  private navigate(route: string, elementId: string): void {
    EventPlatform.testKitchen(this.getUIContext().getHostContext() as common.UIAbilityContext,
      'settings', 'click', elementId)
    this.pathStack.pushPathByName(route, {} as RoutePayload)
  }

  @Builder
  private communitySettings() {
    SettingsRow({
      title: $r('app.string.home_feed_settings_modules_title'),
      subtitle: this.stringValue($r('app.string.home_feed_settings_community_subtitle')),
      action: () => this.navigate('CommunityModulePage', 'feed_modules_community')
    })
  }

  @Builder
  private forYouSettings() {
    SettingsRow({
      title: $r('app.string.home_feed_settings_modules_title'),
      subtitle: this.stringValue($r('app.string.home_feed_settings_for_you_subtitle')),
      action: () => this.navigate('ForYouModulePage', 'feed_modules_for_you')
    })
    SettingsRow({
      title: $r('app.string.home_feed_settings_whats_driving_title'),
      subtitle: this.stringValue($r('app.string.home_feed_settings_whats_driving_subtitle')),
      action: () => this.navigate('FeedConfigurationPage', 'feed_data_info')
    })
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({
          title: $r('app.string.home_feed_settings_title'),
          onNavigationClick: () => this.pathStack.pop()
        })
        Scroll() {
          Column({ space: 34 }) {
            SettingsRow({
              title: $r('app.string.home_feed_settings_default_view_title'),
              subtitle: this.stringValue($r('app.string.home_feed_settings_default_view_subtitle')),
              action: () => this.navigate('DefaultFeedViewPage', 'feed_default_view')
            })
            SettingsSection({
              title: $r('app.string.explore_feed_community_tab_label'),
              content: () => { this.communitySettings() }
            })
            SettingsSection({
              title: $r('app.string.explore_feed_for_you_tab_label'),
              content: () => { this.forYouSettings() }
            })
          }.width('100%').padding({ top: 24 }).alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        .backgroundColor(wikiTheme.paper)
    }
    .hideTitleBar(true).backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
