import { NotificationsListPage } from './NotificationsListPage';
import { NotificationsListPageViewModel } from './viewmodel/NotificationsListPageViewModel';
import { notificationListNavigation } from './model/NotificationListNavigation';

@ComponentV2
export struct NotificationsListHost {
  @Event onNavigate: (name: string) => void = () => {};
  @Param permissionWarning: boolean = false;
  @Param selectedSiteExists: boolean = false;
  @Param restConnectionAvailable: boolean = false;
  @Local private vm: NotificationsListPageViewModel = new NotificationsListPageViewModel();
  private userPull: boolean = false;
  private appeared: boolean = false;

  build() {
    NotificationsListPage({
      onNavigate: (next: string) => this.onNavigate(next),
      hasAccessToken: this.vm.hasAccessToken,
      permissionWarning: this.permissionWarning,
      selectedSiteExists: this.selectedSiteExists,
      restConnectionAvailable: this.restConnectionAvailable,
      notes: this.vm.notes,
      loading: this.vm.loading,
      refreshing: this.vm.refreshing,
      newNotes: this.vm.newNotes,
      listVm: this.vm,
      onOpenNote: (noteId: string, filter: string) => {
        notificationListNavigation.openDetail(noteId, filter);
      },
      onRefresh: () => { void this.vm.refresh(this.userPull); },
      onMarkRead: (_ids: string[]) => { void this.vm.markVisibleRead(); },
      onLike: (noteId: string, liked: boolean) => { void this.vm.toggleLike(noteId, liked); },
      onPermissionRequest: () => { notificationListNavigation.requestPermission(); },
      onDismissPermission: () => { void this.vm.dismissPermissionWarning(); },
      onTerms: () => { notificationListNavigation.openTerms(); },
      onFaq: () => { notificationListNavigation.openFaq(); },
      onUserPullChange: (pulling: boolean) => { this.userPull = pulling; }
    })
      .onAppear(() => {
        if (!this.appeared) {
          this.appeared = true;
          void this.vm.onAppear();
        }
      })
  }
}