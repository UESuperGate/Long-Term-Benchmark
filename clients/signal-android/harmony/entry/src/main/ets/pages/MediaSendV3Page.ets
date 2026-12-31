@Builder
export function MediaSendV3PageBuilder() {
  MediaSendV3Page()
}

@ComponentV2
export struct MediaSendV3Page {
  build() {
    NavDestination() {
      Column() {
        Text($r('app.string.MediaSelectScreen__signal_needs_permission_to_show_your_photos_and_videos'))
          .textAlign(TextAlign.Center)
        Button($r('app.string.MediaSelectScreen__allow_access'))
          .enabled(false)
          .margin({ top: 20 })
      }
      .padding({ left: 30, right: 30 })
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    }
    .title($r('app.string.MediaSelectScreen__gallery'))
  }
}
