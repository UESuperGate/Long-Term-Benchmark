import { ReaderPostRepository, DiscoverFeedKind } from '../data/ReaderPostRepository';
import { ReaderPostStore } from '../../persistence/ReaderPostStore';
import { ReaderPreferences } from '../data/ReaderPreferences';
import { ReaderNetworkGate } from '../data/ReaderNetworkGate';

export interface ReaderDiscoverPost {
  id: string;
  blogId: string;
  blogName: string;
  published: string;
  title: string;
  excerpt: string;
  image: string;
  likeCount: string;
  commentCount: string;
  liked: boolean;
  following: boolean;
}

const FEEDS: DiscoverFeedKind[] = ['freshly_pressed', 'recommended', 'latest'];

@ObservedV2
export class ReaderDiscoverTabsPageViewModel {
  @Trace selectedTab: number = 0;
  @Trace state: string = 'loading';
  @Trace posts: ReaderDiscoverPost[] = [];
  private initialized: boolean = false;

  async restoreSelection(): Promise<void> {
    const saved = await ReaderPreferences.getDiscoverTabIndex(0);
    this.selectedTab = Math.max(0, Math.min(saved, FEEDS.length - 1));
    this.initialized = true;
    await this.loadCurrentTab();
  }

  async selectTab(index: number): Promise<void> {
    this.selectedTab = Math.max(0, Math.min(index, FEEDS.length - 1));
    await ReaderPreferences.setDiscoverTabIndex(this.selectedTab);
    this.posts = [];
    this.state = 'loading';
    await this.loadCurrentTab();
  }

  async loadCurrentTab(before?: string): Promise<void> {
    await ReaderNetworkGate.refresh();
    if (!ReaderNetworkGate.isAvailableSync()) {
      this.state = 'offline';
      return;
    }
    const kind = FEEDS[this.selectedTab];
    const records = await ReaderPostRepository.fetchDiscoverFeed(kind, before);
    this.posts = records.map((r) => ReaderPostStore.toDiscoverPost(r));
    this.state = this.posts.length > 0 ? 'content' : 'empty';
  }

  async loadMore(oldestDate: string): Promise<void> {
    if (this.posts.length >= 200) {
      return;
    }
    const kind = FEEDS[this.selectedTab];
    const more = await ReaderPostRepository.fetchDiscoverFeed(kind, oldestDate);
    if (more.length > 0) {
      const merged = [...this.posts];
      more.forEach((r) => merged.push(ReaderPostStore.toDiscoverPost(r)));
      this.posts = merged;
    }
  }

  scrollToTopRequested(): void {
    // Host forwards to visible list; data already loaded.
  }
}