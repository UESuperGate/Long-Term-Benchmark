import { StoryViewerPageViewModel } from './viewmodel/StoryViewerPageViewModel'

@Builder
export function StoryViewerPageBuilder() {
  StoryViewerPage()
}

@ComponentV2
export struct StoryViewerPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: StoryViewerPageViewModel = new StoryViewerPageViewModel()

  build() {
    NavDestination() {
      Column() {
        Stack({ alignContent: Alignment.TopStart }) {
          Column() {
            if (this.model.isTextStory) {
              Text($r('app.string.StoriesLandingItem__forward'))
                .fontColor($r('app.color.core_white'))
                .fontSize(28)
                .padding(24)
            } else {
              Column()
                .width('100%')
                .layoutWeight(1)
                .backgroundColor($r('app.color.core_grey_90'))
              // TODO(data-layer): Story photo/video media.
            }
          }
          .width('100%')
          .aspectRatio(9 / 16)
          .borderRadius(18)
          .clip(true)
          .backgroundColor($r('app.color.signal_colorSurface'))

          Column() {
            Row() {
              ForEach([0, 1, 2], (seg: number) => {
                Row()
                  .layoutWeight(1)
                  .height(2)
                  .margin({ right: seg < 2 ? 4 : 0 })
                  .backgroundColor(seg <= this.model.segmentIndex ?
                    $r('app.color.core_white') :
                    $r('app.color.signal_transparent_40'))
              }, (seg: number) => `seg_${seg}_${this.model.segmentIndex}`)
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 8 })

            Row() {
              Image($r('app.media.ic_avatar_abstract_02'))
                .width(32)
                .height(32)
                .borderRadius(16)
              Text(this.model.senderName)
                .fontColor($r('app.color.core_white'))
                .margin({ left: 8 })
              Blank().layoutWeight(1)
              Button() {
                Image($r('app.media.ic_x_24'))
                  .width(24)
                  .height(24)
                  .fillColor($r('app.color.core_white'))
              }
              .width(48)
              .height(48)
              .backgroundColor(Color.Transparent)
              .onClick(() => {
                this.pathStack.pop()
              })
            }
            .width('100%')
            .padding({ left: 8, right: 4 })
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .hitTestBehavior(HitTestMode.Transparent)
        }
        .width('100%')
        .gesture(
          TapGesture({ count: 1 })
            .onAction(() => {
              if (this.model.segmentIndex < this.model.segmentCount - 1) {
                this.model.segmentIndex += 1
              }
            })
        )
      }
      .width('100%')
      .height('100%')
      .padding(8)
      .alignItems(HorizontalAlign.Start)
      // OVERLAY: StoryDialogsDialog, MultiselectForwardBottomSheet, etc.
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}