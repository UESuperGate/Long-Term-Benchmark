// Embedded shell child placeholder. The ImageEditorPage unit replaces this content.
@ComponentV2
export struct ImageEditorPage {
  @Param onNavigate: (name: string) => void = (_name: string) => {}

  build() {
    Column() {}
    .width('100%')
    .height('100%')
  }
}
