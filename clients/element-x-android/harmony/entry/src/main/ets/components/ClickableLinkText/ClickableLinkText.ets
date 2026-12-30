// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/ClickableLinkText.kt
@ComponentV2
export struct ElementClickableLinkText {
  @Param text?: string = undefined
  @Param interactionSource?: Object = undefined
  @Param linkify: boolean = true
  @Param linkAnnotationTag?: string = undefined
  @Event uiOnClick?: () => void
  @Event onLongClick?: () => void
  @Param style?: Font = undefined
  @Param color?: ResourceColor = undefined
  @Param inlineContent?: Object = undefined

  build() {
    Text(this.text ?? '').font(this.style ?? { size: 16 }).fontColor(this.color ?? $r('app.color.compound_text_primary'))
      .enableDataDetector(this.linkify)
      .gesture(GestureGroup(GestureMode.Exclusive, TapGesture().onAction(() => this.uiOnClick?.()), LongPressGesture().onAction(() => this.onLongClick?.())))
  }
}
