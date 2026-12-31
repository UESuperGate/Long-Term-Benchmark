@ComponentV2
export struct WPWebProgressLayout {
  build() {
    Column() {
      LoadingProgress().margin({ top: 16 })
    }.width('100%').height('100%').justifyContent(FlexAlign.Center)
      .hitTestBehavior(HitTestMode.Transparent)
  }
}
