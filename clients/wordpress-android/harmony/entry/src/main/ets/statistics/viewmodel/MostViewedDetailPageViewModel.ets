import { statsRemoteRepository, TopPostRow } from '../repository/StatsRemoteRepository';
import { formatCompactStatValue } from '../util/StatsFormatter';
import { resolveStatsSite } from '../data/StatsSiteContext';

export interface MostViewedRow {
  rank: number;
  title: string;
  viewsText: string;
  barPercent: number;
  postId: number;
  href: string;
  type: string;
}

export interface MostViewedParams {
  stats_type?: string;
  endpoint?: string;
  state?: string;
  rows?: MostViewedRow[];
  totalViews?: number;
  dateLabel?: string;
  title?: string;
}

@ObservedV2
export class MostViewedDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace rows: MostViewedRow[] = [];
  @Trace totalViews: number = 0;
  @Trace totalViewsText: string = '';
  @Trace dateLabel: string = '';
  @Trace screenTitle: string = '';
  @Trace adminUrl: string = '';
  private params: MostViewedParams | undefined;
  private selfFetch: boolean = true;
  private loaded: boolean = false;

  initialize(params?: MostViewedParams): void {
    this.params = params;
    if (params?.rows !== undefined && params.state !== undefined) {
      this.selfFetch = false;
      this.state = params.state;
      this.rows = params.rows;
      this.totalViews = params.totalViews ?? 0;
      this.totalViewsText = formatCompactStatValue(this.totalViews);
      this.dateLabel = params.dateLabel ?? '';
      this.screenTitle = params.title ?? '';
      this.loaded = true;
      return;
    }
    void this.prepareAndLoad();
  }

  private async prepareAndLoad(): Promise<void> {
    const site = await resolveStatsSite();
    if (site !== undefined) {
      this.adminUrl = `${site.siteUrl.replace(/\/$/, '')}/wp-admin/`;
    }
    await this.load();
  }

  async load(force: boolean = false): Promise<void> {
    if (!this.selfFetch) {
      return;
    }
    if (this.loaded && !force) {
      return;
    }
    this.state = 'loading';
    const today = new Date().toISOString().substring(0, 10);
    const endpoint = this.params?.endpoint ?? 'top-posts';
    const result = await statsRemoteRepository.fetchTopPosts(endpoint, 'week', 100, today);
    if (!result.ok) {
      this.state = result.error === 'auth' ? 'auth_error' : 'error';
      return;
    }
    const maxViews = result.rows.length > 0 ? result.rows[0].views : 0;
    const mapped: MostViewedRow[] = [];
    for (let index = 0; index < result.rows.length; index++) {
      const row = result.rows[index];
      const display: MostViewedRow = {
        rank: index + 1,
        title: row.title,
        viewsText: formatCompactStatValue(row.views),
        barPercent: maxViews > 0 ? Math.round((row.views / maxViews) * 100) : 0,
        postId: row.id,
        href: row.href,
        type: row.type
      };
      mapped.push(display);
    }
    this.rows = mapped;
    this.totalViews = result.totalViews;
    this.totalViewsText = formatCompactStatValue(result.totalViews);
    this.dateLabel = result.dateLabel;
    this.screenTitle = 'Posts and Pages';
    this.loaded = true;
    this.state = 'loaded';
  }

  async retry(): Promise<void> {
    this.loaded = false;
    await this.load(true);
  }
}