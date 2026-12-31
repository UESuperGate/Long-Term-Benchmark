import { MediaViewerPageViewModel } from './viewmodel/MediaViewerPageViewModel'

@Builder
export function MediaViewerPageBuilder() {
  MediaViewerPage()
}

@ComponentV2
export struct MediaViewerPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: MediaViewerPageViewModel = new MediaViewerPageViewModel()

  build() {
    NavDestination() {
      Column() {
        if (this.model.chromeVisible) {
          Row() {
            Image($r('app.media.symbol_arrow_start_24'))
              .width(24)
              .height(24)
              .fillColor($r('app.color.core_white'))
              .onClick(() => {
                this.pathStack.pop()
              })
            Text(this.model.title)
              .fontColor($r('app.color.core_white'))
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
            Text($r('app.string.MediaViewerScreen__forward'))
              .fontColor($r('app.color.core_white'))
              .fontSize(14)
              .onClick(() => {
                // UNWIRED: MediaViewerTopBar.kt:89 — MultiselectForwardBottomSheet integration pending.
                return
              })
            Image($r('app.media.symbol_share_android_24'))
              .width(24)
              .height(24)
              .fillColor($r('app.color.core_white'))
              .margin({ left: 12 })
              .onClick(() => {
                // UNWIRED: MediaViewerTopBar.kt:103 — platform share sheet.
              })
            Image($r('app.media.symbol_more_android_24'))
              .width(24)
              .height(24)
              .fillColor($r('app.color.core_white'))
              .margin({ left: 12 })
              .onClick(() => {
                this.model.showMenu = !this.model.showMenu
              })
          }
          .width('100%')
          .height(56)
          .padding({ left: 16, right: 16 })
          .alignItems(VerticalAlign.Center)

          if (this.model.showMenu) {
            Column() {
              Text($r('app.string.MediaViewerScreen__edit'))
                .fontColor($r('app.color.core_white'))
                .padding(12)
                .onClick(() => {
                  this.model.showMenu = false
                  this.pathStack.pushPathByName('MediaSendV3Page', null)
                })
              Text($r('app.string.MediaViewerScreen__save'))
                .fontColor($r('app.color.core_white'))
                .padding(12)
                .onClick(() => {
                  this.model.showMenu = false
                  // TODO(data-layer): save selected media.
                })
              Text($r('app.string.MediaViewerScreen__delete'))
                .fontColor($r('app.color.core_white'))
                .padding(12)
                .onClick(() => {
                  this.model.showMenu = false
                  // TODO(data-layer): conditional delete confirmation.
                })
            }
            .width('100%')
            .alignItems(HorizontalAlign.End)
            .padding({ right: 16 })
          }
        }

        Swiper() {
          ForEach([0, 1], (index: number) => {
            Column() {
              Image($r('app.media.symbol_photo_24'))
                .width(96)
                .height(96)
                .fillColor($r('app.color.core_grey_60'))
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .onClick(() => {
              this.model.chromeVisible = !this.model.chromeVisible
            })
          }, (index: number) => `viewer_${index}`)
        }
        .layoutWeight(1)
        .width('100%')

        if (this.model.chromeVisible) {
          Row() {
            ForEach([0, 1], (thumb: number) => {
              Column()
                .width(40)
                .height(40)
                .margin({ right: 6 })
                .backgroundColor($r('app.color.core_grey_60'))
                .border({
                  width: this.model.pageIndex === thumb ? 2 : 0,
                  color: $r('app.color.core_white'),
                  radius: 2
                })
                .onClick(() => {
                  this.model.pageIndex = thumb
                })
            }, (thumb: number) => `vt_${thumb}`)
          }
          .width('100%')
          .padding({ left: 12, right: 12, bottom: 12, top: 8 })
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.black'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.black'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}