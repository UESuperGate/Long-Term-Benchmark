import { wikiTheme } from './WikiTheme'
import { HomeFeedSettingsParams } from './model/HomeFeedSettingsPage/HomeFeedSettingsParams'
import { HomeFeedSettingsPageViewModel } from './viewmodel/HomeFeedSettingsPageViewModel'

@Builder
export function HomeFeedSettingsPageBuilder() {
  HomeFeedSettingsPage()
}

@ComponentV2
export struct HomeFeedSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: HomeFeedSettingsPageViewModel = new HomeFeedSettingsPageViewModel()

  build() {
    NavDestination() {
      // The Android activity hosts the four child destinations and has no UI of its own.
      Column() {}.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const params = (ctx.pathInfo.param as HomeFeedSettingsParams) ?? {}
        const route = this.vm.selectStartDestination(params.startDestination ?? params.start_destination)
        this.pathStack.replacePathByName(route, {})
      })
  }
}
