import { tintFilter } from '../IconTint'
// Implementation: HomePage
// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/components/LocationPin.kt
@ComponentV2
export struct ElementLocationPin {
  @Param variant?: Object = undefined

  build() {
    Image($r('app.media.ic_compound_location_pin')).width(42).height(42).supportSvg2(true).colorFilter(tintFilter(this.variant === 'Disabled' ? $r('app.color.compound_icon_disabled') : $r('app.color.compound_icon_accent_primary')))
  }
}
