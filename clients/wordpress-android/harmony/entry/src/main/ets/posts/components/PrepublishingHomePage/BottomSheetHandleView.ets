// bottom_sheet_handle_view.xml — minimal private stand-in until ReaderPostPagerPage implements bottom_sheet_handle_view
@ComponentV2
export struct BottomSheetHandleView {
  build() {
    Column() {
      Column()
        .width($r('app.float.bottom_sheet_handle_width'))
        .height($r('app.float.bottom_sheet_handle_height'))
        .margin({ top: $r('app.float.bottom_sheet_handle_margin_top') })
        .borderRadius($r('app.float.bottom_sheet_handle_radius'))
        .opacity($r('app.float.disabled_alpha'))
        .backgroundColor($r('app.color.neutral_30'))
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }
}