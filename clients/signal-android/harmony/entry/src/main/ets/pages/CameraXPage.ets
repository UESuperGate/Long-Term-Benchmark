// Embedded shell child placeholder. The CameraXPage unit replaces this content.
@ComponentV2
export struct CameraXPage {
  @Param onNavigate: (name: string) => void = (_name: string) => {}

  build() {
    Column() {}
    .width('100%')
    .height('100%')
  }
}
