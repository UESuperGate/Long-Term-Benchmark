import { SelectedSiteStore } from '../../persistence/SelectedSiteStore';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { SubscriberDetailData } from '../../statistics/viewmodel/SubscribersDetailPageViewModel';
import { SubscriberPlanData } from '../viewmodel/SubscribersPlanPageViewModel';
import { SubscriberListItem } from '../viewmodel/SubscribersListPageViewModel';
import { SubscribersApi } from '../data/SubscribersApi';

const PREF_SORT: string = 'SubscribersViewModel_SORT_BY';
const PREF_SORT_ORDER: string = 'SubscribersViewModel_SORT_ORDER';
const PREF_FILTER: string = 'SubscribersViewModel_FILTER';

@ObservedV2
export class SubscribersCoordinator {
  @Trace screen: string = 'list';
  @Trace items: SubscriberListItem[] = [];
  @Trace loadingState: string = 'loading';
  @Trace refreshing: boolean = false;
  @Trace errorMessage: string = '';
  @Trace selected: SubscriberDetailData = new SubscriberDetailData();
  @Trace plan: SubscriberPlanData = new SubscriberPlanData();
  @Trace addInProgress: boolean = false;
  @Trace addFailed: boolean = false;
  @Trace deleteFailed: boolean = false;
  @Trace searchQuery: string = '';
  @Trace filter: string = '';
  @Trace sort: string = 'date';
  @Trace ascending: boolean = true;
  private siteId: number = 0;
  private page: number = 1;
  private hasMore: boolean = false;
  private fetchInFlight: boolean = false;
  private searchTimer: number = -1;

  async bootstrap(): Promise<void> {
    this.siteId = await SelectedSiteStore.getRemoteSiteId();
    this.sort = (await appPreferencesStore.getString(PREF_SORT, 'date'));
    this.ascending = (await appPreferencesStore.getNumber(PREF_SORT_ORDER, 0)) === 0;
    this.filter = (await appPreferencesStore.getString(PREF_FILTER, ''));
    await this.fetchPage(true, false);
  }

  private async persistSortPrefs(): Promise<void> {
    await appPreferencesStore.setString(PREF_SORT, this.sort);
    await appPreferencesStore.setNumber(PREF_SORT_ORDER, this.ascending ? 0 : 1);
    await appPreferencesStore.setString(PREF_FILTER, this.filter);
  }

  async fetchPage(reset: boolean, loadMore: boolean): Promise<void> {
    if (this.fetchInFlight) {
      return;
    }
    if (reset) {
      this.page = 1;
      this.loadingState = 'loading';
    }
    if (!isNetworkAvailable() && this.items.length === 0) {
      this.loadingState = 'offline';
      return;
    }
    if (!loadMore) {
      this.fetchInFlight = true;
    }
    try {
      const result = await SubscribersApi.listSubscribers(
        this.siteId,
        this.page,
        this.searchQuery,
        this.filter,
        this.sort,
        this.ascending
      );
      if (reset) {
        this.items = result.items;
      } else {
        const merged = this.items.slice();
        for (let i = 0; i < result.items.length; i++) {
          merged.push(result.items[i]);
        }
        this.items = merged;
      }
      this.hasMore = result.hasMore;
      if (this.items.length === 0) {
        this.loadingState = this.searchQuery.length > 0 ? 'emptySearch' : 'empty';
      } else {
        this.loadingState = 'content';
      }
    } catch (e) {
      this.errorMessage = String(e);
      this.loadingState = this.items.length > 0 ? 'content' : 'error';
    } finally {
      this.fetchInFlight = false;
      this.refreshing = false;
    }
  }

  scheduleSearch(query: string): void {
    this.searchQuery = query;
    if (this.searchTimer >= 0) {
      clearTimeout(this.searchTimer);
    }
    this.searchTimer = setTimeout(() => {
      this.fetchPage(true, false);
    }, 500);
  }

  async onFilter(filter: string): Promise<void> {
    this.filter = filter;
    await this.persistSortPrefs();
    await this.fetchPage(true, false);
  }

  async onSort(field: string, ascending: boolean): Promise<void> {
    this.sort = field.length > 0 ? field : 'date';
    this.ascending = ascending;
    await this.persistSortPrefs();
    await this.fetchPage(true, false);
  }

  async refresh(): Promise<void> {
    this.refreshing = true;
    await this.fetchPage(true, false);
  }

  async fetchMore(): Promise<void> {
    if (!this.hasMore) {
      return;
    }
    this.page++;
    await this.fetchPage(false, true);
  }

  selectItem(item: SubscriberListItem): void {
    this.selected = SubscribersApi.toDetail(item);
    this.screen = 'detail';
    if (item.subscriptionId > 0) {
      SubscribersApi.fetchSubscriberStats(this.siteId, item.subscriptionId).then((stats) => {
        this.selected.hasStats = stats.hasStats === true;
        if (stats.emailsSent !== undefined) {
          this.selected.emailsSent = stats.emailsSent;
        }
        if (stats.uniqueOpens !== undefined) {
          this.selected.uniqueOpens = stats.uniqueOpens;
        }
        if (stats.uniqueClicks !== undefined) {
          this.selected.uniqueClicks = stats.uniqueClicks;
        }
      }).catch(() => {});
    }
  }

  openPlan(index: number): void {
    if (index < this.selected.plans.length) {
      const plan = new SubscriberPlanData();
      plan.title = this.selected.plans[index].title;
      this.plan = plan;
      this.screen = 'plan';
    }
  }

  async submitAdd(emails: string[]): Promise<boolean> {
    this.addInProgress = true;
    this.addFailed = false;
    try {
      const uploadId = await SubscribersApi.addSubscribers(this.siteId, emails);
      if (uploadId === 0) {
        this.addFailed = true;
        return false;
      }
      await this.fetchPage(true, false);
      this.screen = 'list';
      return true;
    } catch (_e) {
      this.addFailed = true;
      return false;
    } finally {
      this.addInProgress = false;
    }
  }

  async deleteSelected(): Promise<boolean> {
    const item = this.selected.rawSubscriber;
    if (item === undefined) {
      return false;
    }
    try {
      await SubscribersApi.deleteSubscriber(this.siteId, item);
      this.items = this.items.filter((i: SubscriberListItem) => i.userId !== item.userId);
      this.screen = 'list';
      return true;
    } catch (_e) {
      this.deleteFailed = true;
      return false;
    }
  }

  back(): void {
    if (this.screen === 'plan') {
      this.screen = 'detail';
    } else if (this.screen !== 'list') {
      this.screen = 'list';
    }
  }
}