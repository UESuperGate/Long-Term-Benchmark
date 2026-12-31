import { RecipientDisappearingMessagesPageViewModel } from './viewmodel/RecipientDisappearingMessagesPageViewModel'

@Builder
export function RecipientDisappearingMessagesPageBuilder() {
  RecipientDisappearingMessagesPage()
}

@ComponentV2
export struct RecipientDisappearingMessagesPage {
  @Local private vm: RecipientDisappearingMessagesPageViewModel = new RecipientDisappearingMessagesPageViewModel()
  @Local private showCustom: boolean = false
  private pathStack: NavPathStack = new NavPathStack()
  private values: number[] = [0, 2419200, 604800, 86400, 28800, 3600, 300, 30]
  private labels: Resource[] = [
    $r('app.string.ExpireTimerSettingsFragment__off'),
    $r('app.string.ExpireTimerSettingsFragment__4_weeks'),
    $r('app.string.ExpireTimerSettingsFragment__1_week'),
    $r('app.string.ExpireTimerSettingsFragment__1_day'),
    $r('app.string.ExpireTimerSettingsFragment__8_hours'),
    $r('app.string.ExpireTimerSettingsFragment__1_hour'),
    $r('app.string.ExpireTimerSettingsFragment__5_minutes'),
    $r('app.string.ExpireTimerSettingsFragment__30_seconds')
  ]

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Row() {
            Text('‹').fontSize(28).onClick(() => this.pathStack.pop())
            Text($r('app.string.PrivacySettingsFragment__disappearing_messages')).fontSize(20).layoutWeight(1)
          }.width('100%').padding(16)
          Scroll() {
            Column() {
              Text($r('app.string.ExpireTimerSettingsFragment__when_enabled_new_messages_sent_and_received_in_this_chat_will_disappear_after_they_have_been_seen'))
                .width('100%').padding(16)
              ForEach(this.values, (seconds: number, index: number) => {
                Row() {
                  Text(this.labels[index]).layoutWeight(1)
                  Radio({ value: seconds.toString(), group: 'expiration' }).checked(this.vm.selectedSeconds === seconds)
                }.width('100%').padding(16).onClick(() => this.vm.select(seconds))
              }, (seconds: number) => seconds.toString())
              Row() {
                Text($r('app.string.ExpireTimerSettingsFragment__custom_time')).layoutWeight(1)
                Radio({ value: 'custom', group: 'expiration' }).checked(!this.values.includes(this.vm.selectedSeconds))
              }.width('100%').padding(16).onClick(() => { this.showCustom = true })
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1).width('100%').align(Alignment.TopStart)
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        Button($r('app.string.ExpireTimerSettingsFragment__save'))
          .margin(16)
          .onClick(() => {
            // TODO(data-layer): persist recipient timer and report failures before closing.
            if (this.vm.forResultMode) {
              this.pathStack.pop({ value: this.vm.selectedSeconds })
            } else {
              this.pathStack.pop()
            }
          })
        if (this.showCustom) {
          Column() {
            Text($r('app.string.ExpireTimerSettingsFragment__custom_time'))
            Button($r('app.string.ExpireTimerSettingsFragment__set'))
              .onClick(() => { this.showCustom = false })
          }.padding(16).alignItems(HorizontalAlign.Start)
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      // TODO(data-layer): decode recipientId, forResultMode and initialValue.
    })
  }
}
