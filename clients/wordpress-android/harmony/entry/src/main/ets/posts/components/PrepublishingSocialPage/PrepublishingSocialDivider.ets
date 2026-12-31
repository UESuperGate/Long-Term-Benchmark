// androidx.compose.material3.HorizontalDivider; prepublishing list dividers use listDivider (onSurface 12%).
@ComponentV2
export struct PrepublishingSocialDivider {
  build() {
    Column()
      .width('100%')
      .height(1)
      .backgroundColor($r('app.color.chucker_color_on_surface'))
      .opacity(0.12)
  }
}