
import { LocalMedia, MediaInfo } from './SampleMediaRendererModels'
// Implementation: MessagesPage
// features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/attachments/preview/SampleMediaRenderer.kt
@ComponentV2
export struct ElementSampleMediaRenderer {
  @Param localMedia?: LocalMedia = undefined


  build() {
    Image($r('app.media.sample_background')).width('100%').height('100%').objectFit(ImageFit.Contain)
  }
}
