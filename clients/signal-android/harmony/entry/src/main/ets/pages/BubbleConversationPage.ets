import { BubbleConversationPageViewModel, BubbleMessageMock } from './viewmodel/BubbleConversationPageViewModel'
import { Dialog2 } from './components/Dialog2/Dialog2'

@Builder
export function BubbleConversationPageBuilder() {
  BubbleConversationPage()
}

@ComponentV2
export struct BubbleConversationPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: BubbleConversationPageViewModel = new BubbleConversationPageViewModel()
  @Local private draft: string = ''
  @Local private showMessageDetails: boolean = false

  build() {
    NavDestination() {
      Stack() {
      Column() {
        Row() {
          Image($r('app.media.ic_avatar_abstract_01'))
            .width(36)
            .height(36)
            .borderRadius(18)
          Text(this.model.title)
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .margin({ left: 12 })
            .layoutWeight(1)
          Image($r('app.media.symbol_x_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.pathStack.pop()
            })
        }
        .width('100%')
        .height(48)
        .padding({ left: 12, right: 12 })
        .backgroundColor($r('app.color.signal_colorPrimary'))
        .alignItems(VerticalAlign.Center)

        List() {
          ForEach(this.model.messages, (item: BubbleMessageMock) => {
            ListItem() {
              Row() {
                if (!item.incoming) {
                  Blank().layoutWeight(1)
                }
                Text(item.body)
                  .fontSize(16)
                  .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                  .backgroundColor(item.incoming ?
                    $r('app.color.conversation_item_recv_bubble_color_normal') :
                    $r('app.color.signal_colorPrimary'))
                  .fontColor(item.incoming ?
                    $r('app.color.signal_text_primary') :
                    $r('app.color.core_white'))
                  .borderRadius(18)
                if (item.incoming) {
                  Blank().layoutWeight(1)
                }
              }
              .width('100%')
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            }
          }, (item: BubbleMessageMock) => `${item.id}:${item.incoming}:${item.body}`)
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)

        Row() {
          TextInput({ text: this.draft, placeholder: $r('app.string.conversation_activity__type_message_push') })
            .layoutWeight(1)
            .onChange((value: string) => {
              this.draft = value
            })
          Image($r('app.media.symbol_send_fill_24'))
            .width(24)
            .height(24)
            .margin({ left: 8 })
            .fillColor($r('app.color.signal_colorPrimary'))
            .onClick(() => {
              // UNWIRED: ConversationFragment send — message pipeline not migrated.
              return
            })
        }
        .width('100%')
        .padding(8)
        .backgroundColor($r('app.color.signal_background_primary'))
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      // OVERLAY: Dialog2 — message details dialog from ConversationFragment.kt:3217.
      Dialog2({
        visible: this.showMessageDetails,
        onDismiss: () => {
          this.showMessageDetails = false
        }
      })
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack
    })
    .onHidden(() => {
      // TODO(data-layer): Dismiss IME when bubble loses focus (ConversationActivity.kt pause).
    })
  }
}