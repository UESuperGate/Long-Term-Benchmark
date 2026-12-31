// ChatWallpaperActivity is a navigation host. Its graph starts at
// ChatWallpaperFragment and receives the activity's original extras.
@Builder
export function ChatWallpaperPageBuilder() {
  ChatWallpaperPage()
}

@ComponentV2
export struct ChatWallpaperPage {
  build() {
    NavDestination() {
      Column()
        .width('100%')
        .height('100%')
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      ctx.pathStack.replacePathByName('ChatWallpaperPage2', ctx.pathInfo.param as Object)
    })
  }
}
