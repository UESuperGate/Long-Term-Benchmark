import { statsRemoteRepository } from '../repository/StatsRemoteRepository';
import { formatCompactStatValue } from '../util/StatsFormatter';

export interface LocationRow {
  name: string;
  code: string;
  views: number;
  viewsText: string;
  barPercent: number;
}

export interface LocationsDetailParams {
  state?: string;
  rows?: LocationRow[];
  totalViews?: number;
  dateLabel?: string;
}

@ObservedV2
export class LocationsDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace rows: LocationRow[] = [];
  @Trace totalViews: number = 0;
  @Trace totalViewsText: string = '';
  @Trace dateLabel: string = '';
  private loaded: boolean = false;

  initialize(params?: LocationsDetailParams): void {
    if (params?.rows !== undefined && params?.state !== undefined) {
      this.state = params.state;
      this.rows = params.rows;
      this.totalViews = params.totalViews ?? 0;
      this.totalViewsText = formatCompactStatValue(this.totalViews);
      this.dateLabel = params.dateLabel ?? '';
      this.loaded = true;
      return;
    }
    void this.load();
  }

  async load(force: boolean = false): Promise<void> {
    if (this.loaded && !force) {
      return;
    }
    this.state = 'loading';
    const today = new Date().toISOString().substring(0, 10);
    const result = await statsRemoteRepository.fetchCountryViews('week', 100, today);
    if (!result.ok) {
      this.state = 'error';
      return;
    }
    const maxViews = result.countries.length > 0 ? result.countries[0].views : 0;
    const rows: LocationRow[] = [];
    for (let i = 0; i < result.countries.length; i++) {
      const c = result.countries[i];
      const row: LocationRow = {
        name: c.name,
        code: c.code,
        views: c.views,
        viewsText: formatCompactStatValue(c.views),
        barPercent: maxViews > 0 ? Math.round((c.views / maxViews) * 100) : 0
      };
      rows.push(row);
    }
    this.rows = rows;
    this.totalViews = result.totalViews;
    this.totalViewsText = formatCompactStatValue(result.totalViews);
    this.dateLabel = today;
    this.loaded = true;
    this.state = this.rows.length === 0 ? 'empty' : 'loaded';
  }

  async retry(): Promise<void> {
    this.loaded = false;
    await this.load(true);
  }
}