import { statsRemoteRepository } from '../repository/StatsRemoteRepository';
import { formatSubscriberSince } from '../util/SubscriberSinceFormatter';

export interface SubscriberDetailItem {
  displayName: string;
  formattedDate: string;
}

export interface SubscribersDetailParams {
  state?: string;
  items?: SubscriberDetailItem[];
  loadingMore?: boolean;
  canLoadMore?: boolean;
}

const PAGE_SIZE: number = 20;

@ObservedV2
export class SubscribersListDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace items: SubscriberDetailItem[] = [];
  @Trace loadingMore: boolean = false;
  @Trace canLoadMore: boolean = false;
  private currentPage: number = 0;
  private initialLoading: boolean = false;
  private loadMoreMutex: boolean = false;

  initialize(params?: SubscribersDetailParams): void {
    if (params?.state !== undefined) {
      this.state = params.state;
      this.items = params.items ?? [];
      this.loadingMore = params.loadingMore ?? false;
      this.canLoadMore = params.canLoadMore ?? false;
      return;
    }
    void this.loadInitial();
  }

  async loadInitial(): Promise<void> {
    if (this.items.length > 0 || this.initialLoading) {
      return;
    }
    this.initialLoading = true;
    this.state = 'loading';
    this.currentPage = 1;
    const result = await statsRemoteRepository.fetchSubscribersPage(this.currentPage, PAGE_SIZE);
    this.initialLoading = false;
    if (!result.ok) {
      this.state = 'error';
      this.canLoadMore = false;
      return;
    }
    const mapped: SubscriberDetailItem[] = [];
    for (let i = 0; i < result.items.length; i++) {
      const row = result.items[i];
      const item: SubscriberDetailItem = {
        displayName: row.displayName,
        formattedDate: formatSubscriberSince(row.subscribedSince)
      };
      mapped.push(item);
    }
    this.items = mapped;
    this.canLoadMore = result.items.length === PAGE_SIZE;
    this.state = 'loaded';
  }

  async retry(): Promise<void> {
    this.items = [];
    this.currentPage = 0;
    await this.loadInitial();
  }

  async loadMore(): Promise<void> {
    if (!this.canLoadMore || this.loadingMore || this.loadMoreMutex) {
      return;
    }
    this.loadMoreMutex = true;
    this.loadingMore = true;
    const nextPage = this.currentPage + 1;
    const result = await statsRemoteRepository.fetchSubscribersPage(nextPage, PAGE_SIZE);
    this.loadingMore = false;
    if (!result.ok) {
      this.loadMoreMutex = false;
      return;
    }
    if (result.items.length > 0) {
      this.currentPage = nextPage;
      for (let i = 0; i < result.items.length; i++) {
        const row = result.items[i];
        const item: SubscriberDetailItem = {
          displayName: row.displayName,
          formattedDate: formatSubscriberSince(row.subscribedSince)
        };
        this.items.push(item);
      }
    }
    this.canLoadMore = result.items.length === PAGE_SIZE;
    this.loadMoreMutex = false;
  }
}