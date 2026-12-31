import { StickerSearchPageViewModel, StickerSearchResultMock } from './viewmodel/StickerSearchPageViewModel'

@Builder
export function StickerSearchPageBuilder() {
  StickerSearchPage()
}

@ComponentV2
export struct StickerSearchPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: StickerSearchPageViewModel = new StickerSearchPageViewModel()

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_x_24'))
            .width(24)
            .height(24)
            .onClick(() => {
              this.pathStack.pop()
            })
          TextInput({
            placeholder: $r('app.string.MediaKeyboard__search_stickers'),
            text: this.model.query
          })
            .layoutWeight(1)
            .margin({ left: 12 })
            .onChange((value: string) => {
              this.model.query = value
            })
          if (this.model.query.length > 0) {
            Image($r('app.media.symbol_x_24'))
              .width(24)
              .height(24)
              .margin({ left: 8 })
              .onClick(() => {
                this.model.query = ''
              })
          }
        }
        .padding({ left: 16, right: 16, top: 10, bottom: 10 })
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Grid() {
          ForEach(this.model.filtered(), (item: StickerSearchResultMock) => {
            GridItem() {
              Column() {
                Column()
                  .width('100%')
                  .aspectRatio(1)
                  .backgroundColor($r('app.color.signal_colorSurface'))
                  .borderRadius(8)
                Text(item.label)
                  .fontSize(10)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 4 })
              }
              .onClick(() => {
                // TODO(data-layer): Return sticker URI to caller (StickerSearchActivity.kt:42-49).
                this.pathStack.pop({ stickerId: item.id })
              })
            }
          }, (item: StickerSearchResultMock) => `${item.id}:${item.label}:${this.model.query}`)
        }
        .columnsTemplate('1fr 1fr 1fr 1fr')
        .rowsGap(12)
        .columnsGap(12)
        .padding(16)
        .layoutWeight(1)
        .width('100%')
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.background_material_dark'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}