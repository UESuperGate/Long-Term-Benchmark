export interface SenderProfile {
  displayName?: string
  displayNameAmbiguous?: boolean
  status?: string
  color?: ResourceColor
}
// Implementation: MessagesPage
// libraries/matrixui/src/main/kotlin/io/element/android/libraries/matrix/ui/messages/sender/SenderName.kt
@ComponentV2
export struct ElementSenderName {
  @Param senderId?: string = undefined
  @Param senderProfile?: Object = undefined
  @Param senderNameMode?: Object = undefined

  private profile(): SenderProfile | undefined { return this.senderProfile as SenderProfile | undefined }
  build() {
    Row({ space: 4 }) {
      Text(this.profile()?.displayName || this.senderId || '').fontSize(this.senderNameMode === 'Reply' ? 14 : 16)
        .fontWeight(FontWeight.Medium).fontColor(this.profile()?.color ?? $r('app.color.compound_text_primary')).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).flexShrink(1)
      if (this.profile()?.displayNameAmbiguous && this.profile()?.displayName) {
        Text(this.senderId).fontSize(14).fontColor($r('app.color.compound_text_secondary')).maxLines(1)
      }
      if (this.senderNameMode !== 'Reply' && this.profile()?.status) {
        Text(this.profile()?.status).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }
    }
  }
}
