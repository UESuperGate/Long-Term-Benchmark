// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/theme/components/ListItem.kt
@ComponentV2
export struct ElementListItem {
  @Param leadingContent?: Object = undefined
  @Param trailingContent?: Object = undefined
  @Param style?: Object = undefined
  @Param uiEnabled: boolean = true
  @Param alwaysClickable: boolean = false
  @Event uiOnClick?: () => void
  @BuilderParam content: () => void

  build() {
    Row({ space: 16 }) {
      if (this.leadingContent) { Image(this.leadingContent as Resource).width(24).height(24) }
      Column({ space: 4 }) {
        this.content()
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      if (this.trailingContent) { Image(this.trailingContent as Resource).width(24).height(24) }
    }.width('100%').constraintSize({ minHeight: 56 }).padding({ left: 16, right: 16, top: 8, bottom: 8 })
    .enabled(this.uiEnabled || this.alwaysClickable).onClick(() => this.uiOnClick?.())
  }
}
