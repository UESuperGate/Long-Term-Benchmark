import { common } from '@kit.AbilityKit'

// page_0001_RegistrationActivity, measure_pack.json, wm density 420.
// EVIDENCE(位置锚点证据): 轴向居中，按钮限宽320，底部48 —— 依据: 像素实测 840/2.625，扣除导航栏。
// EVIDENCE(文字对齐证据): 居中三行，行高36 —— 依据: 像素实测 [84,1337][996,1622]。
// EVIDENCE(可见资源闭环): welcome.webp，等比适配 —— 依据: 像素实测 [42,105][1038,1295]。
// EVIDENCE(交互可达性证据): 独立按钮，无覆盖层 —— 依据: 像素实测 点击区高126。
// EVIDENCE(过渡实现证据): 恢复操作底部选择 —— 依据: Android 源码 WelcomeScreen.kt:125。
@Component
export struct Welcome {
  onNext: (route: string) => void = () => {}
  @State private restore: boolean = false
  @State private notice: string = ''
  @State private available: number = 700

  private legal(): void {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
    ctx.startAbility({ action: 'ohos.want.action.viewData', uri: 'https://signal.org/legal/' })
      .catch(() => { this.notice = 'Open https://signal.org/legal/ in your browser' })
  }

  @Builder
  choices() {
    Column({ space: 16 }) {
      Text('Restore or transfer').fontSize(22).fontWeight(FontWeight.Medium)
      Button('I have my old phone').onClick(() => {
        this.notice = 'QR transfer requires a connected transfer service.'
        this.restore = false
      })
      Button("I don’t have my old phone").onClick(() => {
        this.restore = false
        this.onNext('recover')
      })
      Button('Cancel').onClick(() => { this.restore = false })
    }.padding(24).width('100%').alignItems(HorizontalAlign.Center)
  }

  build() {
    Scroll() {
      Column() {
        Image($r('app.media.welcome')).width('100%').height(Math.max(140, this.available - 381))
          .objectFit(ImageFit.Contain).padding(16).accessibilityText('Signal')
        Text('Take privacy with you.\nBe yourself in every message.')
          .width('100%').padding({ left: 32, right: 32 }).textAlign(TextAlign.Center)
          .fontSize(28).lineHeight(36).fontColor('#1B1D1D')
        Text('Signal is a 501c3 nonprofit\nTerms & Privacy Policy')
          .textAlign(TextAlign.Center).fontSize(14).lineHeight(20).fontColor('#545863')
          .padding(8).margin({ top: 40, bottom: 16 }).onClick(() => this.legal())
        Column({ space: 16 }) {
          Button('Continue').id('welcome-continue').height(48).width('100%').fontSize(14)
            .backgroundColor('#DCE5F9').fontColor('#151D2C').onClick(() => this.onNext('register'))
          Button('Restore or transfer').id('welcome-restore').height(48).width('100%').fontSize(14)
            .backgroundColor('#EDF0F6').fontColor('#151D2C').onClick(() => { this.restore = true })
            .bindSheet($$this.restore, this.choices(), { height: SheetSize.FIT_CONTENT })
          if (this.notice) { Text(this.notice).fontColor('#545863') }
        }.width('88%').constraintSize({ maxWidth: 320 }).alignItems(HorizontalAlign.Center)
      }.width('100%').alignItems(HorizontalAlign.Center).padding({ bottom: 48 })
    }.height('100%').width('100%').backgroundColor('#FBFCFF')
    .onAreaChange((oldArea, area) => { this.available = Number(area.height) })
  }
}
