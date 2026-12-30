import { ElementLocalMediaView } from '../LocalMediaView/LocalMediaView'
import { LocalMedia, MediaInfo } from './DefaultLocalMediaRendererModels'
// Implementation: HomePage
// libraries/mediaviewer/impl/src/main/kotlin/io/element/android/libraries/mediaviewer/impl/local/DefaultLocalMediaRenderer.kt
@ComponentV2
export struct ElementDefaultLocalMediaRenderer {
  @Param localMedia?: LocalMedia = undefined

  build() {
    ElementLocalMediaView({ localMedia: this.localMedia })
  }
}
