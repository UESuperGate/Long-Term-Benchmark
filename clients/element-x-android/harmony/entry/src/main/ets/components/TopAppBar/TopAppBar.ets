// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/TopAppBar.kt
@ComponentV2
export struct ElementTopAppBar {
  @Param titleStyle: Font = { size: 22 }
  @Param titleStr?: string = undefined
  @BuilderParam navigationIcon?: () => void
  @BuilderParam actions?: () => void
  @Param windowInsets?: Object = undefined
  @Param colors?: Object = undefined
  @Param scrollBehavior?: Object = undefined

  build() {
    Row() {
      if (this.navigationIcon) { this.navigationIcon() }
      Text(this.titleStr ?? '').font(this.titleStyle).fontColor($r('app.color.compound_text_primary')).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1).margin({ left: 12 })
      if (this.actions) { this.actions() }
    }.height(64).width('100%').padding({ left: 8, right: 4 })
  }
}
