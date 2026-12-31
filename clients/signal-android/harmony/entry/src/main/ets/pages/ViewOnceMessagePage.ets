import { ViewOnceMessagePageViewModel } from './viewmodel/ViewOnceMessagePageViewModel'

interface ViewOnceMessageArgs {
  messageId?: string
  uri?: string
}

@Builder
export function ViewOnceMessagePageBuilder() {
  ViewOnceMessagePage()
}

@ComponentV2
export struct ViewOnceMessagePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: ViewOnceMessagePageViewModel = new ViewOnceMessagePageViewModel()

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.model.available) {
          Stack() {
            if (this.model.isVideo) {
              Column()
                .width('100%')
                .height('100%')
                .backgroundColor($r('app.color.core_grey_90'))
              Image($r('app.media.symbol_video_24'))
                .width(48)
                .height(48)
                .fillColor($r('app.color.core_white'))
            } else {
              Column() {
                Image($r('app.media.symbol_photo_24'))
                  .width(120)
                  .height(120)
                  .objectFit(ImageFit.Contain)
                  .fillColor($r('app.color.core_grey_60'))
              }
              .width('100%')
              .height('100%')
              .justifyContent(FlexAlign.Center)
            }
          }
          .width('100%')
          .height('100%')
          // TODO(data-layer): Shared VideoPlayer / decrypted image (ViewOnceMessageActivity.java).
        } else {
          Column() {
            Text($r('app.string.MediaViewerScreen__media_offloaded_message'))
              .fontColor($r('app.color.core_white'))
              .textAlign(TextAlign.Center)
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
        }

        Row() {
          Image($r('app.media.symbol_x_24'))
            .width(32)
            .height(32)
            .padding(4)
            .fillColor($r('app.color.core_white'))
            .onClick(() => {
              this.pathStack.pop()
            })
        }
        .margin({ top: 15, left: 15 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.core_black'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.core_black'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack
      const args = context.pathInfo.param as ViewOnceMessageArgs | undefined
      if (args?.uri?.includes('video')) {
        this.model.isVideo = true
      }
    })
    .onDisAppear(() => {
      // TODO(data-layer): One-time blob deletion on stop (ViewOnceMessageActivity.java:94-100).
    })
  }
}