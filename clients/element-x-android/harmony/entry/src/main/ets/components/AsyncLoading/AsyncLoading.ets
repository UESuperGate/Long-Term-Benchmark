// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/async/AsyncLoading.kt
@ComponentV2
export struct ElementAsyncLoading {


  build() {
    Row() {
      LoadingProgress().width(40).height(40).color($r('app.color.compound_bg_action_primary_rest'))
    }.width('100%').height(120).justifyContent(FlexAlign.Center)
  }
}
