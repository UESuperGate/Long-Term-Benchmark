import { StoriesMultiselectForwardPageViewModel, StoryRecipientMock } from './viewmodel/StoriesMultiselectForwardPageViewModel'

@Builder
export function StoriesMultiselectForwardPageBuilder() {
  StoriesMultiselectForwardPage()
}

@ComponentV2
export struct StoriesMultiselectForwardPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: StoriesMultiselectForwardPageViewModel = new StoriesMultiselectForwardPageViewModel()

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.pathStack.pop()
            })
          Text($r('app.string.MediaReviewFragment__send_to'))
            .fontSize(20)
            .layoutWeight(1)
            .margin({ left: 16 })
          Image($r('app.media.symbol_search_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.model.showSearch = !this.model.showSearch
            })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .alignItems(VerticalAlign.Center)

        if (this.model.showSearch) {
          Row() {
            TextInput({ text: this.model.query, placeholder: $r('app.string.MultiselectForwardFragment__forward_to') })
              .layoutWeight(1)
              .onChange((value: string) => {
                this.model.query = value
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, bottom: 8 })
        }

        Row() {
          ForEach([0, 1, 2], (preview: number) => {
            Column()
              .width(56)
              .height(56)
              .margin({ right: 8 })
              .borderRadius(8)
              .backgroundColor($r('app.color.signal_colorSurface'))
          }, (preview: number) => `preview_${preview}`)
        }
        .padding({ left: 16, right: 16, bottom: 12 })
        .width('100%')

        List() {
          ForEach(this.model.recipients, (item: StoryRecipientMock) => {
            ListItem() {
              Row() {
                Image($r('app.media.ic_avatar_abstract_01'))
                  .width(40)
                  .height(40)
                  .borderRadius(20)
                Text(item.name)
                  .fontSize(16)
                  .margin({ left: 12 })
                  .layoutWeight(1)
                if (item.selected) {
                  Image($r('app.media.symbol_check_compact_bold_16'))
                    .width(20)
                    .height(20)
                    .fillColor($r('app.color.signal_colorPrimary'))
                }
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 10, bottom: 10 })
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.model.toggleRecipient(item.id)
              })
            }
          }, (item: StoryRecipientMock) => `${item.id}_${item.selected}`)
        }
        .layoutWeight(1)
        .width('100%')

        Button($r('app.string.MultiselectForwardFragment__forward_to'))
          .width('100%')
          .margin(8)
          .enabled(this.model.selectedCount() > 0)
          .onClick(() => {
            // TODO(data-layer): MultiselectForward result contract.
            this.pathStack.pop({ selected: this.model.recipients.filter((r) => r.selected).map((r) => r.id) })
          })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}