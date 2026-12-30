import { tintFilter } from '../IconTint'
// Implementation: HomePage
// features/location/impl/src/main/kotlin/io/element/android/features/location/impl/common/ui/LocationFloatingActionButton.kt
@ComponentV2
export struct ElementLocationFloatingActionButton {
  @Param isMapCenteredOnUser?: boolean = undefined
  @Event uiOnClick?: () => void

  build() {
    Image(this.isMapCenteredOnUser ? $r('app.media.ic_compound_location_navigator_centred') : $r('app.media.ic_compound_location_navigator')).width(48).height(48).padding(12)
      .backgroundColor($r('app.color.compound_bg_canvas_default')).borderRadius(24).supportSvg2(true).colorFilter(tintFilter($r('app.color.compound_icon_primary')))
      .accessibilityText($r('app.string.a11y_move_the_map_to_my_location')).accessibilityDescription($r('app.string.a11y_move_the_map_to_my_location'))
      .onClick(() => this.uiOnClick?.())
  }
}
