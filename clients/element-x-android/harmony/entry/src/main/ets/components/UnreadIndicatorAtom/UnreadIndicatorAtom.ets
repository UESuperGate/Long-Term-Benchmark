import { ElementCounterAtom } from '../CounterAtom/CounterAtom'
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/atoms/UnreadIndicatorAtom.kt
@ComponentV2
export struct ElementUnreadIndicatorAtom {
  @Param uiSize: number = 12
  @Param count?: number = undefined
  @Param color: ResourceColor = $r('app.color.compound_icon_accent_tertiary')
  @Param isVisible: boolean = true
  @Param contentDescription: string = ''
  @Param uiBorder: BorderOptions = {}
  @Param contentPadding: Padding = {}

  build() {
    Row() {
      if (!this.isVisible) {
        Row().width(this.uiSize).height(this.uiSize)
      } else if (this.count !== undefined) {
        ElementCounterAtom({ count: this.count, containerColor: this.color, contentPadding: this.contentPadding,
          contentColor: $r('app.color.compound_bg_canvas_default'), textStyle: { size: 14, weight: FontWeight.Medium } })
          .border(this.uiBorder).borderRadius(100).accessibilityText(this.contentDescription).accessibilityDescription(this.contentDescription)
      }
    }
  }
}
