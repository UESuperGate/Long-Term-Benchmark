// VerifyIdentityActivity immediately replaces its content with
// VerifyIdentityFragment, passing through the incoming identity parameters.
@Builder
export function VerifyIdentityPageBuilder() {
  VerifyIdentityPage()
}

@ComponentV2
export struct VerifyIdentityPage {
  build() {
    NavDestination() {
      Column() {}
        .width('100%')
        .height('100%')
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      // The fragment is a separately migrated unit. Replacing this host
      // preserves the Android activity's single back-stack entry.
      ctx.pathStack.replacePathByName('VerifyIdentityPage2', ctx.pathInfo.param as Object)
    })
  }
}
