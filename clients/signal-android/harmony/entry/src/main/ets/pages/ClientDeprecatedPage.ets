@Builder
export function ClientDeprecatedPageBuilder() {
  ClientDeprecatedPage()
}

@ComponentV2
export struct ClientDeprecatedPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private warningVisible: boolean = false

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        Column() {
          Column() {
            Image($r('app.media.ic_signal_logo_large'))
            Text($r('app.string.ClientDeprecatedActivity_update_signal'))
              .fontWeight(FontWeight.Bold)
              .textAlign(TextAlign.Center)
              .width('100%')
              .margin({ top: 27 })
            Text($r('app.string.ClientDeprecatedActivity_this_version_of_the_app_is_no_longer_supported'))
              .textAlign(TextAlign.Center)
              .width('100%')
              .margin({ top: 12 })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)

          Button($r('app.string.ClientDeprecatedActivity_update'))
            .width('100%')
            .height(44)
            .backgroundColor($r('app.color.signal_colorPrimary'))
            .fontColor($r('app.color.signal_colorOnPrimary'))
            .onClick(() => {
              // UNWIRED: ClientDeprecatedActivity.java:54-55 — platform update destination requires integration.
            })
          Button($r('app.string.ClientDeprecatedActivity_dont_update'))
            .width('100%')
            .height(44)
            .backgroundColor(Color.Transparent)
            .fontColor($r('app.color.low_priority_button_text_color'))
            .onClick(() => { this.warningVisible = true })
        }
        .width('100%')
        .height('100%')
        .padding({ left: 32, right: 32, top: 20, bottom: 20 })

        if (this.warningVisible) {
          Column() {
            Text($r('app.string.ClientDeprecatedActivity_warning'))
              .fontWeight(FontWeight.Bold)
              .width('100%')
            Text($r('app.string.ClientDeprecatedActivity_your_version_of_signal_has_expired_you_can_view_your_message_history'))
              .width('100%')
              .margin({ top: 12 })
            Row() {
              Button($r('app.string.AddUsernameScreen__cancel'))
                .onClick(() => { this.warningVisible = false })
              Button($r('app.string.ClientDeprecatedActivity_dont_update'))
                .onClick(() => {
                  // TODO(data-layer): mark CLIENT_DEPRECATED finished, then pop after the repository callback.
                  this.warningVisible = false
                })
            }
            .width('100%')
            .justifyContent(FlexAlign.End)
            .margin({ top: 20 })
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding(24)
          .backgroundColor($r('app.color.signal_colorSurface'))
        }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
    .onBackPressed(() => {
      if (this.warningVisible) { this.warningVisible = false }
      return true
    })
  }
}
