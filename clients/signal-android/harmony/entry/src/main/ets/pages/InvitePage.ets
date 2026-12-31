import { InvitePageViewModel } from './viewmodel/InvitePageViewModel'

@ComponentV2
export struct InvitePage {
  @Param onNavigate: (name: string) => void = (_name: string) => {}
  @Local model: InvitePageViewModel = new InvitePageViewModel()

  aboutToAppear(): void {
    const manager = this.getUIContext().getHostContext()?.resourceManager
    if (manager) {
      const template = manager.getStringSync($r('app.string.Invite__lets_switch_to_signal').id)
      const url = manager.getStringSync($r('app.string.install_url').id)
      this.model.setInitialText(template.replace('%1$s', url))
    }
  }

  build() {
    Column() {
      Row() {
        Text('‹')
          .fontSize(28)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .onClick(() => this.onNavigate('AppSettingsPage'))
        Text($r('app.string.InviteScreen__invite_friends'))
          .fontSize(20)
          .fontColor($r('app.color.signal_colorOnSurface'))
          .margin({ left: 16 })
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .justifyContent(FlexAlign.Start)

      Column() {
        TextArea({ text: this.model.inviteText })
          .width('100%')
          .backgroundColor($r('app.color.signal_colorSurfaceVariant'))
          .borderRadius(12)
          .onChange((value: string) => this.model.updateText(value))
        Row() {
          Text('↗').fontSize(24)
          Text($r('app.string.InviteScreen__share')).fontSize(16).margin({ left: 16 })
        }
        .width('100%')
        .padding({ top: 16, bottom: 16 })
        .justifyContent(FlexAlign.Start)
        .onClick(() => this.model.share())
      }
      .padding(16)
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.signal_colorSurface'))
    .alignItems(HorizontalAlign.Start)
  }
}
