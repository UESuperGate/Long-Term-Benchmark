import { SignalStore } from '../../preferences/SignalStore';
import {
  MainCallFilter,
  MainChatFilter,
  MainListTab,
  MainToolbarMode,
  ProxyToolbarState,
} from '../../messaging/main/MainListTab';
import {
  MainNavigationBadgeState,
  MainNavigationRepository,
} from '../../messaging/main/MainNavigationRepository';
import { MainToolbarRepository } from '../../messaging/main/MainToolbarRepository';

@ObservedV2
export class MainPageViewModel {
  @Trace tab: MainListTab = MainListTab.CHATS;
  @Trace toolbarMode: MainToolbarMode = MainToolbarMode.FULL;
  @Trace searchQuery: string = '';
  @Trace showArchive: boolean = false;
  @Trace actionModeActive: boolean = false;
  @Trace chatFilter: MainChatFilter = MainChatFilter.ALL;
  @Trace callFilter: MainCallFilter = MainCallFilter.ALL;
  @Trace proxyState: ProxyToolbarState = ProxyToolbarState.NONE;
  @Trace contentReady: boolean = false;
  @Trace badges: MainNavigationBadgeState = {
    chatsCount: 0,
    callsCount: 0,
    storiesCount: 0,
    storyFailure: false,
  };
  @Trace snackbarMessage: Resource | string = '';
  @Trace showSnackbar: boolean = false;
  @Trace storiesFeatureEnabled: boolean = true;

  private badgeRefresh: (() => void) | undefined;

  async onAppear(): Promise<void> {
    this.storiesFeatureEnabled = true;
    this.refreshProxyIcon();
    this.badgeRefresh = MainNavigationRepository.subscribeBadges((state) => {
      this.badges = state;
    });
    this.maybeShowVerificationCodeSheet();
  }

  onDisappear(): void {
    this.badgeRefresh = undefined;
  }

  onFirstListRender(): void {
    this.contentReady = true;
  }

  selectTab(index: number): void {
    const next = index as MainListTab;
    if (this.tab === next) {
      this.revealListForCurrentTab();
      return;
    }
    this.tab = next;
    this.toolbarMode = MainToolbarMode.FULL;
    this.showArchive = false;
  }

  revealListForCurrentTab(): void {
    if (this.toolbarMode === MainToolbarMode.SEARCH) {
      this.closeSearch();
    }
    if (this.actionModeActive) {
      this.endActionMode();
    }
  }

  handleBack(): boolean {
    if (this.toolbarMode === MainToolbarMode.SEARCH) {
      this.closeSearch();
      return true;
    }
    if (this.actionModeActive) {
      this.endActionMode();
      return true;
    }
    if (this.showArchive) {
      this.showArchive = false;
      this.toolbarMode = MainToolbarMode.FULL;
      return true;
    }
    if (this.tab !== MainListTab.CHATS) {
      this.tab = MainListTab.CHATS;
      return true;
    }
    return false;
  }

  openSearch(): void {
    this.toolbarMode = MainToolbarMode.SEARCH;
  }

  closeSearch(): void {
    this.toolbarMode = MainToolbarMode.FULL;
    this.searchQuery = '';
  }

  setSearchQuery(value: string): void {
    this.searchQuery = value;
  }

  enterArchive(): void {
    this.showArchive = true;
    this.toolbarMode = MainToolbarMode.ARCHIVE;
  }

  exitArchive(): void {
    this.showArchive = false;
    this.toolbarMode = MainToolbarMode.FULL;
  }

  endActionMode(): void {
    this.actionModeActive = false;
    this.toolbarMode = MainToolbarMode.FULL;
  }

  toggleUnreadChatFilter(): void {
    this.chatFilter = this.chatFilter === MainChatFilter.UNREAD
      ? MainChatFilter.ALL
      : MainChatFilter.UNREAD;
  }

  toggleMissedCallFilter(): void {
    this.callFilter = this.callFilter === MainCallFilter.MISSED
      ? MainCallFilter.ALL
      : MainCallFilter.MISSED;
  }

  async markAllRead(): Promise<void> {
    await MainToolbarRepository.markAllChatsRead();
    this.showTransientSnackbar('Marked all as read');
  }

  lockSignal(): void {
    // Key cache clear is wired via wiring.md shared KeyCacheLock consumer.
    this.showTransientSnackbar('Locked');
  }

  hasPassphraseMenu(): boolean {
    return !SignalStore.get().settings.passphraseDisabled;
  }

  showStoryTab(): boolean {
    return this.storiesFeatureEnabled;
  }

  navigationBarHeightVp(): number {
    return SignalStore.get().settings.useCompactNavigationBar ? 48 : 80;
  }

  formatBadgeCount(count: number): string {
    if (count <= 0) {
      return '';
    }
    if (count > 99) {
      return '99+';
    }
    return `${count}`;
  }

  refreshProxyIcon(): void {
    const store = SignalStore.get();
    if (!store.proxy.isProxyEnabled()) {
      this.proxyState = ProxyToolbarState.NONE;
      return;
    }
    if (this.proxyState === ProxyToolbarState.NONE) {
      this.proxyState = ProxyToolbarState.CONNECTING;
    }
  }

  updateProxyStatus(state: ProxyToolbarState): void {
    this.proxyState = state;
  }

  private maybeShowVerificationCodeSheet(): void {
    const store = SignalStore.get();
    const requestedAt = store.account.verificationCodeRequestedAtMs;
    if (requestedAt <= 0) {
      return;
    }
    const tenMinutesMs = 10 * 60 * 1000;
    if (Date.now() - requestedAt < tenMinutesMs) {
      // Sheet host is global overlay; flag cleared after display per spec 4.1 step 4.
      store.account.clearVerificationCodeRequestedAt();
    }
  }

  private showTransientSnackbar(message: Resource | string): void {
    this.snackbarMessage = message;
    this.showSnackbar = true;
  }

  dismissSnackbar(): void {
    this.showSnackbar = false;
  }
}