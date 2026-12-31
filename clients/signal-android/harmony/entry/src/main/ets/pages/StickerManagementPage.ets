import { StickerManagementPageViewModel, StickerPackMock } from './viewmodel/StickerManagementPageViewModel'
import { StickerPackPreviewNavParams } from './NavigationParams'

@Builder
export function StickerManagementPageBuilder() {
  StickerManagementPage()
}

@ComponentV2
export struct StickerManagementPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: StickerManagementPageViewModel = new StickerManagementPageViewModel()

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
          Text($r('app.string.StickerManagement_title_stickers'))
            .fontSize(20)
            .layoutWeight(1)
            .margin({ left: 16 })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .alignItems(VerticalAlign.Center)

        Row() {
          Text($r('app.string.StickerManagement_all_tab_label'))
            .fontWeight(this.model.tab === 0 ? FontWeight.Bold : FontWeight.Normal)
            .padding(16)
            .onClick(() => {
              this.model.tab = 0
            })
          Text($r('app.string.StickerManagement_my_stickers_tab_label'))
            .fontWeight(this.model.tab === 1 ? FontWeight.Bold : FontWeight.Normal)
            .padding(16)
            .onClick(() => {
              this.model.tab = 1
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        if (this.model.tab === 0 && this.model.packs.filter((p) => !p.installed).length === 0) {
          Text($r('app.string.StickerManagement_all_tab_empty_text'))
            .margin({ top: 24 })
            .alignSelf(ItemAlign.Center)
        }

        List() {
          ForEach(this.model.packs.filter((p: StickerPackMock) => this.model.tab === 0 ? !p.installed : p.installed),
            (pack: StickerPackMock) => {
              ListItem() {
                Row() {
                  Column()
                    .width(56)
                    .height(56)
                    .borderRadius(8)
                    .backgroundColor($r('app.color.signal_colorSurface'))
                  Column() {
                    Text(pack.title)
                      .fontSize(16)
                    Text($r('app.string.StickerManagement_author_unknown'))
                      .fontSize(14)
                      .fontColor($r('app.color.signal_text_secondary'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .margin({ left: 12 })
                  .layoutWeight(1)
                  Image($r('app.media.symbol_chevron_right_24'))
                    .width(20)
                    .height(20)
                    .onClick(() => {
                      const previewParams: StickerPackPreviewNavParams = { packId: pack.id }
                      this.pathStack.pushPathByName('StickerPackPreviewActivityV2Page', previewParams)
                    })
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 8, bottom: 8 })
              }
            }, (pack: StickerPackMock) => `${pack.id}:${pack.title}:${pack.installed}`)
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.signal_colorSurface2'))
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}