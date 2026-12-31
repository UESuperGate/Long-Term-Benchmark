@Builder
export function InternalPendingOneTimeDonationConfigurationPageBuilder() {
  InternalPendingOneTimeDonationConfigurationPage()
}

@ComponentV2
export struct InternalPendingOneTimeDonationConfigurationPage {
  private pathStack: NavPathStack = new NavPathStack()

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24'))
            .width(24).height(24)
            .onClick(() => this.pathStack.pop())
          Text('InternalPendingOneTimeDonationConfiguration')
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .margin({ left: 16 })
        }
        .width('100%').height(56).padding({ left: 16, right: 16 })

        Scroll() {
          Column() {
            Text('// TODO(ui-fidelity): 1:1 layout from Android source for InternalPendingOneTimeDonationConfiguration')
              .fontSize(14)
              .fontColor($r('app.color.signal_text_secondary'))
              .margin({ top: 12 })
          }
          .width('100%')
          .padding({ left: 16, right: 16, bottom: 24 })
          .alignItems(HorizontalAlign.Start)
        }
        .align(Alignment.TopStart)
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
