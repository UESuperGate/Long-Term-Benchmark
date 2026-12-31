@Builder
export function OldDeviceTransferPageBuilder() {
  OldDeviceTransferPage()
}

@ComponentV2
export struct OldDeviceTransferPage {
  private pathStack: NavPathStack = new NavPathStack()

  private confirmExit(): void {
    AlertDialog.show({
      title: $r('app.string.OldDeviceTransferInstructions__confirm_exit_title'),
      message: $r('app.string.OldDeviceTransferInstructions__confirm_exit_message'),
      primaryButton: {
        value: $r('app.string.OldDeviceTransferInstructions__stop_transfer'),
        action: () => { this.pathStack.pop() }
      },
      secondaryButton: {
        value: $r('app.string.OldDeviceTransferInstructions__continue_transfer'),
        action: () => {}
      }
    })
  }

  @Builder
  private instruction(bullet: Resource, text: Resource, bottom: number) {
    Row() {
      Text(bullet).margin({ right: 8 })
      Text(text).layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .justifyContent(FlexAlign.Start)
    .margin({ bottom: bottom })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24'))
            .width(24).height(24)
            .onClick(() => { this.confirmExit() })
        }.width('100%').height(56).padding({ left: 16 })
        Scroll() {
          Column() {
            Image($r('app.media.ic_transfer_account'))
              .width(134).height(112)
              .margin({ top: 8, bottom: 16 })
            Text($r('app.string.OldDeviceTransferInstructions__transfer_account'))
              .width('100%').maxLines(1).maxFontSize(28).minFontSize(14)
              .textAlign(TextAlign.Center)
            Column() {
              this.instruction($r('app.string.OldDeviceTransferInstructions__first_bullet'),
                $r('app.string.OldDeviceTransferInstructions__download_signal_on_your_new_android_device'), 24)
              this.instruction($r('app.string.OldDeviceTransferInstructions__second_bullet'),
                $r('app.string.OldDeviceTransferInstructions__tap_on_transfer_or_restore_account'), 24)
              this.instruction($r('app.string.OldDeviceTransferInstructions__third_bullet'),
                $r('app.string.OldDeviceTransferInstructions__select_transfer_from_android_device_when_prompted_and_then_continue'), 0)
            }.width('100%').margin({ top: 16, bottom: 16 }).alignItems(HorizontalAlign.Start)
            Button($r('app.string.OldDeviceTransferInstructions__continue'))
              .width('100%')
              .onClick(() => { this.pathStack.pushPathByName('OldDeviceTransferSetupPage', null) })
          }
          .width('100%').padding({ left: 32, right: 32, bottom: 16 })
          .alignItems(HorizontalAlign.Center)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
    .onBackPressed(() => { this.confirmExit(); return true })
  }
}
