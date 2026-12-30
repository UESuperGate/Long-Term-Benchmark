import { ElementAnnouncement } from '../Announcement/Announcement'
// Implementation: HomePage
// features/announcement/api/src/main/kotlin/io/element/android/features/announcement/api/AnnouncementService.kt
@ComponentV2
export struct ElementAnnouncementService {


  @Param title?: string = undefined
  @Param description?: string = undefined
  @Event onDismiss?: () => void
  build() {
    if (this.title) { ElementAnnouncement({ title: this.title, description: this.description, onDismiss: this.onDismiss }) }
  }
}
