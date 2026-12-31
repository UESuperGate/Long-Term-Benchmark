import { ReaderPreferences } from '../data/ReaderPreferences';
import { ReaderNetworkGate } from '../data/ReaderNetworkGate';
import { ReaderDiscoverTabsPageViewModel } from './ReaderDiscoverTabsPageViewModel';
import { ReaderInterestsRepository } from '../data/ReaderInterestsRepository';

export interface ReaderInterest {
  slug: string;
  title: string;
}

@ObservedV2
export class ReaderPageViewModel {
  @Trace feed: string = 'discover';
  @Trace feedState: string = 'loading';
  @Trace discoverTab: number = 0;
  @Trace showInterests: boolean = false;
  @Trace showFilter: boolean = false;
  @Trace interests: ReaderInterest[] = [];
  readonly discoverVm: ReaderDiscoverTabsPageViewModel = new ReaderDiscoverTabsPageViewModel();

  async onAppear(): Promise<void> {
    this.feed = await ReaderPreferences.getSelectedFeed('discover');
    await this.selectFeed(this.feed);
  }

  async selectFeed(feed: string): Promise<void> {
    this.feed = feed;
    this.feedState = 'loading';
    await ReaderPreferences.setSelectedFeed(feed);
    await ReaderNetworkGate.refresh();
    if (!ReaderNetworkGate.isAvailableSync() && feed !== 'tags') {
      this.feedState = 'offline';
      return;
    }
    if (feed === 'discover') {
      await this.discoverVm.restoreSelection();
      this.discoverTab = this.discoverVm.selectedTab;
      this.feedState = this.discoverVm.state;
    } else {
      this.feedState = 'content';
    }
    this.interests = await ReaderInterestsRepository.loadInterests();
    if (this.interests.length === 0 && feed === 'tags') {
      this.showInterests = true;
    }
  }

  async saveInterests(slugs: string[]): Promise<boolean> {
    const ok = await ReaderInterestsRepository.saveSelected(slugs);
    if (ok) {
      this.showInterests = false;
      this.interests = await ReaderInterestsRepository.loadInterests();
    }
    return ok;
  }
}