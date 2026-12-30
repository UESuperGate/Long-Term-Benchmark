// Implementation: HomePage
// features/location/impl/src/main/kotlin/io/element/android/features/location/impl/common/ui/MapBottomSheetScaffold.kt
@ComponentV2
export struct ElementMapBottomSheetScaffold {
  @Param customMapTilerConfig?: Object = undefined
  @Param scaffoldState?: Object = undefined
  @Param cameraState?: Object = undefined
  @Param mapOptions?: Object = undefined
  @Param sheetPeekHeight?: number = undefined
  @BuilderParam sheetDragHandle?: () => void
  @Param sheetSwipeEnabled: boolean = true
  @BuilderParam topBar?: () => void
  @BuilderParam snackbarHost?: () => void
  @BuilderParam sheetContent?: () => void
  @BuilderParam mapContent?: () => void
  @BuilderParam overlayContent?: () => void

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.mapContent) { this.mapContent() }
      if (this.overlayContent) { this.overlayContent() }
      Column() {
        if (this.topBar) { this.topBar() }
        Blank()
        if (this.snackbarHost) { this.snackbarHost() }
        Column() {
          if (this.sheetDragHandle) { this.sheetDragHandle() }
          if (this.sheetContent) { this.sheetContent() }
        }.constraintSize({ minHeight: this.sheetPeekHeight ?? 0 }).width('100%').backgroundColor($r('app.color.compound_bg_canvas_default'))
      }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
    }.width('100%').height('100%')
  }
}
