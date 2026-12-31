import { SiteItem } from '../model/NotificationsSettingsPage2/SiteItem';
import { notificationsSettingsRepository } from '../model/NotificationsSettingsRepository';

@ObservedV2
export class NotificationsSettingsPage2ViewModel {
  @Trace ownSites: SiteItem[] = [];
  @Trace followedSites: SiteItem[] = [];
  @Trace query: string = '';
  @Trace expandedOwn: boolean = false;
  @Trace expandedFollowed: boolean = false;
  @Trace pendingDrafts: boolean = true;
  @Trace showFollowed: boolean = false;
  @Trace selectedSite: string = '';
  @Trace notifyPosts: boolean = false;
  @Trace emailPosts: boolean = false;
  @Trace emailComments: boolean = false;
  @Trace frequency: string = 'instantly';

  async load(): Promise<void> {
    await notificationsSettingsRepository.refreshRemoteSettings();
    const sites = await notificationsSettingsRepository.loadSitesFromCache();
    this.ownSites = sites.own;
    this.followedSites = sites.followed;
    this.pendingDrafts = await notificationsSettingsRepository.loadPendingDraftsEnabled();
  }

  openFollowed(item: SiteItem): void {
    this.selectedSite = item.id; this.notifyPosts = item.notifyPosts; this.emailPosts = item.emailPosts;
    this.emailComments = item.emailComments; this.frequency = item.frequency || 'instantly'; this.showFollowed = true;
  }
  async saveFollowed(): Promise<void> {
    this.followedSites = this.followedSites.map((item: SiteItem) => item.id === this.selectedSite ?
      { id: item.id, name: item.name, notifyPosts: this.notifyPosts, emailPosts: this.emailPosts,
        emailComments: this.emailComments, frequency: this.frequency } : item);
    this.showFollowed = false;
  }
  async setPendingDrafts(value: boolean): Promise<void> {
    this.pendingDrafts = value;
    await notificationsSettingsRepository.savePendingDraftsEnabled(value);
  }
  sites(followed: boolean): SiteItem[] {
    const values = followed ? this.followedSites : this.ownSites;
    const filtered = values.filter((item: SiteItem) => item.name.toLowerCase().includes(this.query.trim().toLowerCase()));
    if (followed) filtered.sort((a: SiteItem, b: SiteItem) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
    return (followed ? this.expandedFollowed : this.expandedOwn) || this.query.length > 0 ? filtered : filtered.slice(0, 3);
  }
}