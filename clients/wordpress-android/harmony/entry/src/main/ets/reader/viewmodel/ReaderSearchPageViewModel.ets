import { ReaderDiscoverPost } from './ReaderDiscoverTabsPageViewModel';
import { ReaderSearchSuggestionStore } from '../../persistence/ReaderSearchSuggestionStore';
import { ReaderPostRepository } from '../data/ReaderPostRepository';
import { ReaderPostStore } from '../../persistence/ReaderPostStore';
import { ReaderNetworkGate } from '../data/ReaderNetworkGate';
import { ReaderCommentRepository } from '../data/ReaderCommentRepository';

export interface ReaderSearchSite {
  id: string;
  name: string;
  url: string;
  description: string;
}

@ObservedV2
export class ReaderSearchPageViewModel {
  @Trace query: string = '';
  @Trace submitted: string = '';
  @Trace tab: number = 0;
  @Trace state: string = 'initial';
  @Trace suggestions: string[] = [];
  @Trace posts: ReaderDiscoverPost[] = [];
  @Trace sites: ReaderSearchSite[] = [];
  private history: string[] = [];
  private siteOffset: number = 0;

  async onAppear(): Promise<void> {
    this.history = await ReaderSearchSuggestionStore.list();
    this.suggestions = this.history.slice();
    if (!ReaderCommentRepository.hasAccessToken()) {
      this.state = 'no_token';
    }
  }

  changeQuery(value: string): void {
    this.query = value;
    if (value.trim().length === 0 || this.submitted.length === 0) {
      this.submitted = '';
      this.state = 'initial';
      this.suggestions = this.history.filter((entry: string) =>
        entry.toLowerCase().includes(value.toLowerCase()));
      this.tab = 0;
      this.posts = [];
      this.sites = [];
    }
  }

  async submit(value: string): Promise<void> {
    const query = value.trim();
    if (!query) {
      return;
    }
    this.query = query;
    this.submitted = query;
    await ReaderSearchSuggestionStore.record(query);
    this.history = await ReaderSearchSuggestionStore.list();
    this.suggestions = [];
    this.tab = 0;
    this.posts = [];
    this.sites = [];
    this.siteOffset = 0;
    await ReaderNetworkGate.refresh();
    if (!ReaderNetworkGate.isAvailableSync()) {
      this.state = 'offline';
      return;
    }
    this.state = 'loading';
    try {
      const records = await ReaderPostRepository.searchPosts(query, 0);
      if (this.submitted !== query) {
        return;
      }
      this.posts = records.map((r) => ReaderPostStore.toDiscoverPost(r));
      const siteRows = await ReaderPostRepository.searchSites(query, 0);
      if (this.submitted === query) {
        this.sites = siteRows.map((s) => ({
          id: s.id, name: s.name, url: s.url, description: s.description
        }));
      }
      this.state = this.posts.length === 0 && this.sites.length === 0 ? 'empty' : 'results';
    } catch (_e) {
      this.state = 'error';
    }
  }

  async loadMoreSites(): Promise<void> {
    if (this.submitted.length === 0) {
      return;
    }
    this.siteOffset += 20;
    const siteRows = await ReaderPostRepository.searchSites(this.submitted, this.siteOffset);
    if (siteRows.length === 0) {
      return;
    }
    const mapped = siteRows.map((s) => ({
      id: s.id, name: s.name, url: s.url, description: s.description
    }));
    this.sites = [...this.sites, ...mapped];
  }

  async clearHistory(): Promise<void> {
    await ReaderSearchSuggestionStore.clearAll();
    this.history = [];
    this.suggestions = [];
  }

  onNetworkRestored(): void {
    if (this.submitted.length > 0) {
      this.submit(this.submitted);
    }
  }
}