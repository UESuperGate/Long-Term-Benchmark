import { ElementEmojiPickerRenderer } from '../../../components/EmojiPickerRenderer/EmojiPickerRenderer'

@ComponentV2
export struct CustomReactionBottomSheet {
  @Param targetState: 'none' | 'loading' | 'success' = 'none'
  @Param eventOrTransactionId: string = ''
  @Param emojiPickerState?: Object = undefined
  @Param selectedEmojis: string[] = []
  @Event onDismiss?: () => void
  @Event onSelectEmoji?: (eventOrTransactionId: string, emoji: string) => void

  private choose(emoji: string): void {
    this.onDismiss?.()
    this.onSelectEmoji?.(this.eventOrTransactionId, emoji)
  }

  build() {
    if (this.targetState === 'success') {
      Stack({ alignContent: Alignment.Bottom }) {
        Row().width('100%').height('100%').backgroundColor($r('app.color.mtrl_scrim_color'))
          .onClick(() => this.onDismiss?.())
        // HIT-TEST: blocks-input: emoji selection and scrolling stay inside the modal sheet.
        Column() {
          ElementEmojiPickerRenderer({
            state: this.emojiPickerState,
            selectedEmojis: this.selectedEmojis,
            onSelectEmoji: (emoji: Object) => this.choose(emoji as string)
          })
        }.width('100%').height('90%').backgroundColor($r('app.color.compound_bg_canvas_default'))
      }.width('100%').height('100%')
    }
  }
}
