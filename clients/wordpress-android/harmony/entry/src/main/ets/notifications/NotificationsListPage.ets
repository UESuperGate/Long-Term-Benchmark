import { ActionableEmptyView } from '../siteSettings/components/SiteSettingsTagListPage/ActionableEmptyView';
import { NotificationsListPageViewModel, NotificationRow } from './viewmodel/NotificationsListPageViewModel';

@ComponentV2
export struct NotificationsListPage {
  @Event onNavigate: (name: string) => void = () => {};
  @Param listVm: NotificationsListPageViewModel | undefined = undefined;
  @Event onUserPullChange: (pulling: boolean) => void = () => {};
  @Param hasAccessToken: boolean = false;
  @Param permissionWarning: boolean = false;
  @Param selectedSiteExists: boolean = false;
  @Param restConnectionAvailable: boolean = false;
  @Param notes: NotificationRow[] = [];
  @Param loading: boolean = false;
  @Param refreshing: boolean = false;
  @Param newNotes: boolean = false;
  @Event onOpenNote: (noteId: string, filter: string) => void = () => {};
  @Event onRefresh: () => void = () => {};
  @Event onMarkRead: (ids: string[]) => void = () => {};
  @Event onLike: (noteId: string, liked: boolean) => void = () => {};
  @Event onPermissionRequest: () => void = () => {};
  @Event onDismissPermission: () => void = () => {};
  @Event onTerms: () => void = () => {};
  @Event onFaq: () => void = () => {};
  @Local private vm: NotificationsListPageViewModel = new NotificationsListPageViewModel();

  private activeVm(): NotificationsListPageViewModel {
    return this.listVm ?? this.vm;
  }
  private listScroller: Scroller = new Scroller();
  private userPull: boolean = false;
  private tabTitle(index: number): Resource {
    if (index === 1) return $r('app.string.notifications_tab_title_unread_notifications');
    if (index === 2) return $r('app.string.notifications_tab_title_comments');
    if (index === 3) return $r('app.string.notifications_tab_title_subscribers');
    if (index === 4) return $r('app.string.notifications_tab_title_likes');
    return $r('app.string.notifications_tab_title_all');
  }
  private emptyTitle(): Resource {
    if (this.activeVm().tab === 1) return $r('app.string.notifications_empty_unread');
    if (this.activeVm().tab === 2) return $r('app.string.notifications_empty_comments');
    if (this.activeVm().tab === 3) return $r('app.string.notifications_empty_subscribers');
    if (this.activeVm().tab === 4) return $r('app.string.notifications_empty_likes');
    return $r('app.string.notifications_empty_all');
  }
  @Builder private noteRow(note: NotificationRow) {
    Row() {
      Image($r('app.media.ic_notification_unread')).width(8).height(8).opacity(note.unread ? 1 : 0)
        .accessibilityText($r('app.string.notifications_unread_content_description'))
        .accessibilityDescription($r('app.string.notifications_unread_content_description'))
      if (note.avatar.length > 0) {
        Image(note.avatar).width(40).height(40).borderRadius(20).objectFit(ImageFit.Cover)
      } else {
        Image($r('app.media.bg_oval_placeholder_user_32dp')).width(40).height(40).borderRadius(20)
      }
      Column() {
        Text(note.subject).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(16)
        if (note.detail.length > 0) {
          Text(note.detail).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(14)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 12 })
      if (note.canLike) {
        Button(note.liked ? '♥' : '♡').onClick(() => this.onLike(note.id, !note.liked))
      }
    }.width('100%').padding({ left: 8, right: 18, top: 12, bottom: 12 })
      .alignItems(VerticalAlign.Top).onClick(() => this.onOpenNote(note.id, this.activeVm().filter()))
  }
  build() {
    Column() {
      Row() {
        Text($r('app.string.notifications_screen_title')).fontSize(20).fontWeight(FontWeight.Medium).layoutWeight(1)
        if (this.hasAccessToken) {
          Text('⋮').fontSize(24).padding(12).bindMenu([
            { value: $r('app.string.notifications_action_mark_all_as_read'), action: () => {
              this.onMarkRead(this.activeVm().visible(this.notes).map((item: NotificationRow) => item.id));
            } },
            { value: $r('app.string.notification_settings'), action: () => this.onNavigate('NotificationsSettingsPage') }
          ])
        }
      }.width('100%').height(56).padding({ left: 16, right: 4 })
      if (this.hasAccessToken) {
        Scroll() {
          Row() {
            ForEach([0, 1, 2, 3, 4], (index: number) => {
              Column() {
                Text(this.tabTitle(index)).fontWeight(this.activeVm().tab === index ? FontWeight.Medium : FontWeight.Regular)
                  .padding({ left: 16, right: 16 }).height(46).textAlign(TextAlign.Center)
                if (this.activeVm().tab === index) { Divider().strokeWidth(2).color($r('app.color.primary')) }
              }.onClick(() => { void this.activeVm().onTabChanged(index); })
            }, (index: number) => index.toString() + ':' + this.activeVm().tab.toString())
          }
        }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).align(Alignment.Start).width('100%').height(48)
      }
      if (this.permissionWarning && !this.activeVm().warningDismissed) {
        Row() {
          Text($r('app.string.notifications_permission_off_desc')).fontSize(14).layoutWeight(1)
            .onClick(() => this.onPermissionRequest())
          Button($r('app.string.notifications_permission_fix')).onClick(() => this.onPermissionRequest())
          Button('×').accessibilityText($r('app.string.notifications_permission_dismiss_content_description'))
            .accessibilityDescription($r('app.string.notifications_permission_dismiss_content_description'))
            .onClick(() => { this.onDismissPermission(); })
        }.width('100%').height(48).padding({ left: 16 }).backgroundColor($r('app.color.warning_0'))
      }
      if (!this.hasAccessToken) {
        Column() {
          Image($r('app.media.img_illustration_notifications_152dp')).width(152).height(152)
          Text($r('app.string.notifications_jetpack_connection_setup_info')).textAlign(TextAlign.Center)
            .margin({ top: 16, bottom: 16 })
          Button($r('app.string.stats_jetpack_connection_setup')).onClick(() => {
            if (this.selectedSiteExists) {
              this.onNavigate(this.restConnectionAvailable ? 'JetpackRestConnectionPage' : 'JetpackConnectionWebViewPage');
            }
          })
          Text($r('app.string.jetpack_connection_terms_and_conditions', '', '')).textAlign(TextAlign.Center)
            .margin({ top: 16, bottom: 16 }).onClick(() => this.onTerms())
          Button($r('app.string.stats_jetpack_connection_faq')).onClick(() => this.onFaq())
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).padding(16)
      } else if (this.loading && this.activeVm().visible(this.notes).length === 0) {
        Column() { LoadingProgress().width(32).height(32) }.width('100%').layoutWeight(1)
          .justifyContent(FlexAlign.Center)
      } else if (this.activeVm().visible(this.notes).length === 0) {
        Column() { ActionableEmptyView({ title: this.emptyTitle() }) }
          .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).padding(16)
      } else {
        Stack({ alignContent: Alignment.Bottom }) {
          Refresh({ refreshing: this.refreshing }) {
            List({ scroller: this.listScroller }) {
              ForEach(this.activeVm().visible(this.notes), (note: NotificationRow) => {
                ListItem() { this.noteRow(note) }
              }, (note: NotificationRow) => note.id + ':' + note.unread + ':' + note.liked + ':' + note.subject + ':' + note.detail)
            }.width('100%').height('100%')
          }.onStateChange((state: RefreshStatus) => {
            if (state === RefreshStatus.Drag || state === RefreshStatus.OverDrag) {
              this.userPull = true; this.onUserPullChange(true);
            }
            if (state === RefreshStatus.Inactive) {
              this.userPull = false; this.onUserPullChange(false);
            }
          }).onRefreshing(() => { if (this.userPull) { this.onRefresh(); this.userPull = false; } })
          if (this.newNotes && !this.activeVm().newNotesDismissed) {
            Column() {
              Text($r('app.string.notifications_label_new_notifications'))
              Text($r('app.string.notifications_label_new_notifications_subtitle')).fontSize(12)
            }.padding(12).margin({ bottom: 20 }).backgroundColor($r('app.color.primary'))
              .onClick(() => { this.listScroller.scrollToIndex(0); this.activeVm().newNotesDismissed = true; })
          }
        }.width('100%').layoutWeight(1)
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
  }
}
