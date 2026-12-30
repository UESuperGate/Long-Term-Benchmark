// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncIndicator.kt
@ComponentV2
export struct ElementAsyncIndicator {
  @Param text?: string = undefined

  build() {
    Row({ space: 5 }) {
      LoadingProgress().width(12).height(12).color($r('app.color.compound_text_primary'))
      if (this.text) { Text(this.text).fontColor($r('app.color.compound_text_primary')) }
    }.padding(10)
  }
}
