@Builder
export function VerifyBackupKeyPageBuilder() {
  VerifyBackupKeyPage()
}

interface VerifyBackupKeyPopResult {
  verifyBackupKeyOk?: boolean
}

@ComponentV2
export struct VerifyBackupKeyPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private verifyBackupKeyOk: boolean = false

  private onForgotKey(): void {
    this.pathStack.pushPathByName('ForgotBackupKeyPage', null, (popInfo: PopInfo) => {
      const result = popInfo.result as VerifyBackupKeyPopResult | undefined
      if (result?.verifyBackupKeyOk === true) {
        this.verifyBackupKeyOk = true
        this.pathStack.pop({ verifyBackupKeyOk: true })
      }
    })
  }

  build() {
    NavDestination() {
      Column() {
        Text($r('app.string.VerifyBackupPinScreen__enter_your_backup_key'))
          .fontSize(28)
          .margin({ top: 40, bottom: 16 })
        Text($r('app.string.VerifyBackupPinScreen__enter_the_backup_key_that_you_recorded'))
        Text($r('app.string.BackupAlertBottomSheet__learn_more'))
          .fontColor($r('app.color.signal_colorPrimary'))
        // The shared EnterKeyScreen is owned by MessageBackupsCheckoutPage.
        // Its key input and validation will be mounted here during integration.
        Button($r('app.string.VerifyBackupPinScreen__forgot_key'))
          .onClick(() => {
            this.onForgotKey()
          })
        if (this.verifyBackupKeyOk) {
          Text($r('app.string.android_ok'))
            .fontColor($r('app.color.signal_colorPrimary'))
            .margin({ top: 16 })
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorBackground'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}