import { authorsStatsRepository } from '../service/AuthorsStatsRepository';
import { siteListStore } from '../../persistence/SiteListStore';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';

export interface AuthorDetailItem {
  name: string;
  views: number;
  change: number;
  changePercent: number;
  avatarUrl?: string;
}

export interface AuthorsDetailParams {
  extra_period_type?: string;
  extra_period_custom_start?: number;
  extra_period_custom_end?: number;
  mock_state?: string;
  mock_authors?: AuthorDetailItem[];
  mock_total_views?: number;
  mock_total_change?: number;
  mock_total_change_percent?: number;
  mock_date_range?: string;
  mock_admin_url?: string;
}

@ObservedV2
export class AuthorsDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace authors: AuthorDetailItem[] = [];
  @Trace totalViews: number = 0;
  @Trace totalChange: number = 0;
  @Trace totalChangePercent: number = 0;
  @Trace dateRange: string = '';
  @Trace adminUrl: string = '';
  private params: AuthorsDetailParams | undefined;
  private started: boolean = false;

  initialize(params: AuthorsDetailParams | undefined): void {
    this.params = params;
    void this.load();
  }

  async load(): Promise<void> {
    if (this.started && this.state === 'loaded') {
      return;
    }
    this.state = 'loading';
    if (this.params?.mock_state !== undefined) {
      this.authors = this.params.mock_authors ?? [];
      this.totalViews = this.params.mock_total_views ?? 0;
      this.totalChange = this.params.mock_total_change ?? 0;
      this.totalChangePercent = this.params.mock_total_change_percent ?? 0;
      this.dateRange = this.params.mock_date_range ?? '';
      this.adminUrl = this.params.mock_admin_url ?? '';
      this.state = this.params.mock_state;
      this.started = true;
      return;
    }
    if (!AccountSessionStore.isSignedIn()) {
      this.state = 'error';
      return;
    }
    const period = this.params?.extra_period_type ?? 'last_7_days';
    const result = await authorsStatsRepository.load(period);
    const sites = await siteListStore.listSites();
    const selectedId = await AccountSessionStore.getSelectedSiteLocalId();
    const site = sites.find((s) => s.localId === selectedId) ?? sites[0];
    if (site !== undefined) {
      this.adminUrl = `${site.url.replace(/\/$/, '')}/wp-admin/`;
    }
    if (result.authError) {
      this.state = 'auth_error';
      return;
    }
    if (result.networkError) {
      this.state = 'error';
      return;
    }
    const maxViews = result.authors.length > 0 ? result.authors[0].views : 0;
    const authors: AuthorDetailItem[] = [];
    for (let i = 0; i < result.authors.length; i++) {
      const row = result.authors[i];
      const change = row.views - row.previousViews;
      let percent = 0;
      if (row.previousViews > 0) {
        percent = (change / row.previousViews) * 100;
      } else if (row.views > 0) {
        percent = 100;
      }
      const item: AuthorDetailItem = {
        name: row.name,
        views: row.views,
        change,
        changePercent: percent,
        avatarUrl: row.avatar.length > 0 ? row.avatar : undefined
      };
      authors.push(item);
    }
    this.authors = authors;
    this.totalViews = result.summary.totalViews;
    this.totalChange = result.summary.totalChange;
    this.totalChangePercent = result.summary.totalChangePercent;
    this.dateRange = period;
    this.state = this.authors.length === 0 ? 'empty' : 'loaded';
    this.started = true;
    void maxViews;
  }

  barPercent(views: number): number {
    const max = this.authors.length > 0 ? this.authors[0].views : 0;
    return max > 0 ? Math.min(100, Math.max(0, views / max * 100)) : 0;
  }

  changeText(change: number, percent: number): string {
    if (change === 0) {
      return '';
    }
    return `${change > 0 ? '+' : '-'}${Math.abs(percent).toFixed(1)}%`;
  }
}