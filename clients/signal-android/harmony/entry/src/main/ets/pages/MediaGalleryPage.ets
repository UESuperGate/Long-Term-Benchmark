// Embedded shell child placeholder. The MediaGalleryPage unit replaces this content.
@ComponentV2
export struct MediaGalleryPage {
  @Param onNavigate: (name: string) => void = (_name: string) => {}

  build() {
    Column() {}
    .width('100%')
    .height('100%')
  }
}
