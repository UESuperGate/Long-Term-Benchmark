import { ChatWallpaperPreviewPageViewModel } from './viewmodel/ChatWallpaperPreviewPageViewModel'

@Builder
export function ChatWallpaperPreviewPageBuilder() {
  ChatWallpaperPreviewPage()
}

@ComponentV2
export struct ChatWallpaperPreviewPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: ChatWallpaperPreviewPageViewModel = new ChatWallpaperPreviewPageViewModel()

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
          Text($r('app.string.ChatWallpaperPreviewActivity__preview'))
            .fontColor($r('app.color.signal_text_primary'))
            .fontSize(20)
            .margin({ left: 16 })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
        .backgroundColor($r('app.color.signal_background_primary'))
        .alignItems(VerticalAlign.Center)

        Stack({ alignContent: Alignment.TopStart }) {
          Swiper() {
            ForEach([0, 1, 2],
              (index: number) => {
                Column()
                  .width('100%')
                  .height('100%')
                  .backgroundColor(this.model.wallpaperColor(index))
                  // HIT-TEST: blocks-input: wallpaper page uses overlay bubbles for interaction.
                  .hitTestBehavior(HitTestMode.None)
              }, (index: number) => `wp_${index}`)
          }
          .width('100%')
          .height('100%')
          .index(this.model.wallpaperIndex)
          .onChange((index: number) => {
            this.model.wallpaperIndex = index
          })
          .loop(false)

          Column() {
            // HIT-TEST: blocks-input: preview bubbles are visual-only over the wallpaper swiper.
            Text($r('app.string.DateUtils_today'))
              .fontColor($r('app.color.signal_text_secondary'))
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .backgroundColor($r('app.color.signal_transparent_40'))
              .borderRadius(8)
              .margin({ top: 20 })
            Row() {
              Column() {
                Text($r('app.string.ChatWallpaperPreviewActivity__swipe_to_preview_more_wallpapers'))
                  .fontColor($r('app.color.signal_text_primary'))
                Text($r('app.string.DateUtils_just_now'))
                  .fontColor($r('app.color.signal_text_secondary'))
                  .margin({ top: 4 })
              }
              .alignItems(HorizontalAlign.Start)
              .padding({ left: 12, right: 12, top: 7, bottom: 7 })
              .backgroundColor($r('app.color.conversation_item_recv_bubble_color_wallpaper'))
              .borderRadius(18)
            }
            .width('100%')
            .justifyContent(FlexAlign.Start)
            .padding({ left: 16, right: 48 })
            .margin({ top: 20 })
            Row() {
              Column() {
                Text($r('app.string.ChatWallpaperPreviewActivity__set_wallpaper_for_all_chats'))
                  .fontColor($r('app.color.core_white'))
                Text($r('app.string.DateUtils_just_now'))
                  .fontColor($r('app.color.core_white'))
                  .margin({ top: 4 })
              }
              .alignItems(HorizontalAlign.End)
              .padding({ left: 12, right: 12, top: 7, bottom: 7 })
              .backgroundColor($r('app.color.signal_colorPrimary'))
              .borderRadius(18)
            }
            .width('100%')
            .justifyContent(FlexAlign.End)
            .padding({ left: 48, right: 16 })
            .margin({ top: 12 })
          }
          .width('100%')
          .height('100%')
          .alignItems(HorizontalAlign.Center)
          // HIT-TEST: blocks-input: non-interactive preview chrome over wallpaper swiper.
          .hitTestBehavior(HitTestMode.Transparent)
        }
        .layoutWeight(1)
        .width('100%')

        Row() {
          Button($r('app.string.ChatWallpaperPreviewActivity__set_wallpaper'))
            .enabled(this.model.canApply)
            .onClick(() => {
              // TODO(data-layer): Return extra.chat.wallpaper to caller.
              this.pathStack.pop({ wallpaperIndex: this.model.wallpaperIndex })
            })
        }
        .width('100%')
        .height(60)
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.signal_background_primary'))
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}