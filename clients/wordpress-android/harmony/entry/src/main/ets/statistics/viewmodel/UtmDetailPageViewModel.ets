import { statsRemoteRepository, UtmDetailRow } from '../repository/StatsRemoteRepository';
import { formatCompactStatValue } from '../util/StatsFormatter';

export interface UtmPostDisplayRow {
  title: string;
  views: number;
  viewsText: string;
}

export interface UtmDisplayRow {
  name: string;
  views: number;
  viewsText: string;
  barPercent: number;
  posts: UtmPostDisplayRow[];
  expanded: boolean;
}

interface UtmDateQuery {
  date: string;
  days: number;
}

export interface UtmDetailParams {
  extra_category_name?: string;
  extra_period_type?: string;
  extra_custom_start_date?: number;
  extra_custom_end_date?: number;
  state?: string;
  totalViews?: number;
  dateRange?: string;
  items?: UtmDisplayRow[];
}

@ObservedV2
export class UtmDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace totalViews: number = 0;
  @Trace totalViewsText: string = '';
  @Trace dateRange: string = '';
  @Trace items: UtmDisplayRow[] = [];
  @Trace errorMessage: string = '';
  @Trace adminUrl: string = '';
  private params: UtmDetailParams | undefined;
  private loaded: boolean = false;
  private loading: boolean = false;

  initialize(params?: UtmDetailParams): void {
    this.params = params;
    if (params?.state !== undefined && params.items !== undefined) {
      this.state = params.state;
      this.totalViews = params.totalViews ?? 0;
      this.totalViewsText = formatCompactStatValue(this.totalViews);
      this.dateRange = params.dateRange ?? '';
      this.items = params.items;
      this.loaded = true;
      return;
    }
    void this.load();
  }

  toggle(index: number): void {
    const row = this.items[index];
    if (row.posts.length === 0) {
      return;
    }
    const next: UtmDisplayRow[] = [];
    for (let i = 0; i < this.items.length; i++) {
      const item = this.items[i];
      next.push({
        name: item.name,
        views: item.views,
        viewsText: item.viewsText,
        barPercent: item.barPercent,
        expanded: i === index ? !item.expanded : item.expanded,
        posts: item.posts
      });
    }
    this.items = next;
  }

  private resolveKeys(): string {
    const cat = this.params?.extra_category_name ?? 'SOURCE_MEDIUM';
    if (cat === 'SOURCE') {
      return 'utm_source';
    }
    if (cat === 'MEDIUM') {
      return 'utm_medium';
    }
    if (cat === 'CAMPAIGN') {
      return 'utm_campaign';
    }
    if (cat === 'SOURCE_MEDIUM_CAMPAIGN') {
      return 'utm_source,utm_medium,utm_campaign';
    }
    return 'utm_source,utm_medium';
  }

  private resolveDateQuery(): UtmDateQuery {
    const today = new Date();
    const date = today.toISOString().substring(0, 10);
    const query: UtmDateQuery = { date, days: 7 };
    return query;
  }

  async load(force: boolean = false): Promise<void> {
    if (this.loading) {
      return;
    }
    if (this.loaded && !force) {
      return;
    }
    this.loading = true;
    this.state = 'loading';
    const dateQuery = this.resolveDateQuery();
    const result = await statsRemoteRepository.fetchUtm(this.resolveKeys(), dateQuery.date, dateQuery.days);
    this.loading = false;
    if (!result.ok || result.payload === undefined) {
      if (result.error === 'no_site') {
        this.errorMessage = 'No site selected';
      } else if (result.error === 'auth') {
        this.errorMessage = '';
        this.state = 'auth_error';
        return;
      } else {
        this.errorMessage = result.error === 'unexpected' ? 'An unexpected error occurred' : '';
      }
      this.state = 'error';
      return;
    }
    const maxViews = result.payload.items.length > 0 ? result.payload.items[0].views : 0;
    this.totalViews = result.payload.totalViews;
    this.totalViewsText = formatCompactStatValue(result.payload.totalViews);
    this.dateRange = result.payload.dateRange;
    const displayRows: UtmDisplayRow[] = [];
    for (let i = 0; i < result.payload.items.length; i++) {
      const row = result.payload.items[i];
      const postRows: UtmPostDisplayRow[] = [];
      for (let p = 0; p < row.posts.length; p++) {
        const post = row.posts[p];
        const postDisplay: UtmPostDisplayRow = {
          title: post.title,
          views: post.views,
          viewsText: formatCompactStatValue(post.views)
        };
        postRows.push(postDisplay);
      }
      const display: UtmDisplayRow = {
        name: row.name,
        views: row.views,
        viewsText: formatCompactStatValue(row.views),
        barPercent: maxViews > 0 ? Math.round((row.views / maxViews) * 100) : 0,
        expanded: false,
        posts: postRows
      };
      displayRows.push(display);
    }
    this.items = displayRows;
    this.loaded = true;
    this.state = this.items.length === 0 ? 'empty' : 'loaded';
  }

  async retry(): Promise<void> {
    this.loaded = false;
    await this.load(true);
  }
}