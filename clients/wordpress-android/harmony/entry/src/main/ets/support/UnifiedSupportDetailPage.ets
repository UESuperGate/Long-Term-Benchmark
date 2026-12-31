import { ConversationStatusBadge } from './components/UnifiedSupportPage/ConversationStatusBadge'
import { SupportAttachment, SupportDetailArgs, SupportDetailMessage, UnifiedSupportDetailPageViewModel } from './viewmodel/UnifiedSupportDetailPageViewModel'

@Builder
export function UnifiedSupportDetailPageBuilder() { UnifiedSupportDetailPage() }

@ComponentV2
export struct UnifiedSupportDetailPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: UnifiedSupportDetailPageViewModel = new UnifiedSupportDetailPageViewModel()
  @Local private previewUrl: string | undefined = undefined

  @Builder private attachmentView(attachment: SupportAttachment) {
    if (attachment.type === 'image') {
      Image(attachment.url).width(120).height(120).objectFit(ImageFit.Cover).borderRadius(8)
        .onClick(() => { this.previewUrl = attachment.url })
    } else {
      Text(attachment.name).fontSize(14).padding({ top: 4, bottom: 4 })
        .onClick(() => { this.vm.sendFailed = true })
    }
  }

  @Builder private messageView(message: SupportDetailMessage) {
    if (this.vm.isBot) {
      Row() {
        if (message.isUser) { Blank() }
        Column() {
          if (!message.isUser) {
            Text($r('app.string.unified_support_status_ai_assistant')).fontSize(11).margin({ bottom: 2 })
          }
          Text(message.text).fontSize(14).padding(12).borderRadius(16)
            .backgroundColor($r('app.color.design_default_color_surface'))
          Text(message.timestamp).fontSize(11).margin({ top: 4 })
        }.constraintSize({ maxWidth: 280 }).alignItems(HorizontalAlign.Start)
        if (!message.isUser) { Blank() }
      }.width('100%')
    } else {
      Column() {
        Row() {
          Text(message.author).fontSize(14).fontWeight(message.isUser ? FontWeight.Bold : FontWeight.Normal)
            .layoutWeight(1)
          Text(message.timestamp).fontSize(12)
        }.width('100%')
        Text(message.text).fontSize(14).margin({ top: 8 }).width('100%')
        if (message.attachments.length > 0) {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(message.attachments, (attachment: SupportAttachment) => {
              this.attachmentView(attachment)
            }, (attachment: SupportAttachment) => `${attachment.url}:${attachment.name}:${attachment.type}`)
          }.margin({ top: 12 })
        }
      }.width('100%').padding(16).borderRadius(8)
        .backgroundColor($r('app.color.design_default_color_surface')).alignItems(HorizontalAlign.Start)
    }
  }

  @Builder private replyForm() {
    Column() {
      Row() {
        Text($r('app.string.cancel')).onClick(() => { this.vm.replySheet = false })
        Blank()
        Text($r('app.string.he_support_reply_button')).fontSize(22).fontWeight(FontWeight.Bold)
        Blank()
        Text($r('app.string.he_support_send_button')).onClick(() => { this.vm.send() })
      }.width('100%').margin({ bottom: 24 })
      TextArea({ text: this.vm.reply, placeholder: $r('app.string.unified_support_message_input_placeholder') })
        .onChange((value: string) => { this.vm.reply = value }).height(160)
      Row() {
        Checkbox().select(this.vm.includeLogs).onChange((value: boolean) => { this.vm.includeLogs = value })
        Column() {
          Text($r('app.string.he_support_include_logs_title'))
          Text($r('app.string.he_support_include_logs_description')).fontSize(12)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }.width('100%').margin({ top: 16 })
      if (this.vm.sendFailed) { Text($r('app.string.error_generic')).margin({ top: 8 }) }
    }.width('100%').padding({ left: 16, right: 16, bottom: 32, top: 16 })
      .backgroundColor($r('app.color.design_default_color_surface'))
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
            .onClick(() => this.pathStack.pop()).accessibilityText($r('app.string.back'))
            .accessibilityDescription($r('app.string.back'))
          if (this.vm.isBot) { Text(this.vm.title).fontSize(22).margin({ left: 16 }) }
        }.width('100%').height(64).padding({ left: 16, right: 16 })
        Stack({ alignContent: Alignment.TopStart }) {
          List({ space: 12 }) {
            if (this.vm.isBot) {
              ListItem() {
                Column() {
                  Text($r('app.string.unified_support_status_ai_assistant')).fontWeight(FontWeight.Bold)
                  Text($r('app.string.ai_bot_welcome_message')).margin({ top: 12 })
                }.width('100%').padding(20).alignItems(HorizontalAlign.Start)
                  .backgroundColor($r('app.color.design_default_color_surface')).borderRadius(8)
              }
            } else {
              ListItem() {
                Row() {
                  ConversationStatusBadge({ status: this.vm.status, isBot: false })
                  Blank()
                  Text(this.vm.updatedLabel).fontSize(12)
                }.width('100%').padding({ top: 8, bottom: 8 })
              }
              ListItem() { Text(this.vm.title).fontSize(20).fontWeight(FontWeight.Bold).width('100%').padding(16)
                .backgroundColor($r('app.color.design_default_color_surface')).borderRadius(8) }
            }
            ForEach(this.vm.messages, (message: SupportDetailMessage) => {
              ListItem() { this.messageView(message) }
            }, (message: SupportDetailMessage) => `${message.id}:${message.text}:${message.timestamp}:${message.attachments.length}`)
          }.width('100%').height('100%').padding({ left: 16, right: 16 })
          if (this.vm.loading) { LoadingProgress().width(36).height(36).align(Alignment.Center) }
        }.width('100%').layoutWeight(1)
        if (this.vm.acceptReply && this.vm.isBot) {
          Row({ space: 8 }) {
            TextInput({ text: this.vm.reply, placeholder: $r('app.string.unified_support_message_input_placeholder') })
              .layoutWeight(1).onChange((value: string) => { this.vm.reply = value })
            Button($r('app.string.send')).enabled(this.vm.reply.trim().length > 0 && !this.vm.loading && !this.vm.sending)
              .onClick(() => { this.vm.send() })
          }.width('100%').padding(16)
        } else if (this.vm.acceptReply) {
          Button($r('app.string.he_support_reply_button')).width('100%').height(56)
            .enabled(!this.vm.loading).onClick(() => { this.vm.replySheet = true }).margin(16)
        } else if (!this.vm.isBot) {
          Text($r('app.string.he_support_conversation_closed_message')).width('100%').padding(16)
        }
        if (this.vm.sendFailed && !this.vm.replySheet) { Text($r('app.string.error_generic')).padding(8) }
        if (this.vm.replySheet) { this.replyForm() }
        if (this.previewUrl !== undefined) {
          Column() {
            Text($r('app.string.back')).onClick(() => { this.previewUrl = undefined })
            Image(this.previewUrl).objectFit(ImageFit.Contain).width('100%').layoutWeight(1)
          }.width('100%').height('100%')
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const args = ctx.pathInfo.param as SupportDetailArgs
      if (args) { this.vm.load(args) }
    })
  }
}
