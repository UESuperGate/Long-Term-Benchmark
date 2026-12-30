import { ElementAnnouncementService } from '../AnnouncementService/AnnouncementService'
// Implementation: HomePage
// features/announcement/impl/src/main/kotlin/io/element/android/features/announcement/impl/DefaultAnnouncementService.kt
@ComponentV2
export struct ElementDefaultAnnouncementService {


  @Param title?: string = undefined
  @Param description?: string = undefined
  @Event onDismiss?: () => void
  build() {
    ElementAnnouncementService({ title: this.title, description: this.description, onDismiss: this.onDismiss })
  }
}
