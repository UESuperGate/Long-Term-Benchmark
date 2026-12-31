@Builder
export function UsernameQrScannerPageBuilder() {
  UsernameQrScannerPage()
}

@ComponentV2
export struct UsernameQrScannerPage {
  private pathStack: NavPathStack = new NavPathStack()
  // TODO(data-layer): connect camera permission and scanner state.
  @Local private cameraGranted: boolean = false

  private requestCamera(): void {
    // UNWIRED: UsernameQrScannerActivity.kt:139 — permission integration is pending.
  }

  private openGallery(): void {
    // TODO(data-layer): request image permission and handle the selected image.
    this.pathStack.pushPathByName('QrImageSelectionPage', null, () => {})
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('×')
            .type(ButtonType.Normal)
            .backgroundColor(Color.Transparent)
            .fontColor($r('app.color.signal_colorPrimary'))
            .onClick(() => this.pathStack.pop())
        }.width('100%').height(64)

        Stack({ alignContent: Alignment.Bottom }) {
          if (!this.cameraGranted) {
            Column({ space: 16 }) {
              // THEME-FIXED: UsernameQrScanTab.kt uses Color.White in both themes.
              Text($r('app.string.UsernameLinkSettingsScreen__allow_camera_to_scan'))
                .fontColor(Color.White).textAlign(TextAlign.Center)
              Button($r('app.string.UsernameLinkSettingsScreen__allow_access'))
                .onClick(() => this.requestCamera())
            }.width('100%').height('100%').padding({ left: 48, right: 48, top: 24, bottom: 104 })
              .justifyContent(FlexAlign.Center)
          }
          Button('▣')
            .onClick(() => this.openGallery())
            .margin({ bottom: 24 })
        // THEME-FIXED: UsernameQrScanTab.kt uses Color.Black in both themes.
        }.width('100%').layoutWeight(1).backgroundColor(Color.Black)

        Text($r('app.string.UsernameLinkSettings_qr_scan_description'))
          .width('100%').padding(16).textAlign(TextAlign.Center)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
