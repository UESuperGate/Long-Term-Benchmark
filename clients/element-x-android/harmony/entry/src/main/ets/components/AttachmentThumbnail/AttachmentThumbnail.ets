// Implementation: HomePage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/components/AttachmentThumbnail.kt
@ComponentV2
export struct ElementAttachmentThumbnail {
  @Param info?: Object = undefined
  @Param thumbnailSize: number = 32
  @Param uiBackgroundColor?: ResourceColor = undefined

  build() {
    Image(typeof this.info === 'string' ? this.info : $r('app.media.ic_compound_attachment')).width(this.thumbnailSize).height(this.thumbnailSize)
      .objectFit(ImageFit.Cover).borderRadius(4).backgroundColor(this.uiBackgroundColor ?? $r('app.color.compound_bg_subtle_secondary'))
  }
}
