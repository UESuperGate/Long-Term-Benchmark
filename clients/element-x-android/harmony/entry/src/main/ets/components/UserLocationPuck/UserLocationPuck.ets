import { Location } from './UserLocationPuckModels'
// Implementation: HomePage
// features/location/impl/src/main/kotlin/io/element/android/features/location/impl/common/ui/UserLocationPuck.kt
@ComponentV2
export struct ElementUserLocationPuck {
  @Param cameraState?: Object = undefined
  @Param location?: Location = undefined

  build() {
    if (this.location) {
      Circle().width(16).height(16).fill($r('app.color.compound_icon_accent_primary')).stroke($r('app.color.compound_bg_canvas_default')).strokeWidth(2)
    }
  }
}
