
// Implementation: MessagesPage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/atoms/PlaybackSpeedButton.kt
@ComponentV2
export struct ElementPlaybackSpeedButton {
  @Param speed?: number = undefined
  @Event uiOnClick?: () => void


  build() {
    Text((this.speed ?? 1).toString() + '×').fontSize(14).fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.compound_icon_secondary')).padding({ left: 8, right: 8, top: 4, bottom: 4 })
      .backgroundColor($r('app.color.compound_bg_canvas_default')).borderRadius(12).onClick(() => this.uiOnClick?.())
  }
}
