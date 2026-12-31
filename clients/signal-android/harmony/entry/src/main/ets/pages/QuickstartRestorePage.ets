import { QuickstartRestorePageViewModel } from './viewmodel/QuickstartRestorePageViewModel'

@Builder
export function QuickstartRestorePageBuilder() {
  QuickstartRestorePage()
}

@ComponentV2
export struct QuickstartRestorePage {
  @Local private viewModel: QuickstartRestorePageViewModel = new QuickstartRestorePageViewModel()
  @Local private titleTapCount: number = 0
  private pathStack: NavPathStack = new NavPathStack()

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column() {
            Blank().height(40)
            Column() {
              Text($r('app.string.quickstart_restore_title'))
                .width('100%')
                .fontSize(28)
                .fontColor($r('app.color.signal_colorOnSurface'))
              Blank().height(40)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .onClick(() => {
              this.titleTapCount++
              if (this.titleTapCount >= 8) {
                this.pathStack.pushPathByName('SubmitDebugLogPage', null)
              }
            })
            Text(this.viewModel.status)
              .margin({ bottom: 16 })
              .fontColor($r('app.color.signal_colorOnSurface'))
              .alignSelf(ItemAlign.Center)
            LoadingProgress()
              .color($r('app.color.signal_colorPrimary'))
              .alignSelf(ItemAlign.Center)
          }
          .width('100%')
          .padding({ left: 24, right: 24, bottom: 16 })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .align(Alignment.TopStart)
        Blank().layoutWeight(1)
        Blank().height(32)
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
