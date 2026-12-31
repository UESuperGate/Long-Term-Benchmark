@Builder
export function MyStoriesPageBuilder() {
  MyStoriesPage()
}

@ComponentV2
export struct MyStoriesPage {
  build() {
    NavDestination() {
      Column() {}
        .width('100%')
        .height('100%')
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      // MyStoriesActivity installs MyStoriesFragment immediately.
      ctx.pathStack.replacePathByName('MyStoriesPage2', ctx.pathInfo.param as Object)
    })
  }
}
