// libraries/designsystem/src/main/kotlin/io/element/android/libraries/designsystem/atomic/atoms/RoomPreviewDescriptionAtom.kt
@ComponentV2
export struct ElementRoomPreviewDescriptionAtom {
  @Param description: ResourceStr = ''
  @Param maxLines: number = 2147483647

  build() {
    Text(this.description).fontSize(16).textAlign(TextAlign.Center).fontColor($r('app.color.compound_text_primary'))
      .maxLines(this.maxLines).textOverflow({ overflow: TextOverflow.Ellipsis })
  }
}
