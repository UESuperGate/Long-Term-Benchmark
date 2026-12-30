// Implementation: HomePage
// libraries/emoji/api/src/main/kotlin/io/element/android/libraries/emoji/api/picker/EmojiPickerRenderer.kt
@ComponentV2
export struct ElementEmojiPickerRenderer {
  @Param state?: Object = undefined
  @Event onSelectEmoji?: (arg0: Object) => void
  @Param selectedEmojis?: Object = undefined
  @BuilderParam contentDescription?: () => void

  build() {
    Column() {
      if (this.contentDescription) { this.contentDescription() }
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.state as string[] ?? [], (emoji: string) => {
          Text(emoji).fontSize(24).padding(8).onClick(() => this.onSelectEmoji?.(emoji))
        })
      }
    }.width('100%')
  }
}
