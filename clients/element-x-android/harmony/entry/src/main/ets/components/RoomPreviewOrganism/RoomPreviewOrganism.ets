// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/organisms/RoomPreviewOrganism.kt
@ComponentV2
export struct ElementRoomPreviewOrganism {
  @BuilderParam avatar: () => void
  @BuilderParam title: () => void
  @BuilderParam subtitle: () => void
  @BuilderParam description?: () => void
  @BuilderParam memberCount?: () => void

  build() {
    Column() {
      this.avatar()
      Blank().height(16).flexGrow(0)
      this.title()
      Blank().height(8).flexGrow(0)
      this.subtitle()
      if (this.memberCount) {
        Blank().height(8).flexGrow(0)
        this.memberCount()
      }
      if (this.description) {
        Blank().height(16).flexGrow(0)
        this.description()
      }
    }.width('100%')
  }
}
