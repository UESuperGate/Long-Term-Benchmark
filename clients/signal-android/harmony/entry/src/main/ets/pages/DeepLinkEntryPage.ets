// DeepLinkEntryActivity has no visual content. It forwards the incoming URI
// to MainActivity after the application-state guard has completed.
@Builder
export function DeepLinkEntryPageBuilder() {
  DeepLinkEntryPage()
}

@ComponentV2
export struct DeepLinkEntryPage {
  build() {
    NavDestination() {
      Column() {
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      // TODO(data-layer): apply the application-state guard and forward the
      // incoming URI to the root MainPage before revealing it.
      ctx.pathStack.clear()
    })
  }
}
