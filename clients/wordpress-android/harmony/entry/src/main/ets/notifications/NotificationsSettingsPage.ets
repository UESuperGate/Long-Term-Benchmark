import { NotificationsSettingsPage2 } from './NotificationsSettingsPage2';
import { NotificationsSettingsPageViewModel } from './viewmodel/NotificationsSettingsPageViewModel';

@Builder
export function NotificationsSettingsPageBuilder() { NotificationsSettingsPage() }

@ComponentV2
export struct NotificationsSettingsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: NotificationsSettingsPageViewModel = new NotificationsSettingsPageViewModel();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(30).onClick(() => { this.pathStack.pop() })
          Text($r('app.string.notification_settings')).fontSize(20).margin({ left: 24 })
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        Row() {
          Text(this.vm.enabled ? $r('app.string.notification_settings_main_status_on') : $r('app.string.notification_settings_main_status_off'))
            .fontSize(16).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.vm.enabled })
            .onChange((value: boolean) => { void this.vm.setEnabled(value); })
        }.width('100%').height(56).padding({ left: 72, right: 16 })
        if (this.vm.message.length > 0) {
          Text(this.vm.message).width('100%').layoutWeight(1).textAlign(TextAlign.Center)
        } else if (!this.vm.enabled) {
          Column() {
            Text($r('app.string.notification_settings_main_off_title')).fontSize(16).margin({ top: 24 })
            Text($r('app.string.notification_settings_main_off_message')).fontSize(14).margin({ top: 16, bottom: 16 })
          }.width('100%').padding({ left: 72, right: 16 }).alignItems(HorizontalAlign.Start)
        } else {
          NotificationsSettingsPage2({ embedInMaster: true })
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        void this.vm.load();
      })
  }
}
