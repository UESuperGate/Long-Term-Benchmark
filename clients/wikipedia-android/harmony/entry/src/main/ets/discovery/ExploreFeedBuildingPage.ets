import { wikiTheme } from '../configuration/WikiTheme'
import { ExploreFeedBuildingAnimation } from './components/ExploreFeedBuildingPage/ExploreFeedBuildingAnimation'
import { ExploreFeedBuildingPageViewModel } from './viewmodel/ExploreFeedBuildingPageViewModel'

@Builder
export function ExploreFeedBuildingPageBuilder() {
  ExploreFeedBuildingPage()
}

@ComponentV2
export struct ExploreFeedBuildingPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: ExploreFeedBuildingPageViewModel = new ExploreFeedBuildingPageViewModel()

  aboutToDisappear(): void {
    this.vm.stop()
  }

  build() {
    NavDestination() {
      Scroll() {
        Column() {
          Text($r('app.string.explore_feed_building_text'))
            .width('100%').fontSize(28).fontWeight(FontWeight.Medium)
            .fontColor(wikiTheme.primary)
          Blank().height(16)
          ExploreFeedBuildingAnimation().width('100%').height(185)
        }.width('100%').padding({ left: 24, right: 24 })
          .alignItems(HorizontalAlign.Center)
      }.width('100%').height('100%').align(Alignment.TopStart)
        .align(Alignment.Center)
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.start(() => this.pathStack.pop({ resultCode: -1 }))
      })
  }
}
