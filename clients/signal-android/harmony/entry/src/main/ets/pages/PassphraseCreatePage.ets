@Builder
export function PassphraseCreatePageBuilder() {
  PassphraseCreatePage()
}

@ComponentV2
export struct PassphraseCreatePage {
  private pathStack: NavPathStack = new NavPathStack()

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        LoadingProgress()
          .width(75)
          .height(75)
          .padding(10)
        Image($r('app.media.ic_launcher_foreground'))
          .width(108)
          .height(108)
          .translate({ y: -111.5 })
          .accessibilityText($r('app.string.PassphrasePromptActivity_watermark_content_description'))
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.core_ultramarine'))
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      // TODO(data-layer): Generate and cache the master secret and identity keys before continuing.
    })
  }
}
