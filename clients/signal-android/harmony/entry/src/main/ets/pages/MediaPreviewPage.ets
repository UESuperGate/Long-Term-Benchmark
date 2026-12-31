import { MediaPreviewPageViewModel } from './viewmodel/MediaPreviewPageViewModel'

@Builder
export function MediaPreviewPageBuilder() {
  MediaPreviewPage()
}

@ComponentV2
export struct MediaPreviewPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: MediaPreviewPageViewModel = new MediaPreviewPageViewModel()

  build() {
    NavDestination() {
      Column() {
        if (this.model.showChrome) {
          Row() {
            Image($r('app.media.symbol_arrow_start_24'))
              .width(24)
              .height(24)
              .fillColor($r('app.color.core_white'))
              .onClick(() => {
                this.pathStack.pop()
              })
            Blank().layoutWeight(1)
            Image($r('app.media.symbol_share_android_24'))
              .width(24)
              .height(24)
              .fillColor($r('app.color.core_white'))
              .onClick(() => {
                // UNWIRED: MediaPreviewFragment.kt share — requires selected media and platform contract.
                return
              })
          }
          .width('100%')
          .height(56)
          .padding({ left: 16, right: 16 })
          .alignItems(VerticalAlign.Center)
          .backgroundColor($r('app.color.media_preview_bar_background'))
        }

        Swiper() {
          ForEach([0, 1], (index: number) => {
            Column() {
              Image($r('app.media.symbol_photo_24'))
                .width(120)
                .height(120)
                .fillColor($r('app.color.core_grey_60'))
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .backgroundColor($r('app.color.signal_dark_colorSurface'))
            // HIT-TEST: blocks-input: full-bleed tap toggles preview chrome (MediaPreviewFragment).
            .onClick(() => {
              this.model.showChrome = !this.model.showChrome
            })
          }, (index: number) => `media_${index}`)
        }
        .layoutWeight(1)
        .width('100%')

        if (this.model.showChrome) {
          Row() {
            ForEach([0, 1], (thumb: number) => {
              Column()
                .width(48)
                .height(48)
                .margin({ right: 8 })
                .border({
                  width: this.model.pageIndex === thumb ? 2 : 1,
                  color: this.model.pageIndex === thumb ?
                    $r('app.color.signal_colorPrimary') :
                    $r('app.color.core_grey_60'),
                  radius: 4
                })
                .onClick(() => {
                  this.model.pageIndex = thumb
                })
            }, (thumb: number) => `thumb_${thumb}`)
          }
          .width('100%')
          .padding({ left: 16, right: 16, bottom: 16, top: 8 })
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.signal_dark_colorSurface'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_dark_colorSurface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}