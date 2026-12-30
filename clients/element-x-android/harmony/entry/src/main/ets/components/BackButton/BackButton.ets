import { tintFilter } from '../IconTint'
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/button/BackButton.kt
@ComponentV2
export struct ElementBackButton {
  @Event uiOnClick: () => void = () => {}
  @Param imageVector: Resource = $r('app.media.ic_compound_arrow_left')
  @Param contentDescription: Resource = $r('app.string.action_back')
  @Param uiEnabled: boolean = true

  build() {
    Image(this.imageVector).padding(12).width(48).height(48)
      .supportSvg2(true).colorFilter(tintFilter(this.uiEnabled ? $r('app.color.compound_icon_primary') : $r('app.color.compound_icon_disabled')))
      .accessibilityText(this.contentDescription).accessibilityDescription(this.contentDescription).enabled(this.uiEnabled).onClick(() => this.uiOnClick())
  }
}
