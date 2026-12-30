// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/atoms/RoomPreviewTitleAtom.kt
@ComponentV2
export struct ElementRoomPreviewTitleAtom {
  @Param title: ResourceStr = ''
  @Param fontStyle: FontStyle = FontStyle.Normal
  @Param style: Font = { size: 24, weight: FontWeight.Bold }

  build() {
    Text(this.title).font(this.style).fontStyle(this.fontStyle).textAlign(TextAlign.Center).fontColor($r('app.color.compound_text_primary'))
  }
}
