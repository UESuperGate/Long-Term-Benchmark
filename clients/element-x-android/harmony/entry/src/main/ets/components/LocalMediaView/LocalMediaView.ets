import { ElementAttachmentThumbnail } from '../AttachmentThumbnail/AttachmentThumbnail'
import { LocalMedia, MediaInfo } from './LocalMediaViewModels'
// Implementation: HomePage
// libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/local/LocalMediaView.kt
@ComponentV2
export struct ElementLocalMediaView {
  @Param localMedia?: LocalMedia = undefined
  @Param bottomPaddingInPixels?: number = undefined
  @Param audioFocus?: Object = undefined
  @Event uiOnClick?: () => void
  @Event onOpenWith?: () => void
  @Param textFileViewer?: Object = undefined
  @Param forPreview?: boolean = undefined
  @Param isDisplayed: boolean = true
  @Param isUserSelected: boolean = false
  @Param localMediaViewState?: Object = undefined
  @Param mediaInfo?: MediaInfo = undefined

  build() {
    if (this.localMedia) {
      Column({ space: 8 }) {
        if (this.localMedia.info.mimeType.startsWith('image/')) {
          Image(String(this.localMedia.uri)).width('100%').height('100%').objectFit(ImageFit.Contain)
        } else if (this.localMedia.info.mimeType.startsWith('video/') || this.localMedia.info.mimeType.startsWith('audio/')) {
          Video({ src: String(this.localMedia.uri) }).controls(true).width('100%')
        } else {
          ElementAttachmentThumbnail()
          Text(this.localMedia.info.filename).fontColor($r('app.color.compound_text_primary'))
          Text(this.localMedia.info.formattedFileSize).fontColor($r('app.color.compound_text_secondary'))
            .onClick(() => this.onOpenWith?.())
        }
      }.justifyContent(FlexAlign.Center).width('100%').height('100%').onClick(() => this.uiOnClick?.())
    }
  }
}
