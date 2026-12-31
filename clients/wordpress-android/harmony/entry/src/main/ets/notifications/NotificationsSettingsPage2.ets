import { NotificationsSettingsPage2ViewModel } from './viewmodel/NotificationsSettingsPage2ViewModel';
import { SiteItem } from './model/NotificationsSettingsPage2/SiteItem';

@Builder
export function NotificationsSettingsPage2Builder() { NotificationsSettingsPage2() }

@ComponentV2
export struct NotificationsSettingsPage2 {
  @Param embedInMaster: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: NotificationsSettingsPage2ViewModel = new NotificationsSettingsPage2ViewModel();
  @Local selectedOwn: string = '';
  @Local showOther: boolean = false;
  private contentReady: boolean = false;

  @Builder
  followedDialog() {
    Column() {
      Text($r('app.string.notification_settings_followed_dialog_title')).fontSize(20).margin({ bottom: 16 })
      Row() {
        Text($r('app.string.notification_settings_followed_dialog_notification_posts_switch')).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.vm.notifyPosts }).onChange((v: boolean) => { this.vm.notifyPosts = v })
      }.width('100%')
      Text($r('app.string.notification_settings_followed_dialog_notification_posts_description')).fontSize(14).margin({ top: 8, bottom: 16 })
      Row() {
        Text($r('app.string.notification_settings_followed_dialog_email_posts_switch')).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.vm.emailPosts }).onChange((v: boolean) => { this.vm.emailPosts = v })
      }.width('100%')
      if (this.vm.emailPosts) {
        Radio({ value: 'instantly', group: 'frequency' }).checked(this.vm.frequency === 'instantly').onChange(() => { this.vm.frequency = 'instantly' })
        Text($r('app.string.notification_settings_followed_dialog_email_posts_instantly'))
        Radio({ value: 'daily', group: 'frequency' }).checked(this.vm.frequency === 'daily').onChange(() => { this.vm.frequency = 'daily' })
        Text($r('app.string.notification_settings_followed_dialog_email_posts_daily'))
        Radio({ value: 'weekly', group: 'frequency' }).checked(this.vm.frequency === 'weekly').onChange(() => { this.vm.frequency = 'weekly' })
        Text($r('app.string.notification_settings_followed_dialog_email_posts_weekly'))
      }
      Row() {
        Text($r('app.string.notification_settings_followed_dialog_email_comments')).layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.vm.emailComments }).onChange((v: boolean) => { this.vm.emailComments = v })
      }.width('100%').margin({ top: 16 })
      Row({ space: 16 }) {
        Button($r('app.string.cancel')).onClick(() => { this.vm.showFollowed = false })
        Button($r('app.string.ok')).onClick(() => { void this.vm.saveFollowed(); })
      }.margin({ top: 16 })
    }.width('100%').padding(24).alignItems(HorizontalAlign.Start)
  }

  private ensureLoaded(): void {
    if (!this.contentReady) {
      this.contentReady = true;
      void this.vm.load();
    }
  }

  @Builder
  private settingsContent() {
    if (this.vm.ownSites.length > 15 || this.vm.followedSites.length > 15) {
      TextInput({ placeholder: $r('app.string.search_sites'), text: this.vm.query })
        .onChange((v: string) => { this.vm.query = v }).margin({ left: 16, right: 16 })
    }
    Scroll() {
      Column() {
        if (this.selectedOwn.length > 0 || this.showOther) {
          Text($r('app.string.notification_types')).fontSize(14).padding(16)
          Text($r('app.string.notifications_tab')).width('100%').padding(16)
          Text($r('app.string.email')).width('100%').padding(16)
          Text($r('app.string.app_notifications')).width('100%').padding(16)
          Button($r('app.string.back')).onClick(() => { this.selectedOwn = ''; this.showOther = false })
        }
        Text($r('app.string.notification_settings_category_your_sites')).fontSize(14).padding({ left: 16, top: 16, bottom: 8 })
        ForEach(this.vm.sites(false), (item: SiteItem) => {
          Text(item.name).width('100%').padding(16).onClick(() => { this.selectedOwn = item.id })
        }, (item: SiteItem) => item.id + item.name)
        if (this.vm.ownSites.length > 3 && !this.vm.expandedOwn) {
          Text($r('app.string.notification_settings_item_your_sites_all_your_sites')).width('100%').padding(16)
            .onClick(() => { this.vm.expandedOwn = true })
        }
        if (this.vm.followedSites.length > 0) {
          Text($r('app.string.notification_settings_category_followed_sites')).fontSize(14).padding({ left: 16, top: 16, bottom: 8 })
          ForEach(this.vm.sites(true), (item: SiteItem) => {
            Text(item.name).width('100%').padding(16).onClick(() => { this.vm.openFollowed(item) })
          }, (item: SiteItem) => item.id + item.name)
          if (this.vm.followedSites.length > 3 && !this.vm.expandedFollowed) {
            Text($r('app.string.notification_settings_item_your_sites_all_followed_sites')).width('100%').padding(16)
              .onClick(() => { this.vm.expandedFollowed = true })
          }
        }
        Text($r('app.string.notification_settings_category_other')).fontSize(14).padding({ left: 16, top: 16, bottom: 8 })
        Text($r('app.string.notification_settings_item_other_comments_other_blogs')).width('100%').padding(16)
          .onClick(() => { this.showOther = true })
        Row() {
          Text($r('app.string.notification_settings_item_other_pending_drafts')).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.vm.pendingDrafts })
            .onChange((v: boolean) => { void this.vm.setPendingDrafts(v); })
        }.width('100%').padding(16)
        Text($r('app.string.notification_settings_item_other_account_emails')).width('100%').padding(16)
          .onClick(() => { this.showOther = true })
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.layoutWeight(1).align(Alignment.TopStart)
  }

  build() {
    if (this.embedInMaster) {
      Column() {
        this.settingsContent()
      }
        .width('100%')
        .layoutWeight(1)
        .onAppear(() => { this.ensureLoaded(); })
        .bindSheet(this.vm.showFollowed, this.followedDialog(), { showClose: false, onDisappear: () => { this.vm.showFollowed = false } })
    } else {
      NavDestination() {
        Column() {
          Row() {
            Text('‹').fontSize(30).onClick(() => { this.pathStack.pop() })
            Text($r('app.string.notification_settings')).fontSize(20).margin({ left: 24 })
          }.height(56).width('100%').padding({ left: 16, right: 16 })
          this.settingsContent()
        }.width('100%').height('100%')
      }.hideTitleBar(true).backgroundColor($r('app.color.white'))
        .onReady((ctx: NavDestinationContext) => {
          this.pathStack = ctx.pathStack;
          this.ensureLoaded();
        })
        .bindSheet(this.vm.showFollowed, this.followedDialog(), { showClose: false, onDisappear: () => { this.vm.showFollowed = false } })
    }
  }
}