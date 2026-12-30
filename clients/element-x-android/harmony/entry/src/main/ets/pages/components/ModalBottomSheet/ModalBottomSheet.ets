// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/ModalBottomSheet.kt:57
@ComponentV2
export struct ElementModalBottomSheetContent {
  @Param scrollable: boolean = false
  @Param showDragHandle: boolean = true
  @BuilderParam content: () => void

  @Builder
  private dragHandle() {
    Row().width(32).height(4).borderRadius(2)
      .backgroundColor($r('app.color.compound_icon_tertiary'))
  }

  build() {
    Column() {
      if (this.showDragHandle) {
        Row() { this.dragHandle() }.width('100%').justifyContent(FlexAlign.Center)
          .padding({ top: 16, bottom: 16 })
      }
      if (this.scrollable) {
        Scroll() {
          Column() { this.content() }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').align(Alignment.TopStart)
      } else {
        this.content()
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.compound_bg_canvas_default'))
      .borderRadius({ topLeft: 28, topRight: 28 })
  }
}
