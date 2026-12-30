import { ElementAvatar } from '../components/Avatar/Avatar'
import { ElementOnboardingBackground } from '../components/OnboardingBackground/OnboardingBackground'
import { elementTheme } from '../components/ElementTheme'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { IncomingCallParams } from './model/IncomingCallPage/CallNotificationData'
import { IncomingCallPageViewModel } from './viewmodel/IncomingCallPageViewModel'

@Builder
export function IncomingCallPageBuilder() {
  IncomingCallPage()
}

@ComponentV2
export struct IncomingCallPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: IncomingCallPageViewModel = new IncomingCallPageViewModel()

  aboutToDisappear(): void {
    this.vm.stop()
  }

  @Builder
  action(answer: boolean, title: Resource) {
    Column({ space: 16 }) {
      Button({ type: ButtonType.Circle }) {
        Image(!answer ? $r('app.media.ic_compound_end_call') : this.vm.notification?.audioOnly ?
          $r('app.media.ic_compound_voice_call_solid') : $r('app.media.ic_compound_video_call_solid'))
          .width(32).height(32).fillColor($r('app.color.compound_icon_on_solid_primary'))
      }
      .width(65.33).height(65.33).padding(0)
      .backgroundColor(answer ? $r('app.color.compound_icon_success_primary') :
        $r('app.color.compound_icon_critical_primary'))
      .border({ width: 1.33, color: answer ? $r('app.color.compound_border_success_subtle') :
        $r('app.color.compound_border_critical_subtle') })
      .accessibilityText(title)
      .accessibilityDescription(title)
      .enabled(!this.vm.busy)
      .onClick(() => this.vm.finish(this.pathStack, answer))
      Text(title).fontSize(16).lineHeight('22fp').letterSpacing('0.25fp').fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.compound_text_primary')).textOverflow({ overflow: TextOverflow.Ellipsis })
    }.width(120)
  }

  build() {
    NavDestination() {
      if (this.vm.notification) {
        Stack() {
          ElementOnboardingBackground()
          Column() {
            Column() {
              ElementAvatar({ avatarData: this.vm.avatar(), avatarType: 'User' })
              Text(this.vm.notification.senderName ?? this.vm.notification.senderId)
                .margin({ top: 24 }).fontSize(22).lineHeight('27fp').fontWeight(FontWeight.Bold)
                .textAlign(TextAlign.Center).fontColor($r('app.color.compound_text_primary'))
              Text($r('app.string.screen_incoming_call_subtitle_android'))
                .margin({ top: 8 }).fontSize(16).lineHeight('22fp').letterSpacing('0.25fp')
                .textAlign(TextAlign.Center).fontColor($r('app.color.compound_text_secondary'))
            }.width('100%').padding({ top: 124, left: 20, right: 20 }).layoutWeight(1)
            Row({ space: 48 }) {
              this.action(true, $r('app.string.action_accept'))
              this.action(false, $r('app.string.action_reject'))
            }.padding({ bottom: 64 })
          }.width('100%').height('100%')
          if (this.vm.error) ElementErrorDialog({ content: this.vm.error,
            onSubmit: () => { this.vm.error = '' }, onDismiss: () => { this.vm.error = '' } })
        }.width('100%').height('100%')
      }
    }
    .hideTitleBar(true)
    .backgroundColor(elementTheme.canvas())
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.start(ctx.pathInfo.param as IncomingCallParams | undefined, this.pathStack)
    })
  }
}
