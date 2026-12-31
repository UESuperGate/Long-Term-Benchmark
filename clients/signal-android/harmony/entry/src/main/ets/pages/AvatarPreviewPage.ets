import { AvatarPreviewPageViewModel } from './viewmodel/AvatarPreviewPageViewModel'

interface AvatarPreviewArgs {
  recipientId?: string
}

@Builder
export function AvatarPreviewPageBuilder() {
  AvatarPreviewPage()
}

@ComponentV2
export struct AvatarPreviewPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: AvatarPreviewPageViewModel = new AvatarPreviewPageViewModel()
  @Local private toolbarVisible: boolean = true

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          if (this.model.useFallbackAvatar) {
            Image($r('app.media.ic_avatar_abstract_01'))
              .width('70%')
              .aspectRatio(1)
              .objectFit(ImageFit.Contain)
              .scale({ x: this.model.imageScale, y: this.model.imageScale })
          } else {
            // TODO(data-layer): PhotoView zoom/pan via shared PhotoView when available.
            Image($r('app.media.ic_avatar_abstract_01'))
              .width('100%')
              .layoutWeight(1)
              .objectFit(ImageFit.Contain)
              .scale({ x: this.model.imageScale, y: this.model.imageScale })
          }
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .onClick(() => {
          this.toolbarVisible = !this.toolbarVisible
        })
        .gesture(
          PinchGesture({ fingers: 2 })
            .onActionUpdate((event: GestureEvent) => {
              const next = this.model.imageScale * event.scale
              if (next >= 1 && next <= 8) {
                this.model.imageScale = next
              }
            })
        )

        if (this.toolbarVisible) {
          Column() {
            Row() {
              Image($r('app.media.symbol_arrow_start_24'))
                .width(24)
                .height(24)
                .fillColor($r('app.color.core_white'))
                .onClick(() => {
                  this.pathStack.pop()
                })
              Text(this.model.displayName)
                .fontSize(22)
                .fontColor($r('app.color.core_white'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .margin({ left: 16 })
                .layoutWeight(1)
            }
            .width('100%')
            .height(56)
            .padding({ left: 16, right: 16 })
            .alignItems(VerticalAlign.Center)
            .justifyContent(FlexAlign.Start)
          }
          .width('100%')
          .backgroundColor($r('app.color.media_preview_bar_background'))
          .hitTestBehavior(HitTestMode.Transparent)
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.core_grey_95'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.core_grey_95'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const args = ctx.pathInfo.param as AvatarPreviewArgs | undefined
      if (args?.recipientId) {
        // TODO(data-layer): Resolve recipient display name and avatar from recipientId.
      }
    })
  }
}