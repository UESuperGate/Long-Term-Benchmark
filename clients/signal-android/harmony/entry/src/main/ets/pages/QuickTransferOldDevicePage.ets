@Builder
export function QuickTransferOldDevicePageBuilder() {
  QuickTransferOldDevicePage()
}

@ComponentV2
export struct QuickTransferOldDevicePage {
  private pathStack: NavPathStack = new NavPathStack()

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_x_24'))
            .width(24).height(24)
            .onClick(() => { this.pathStack.pop() })
          Text($r('app.string.TransferAccount_title'))
            .fontSize(22).layoutWeight(1).margin({ left: 32 })
        }.width('100%').height(64).padding({ left: 16, right: 16 })
        Column() {
          Image($r('app.media.image_transfer_phones'))
            .margin({ top: 20, bottom: 28 })
          Text($r('app.string.TransferAccount_body', this.getUIContext().getHostContext()!.resourceManager.getStringSync($r('app.string.TransferAccount_learn_more').id)))
            .width('100%').textAlign(TextAlign.Center)
          Text($r('app.string.TransferAccount_learn_more'))
            .textAlign(TextAlign.Center)
          Button($r('app.string.TransferAccount_button'))
            .width('100%').margin({ top: 28, bottom: 16 })
            .onClick(() => {
              // UNWIRED: QuickTransferOldDeviceActivity.kt:150 — authentication and transfer services are not migrated.
            })
          Text($r('app.string.TransferAccount_messages_e2e'))
            .width('100%').textAlign(TextAlign.Center)
        }.width('100%').padding({ left: 24, right: 24 }).alignItems(HorizontalAlign.Center)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorPrimary'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
