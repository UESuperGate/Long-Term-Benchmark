import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { isHttpSuccess, resolveStatsSite } from '../data/StatsSiteContext';
import { formatCompactStatValue } from '../util/StatsFormatter';

export interface InsightDetailParams {
  insight_type?: string;
  site_id?: number;
}

export interface InsightMetricRow {
  label: string;
  value: string;
}

@ObservedV2
export class InsightsDetailPageViewModel {
  @Trace state: string = 'loading';
  @Trace title: string = '';
  @Trace rows: InsightMetricRow[] = [];
  @Trace refreshing: boolean = false;
  private insightType: string = 'views_and_visitors';
  private loaded: boolean = false;

  initialize(params?: InsightDetailParams): void {
    this.insightType = params?.insight_type ?? 'views_and_visitors';
    this.title = this.insightType;
    void this.load();
  }

  async refresh(): Promise<void> {
    this.refreshing = true;
    await this.load(true);
    this.refreshing = false;
  }

  async load(force: boolean = false): Promise<void> {
    if (this.loaded && !force) {
      return;
    }
    this.state = 'loading';
    const site = await resolveStatsSite();
    if (site === undefined) {
      this.state = 'error';
      return;
    }
    const today = new Date().toISOString().substring(0, 10);
    try {
      const visitsQuery = {} as Record<string, string>;
      visitsQuery.unit = 'week';
      visitsQuery.quantity = '15';
      visitsQuery.date = today;
      const response = await wpComRestClient.getV11(`sites/${site.siteId}/stats/visits/`, visitsQuery);
      if (!isHttpSuccess(response.statusCode)) {
        this.state = 'error';
        return;
      }
      const json = JSON.parse(response.body) as Record<string, Object>;
      const data = json['data'] as string[][] | undefined;
      const fields = json['fields'] as string[] | undefined;
      this.rows = [];
      if (data !== undefined && fields !== undefined) {
        const viewsIdx = fields.indexOf('views');
        const visitorsIdx = fields.indexOf('visitors');
        for (let i = Math.max(0, data.length - 7); i < data.length; i++) {
          const point = data[i];
          const period = point[0] ?? '';
          const views = viewsIdx >= 0 ? Number(point[viewsIdx] ?? 0) : 0;
          const visitors = visitorsIdx >= 0 ? Number(point[visitorsIdx] ?? 0) : 0;
          this.rows.push({
            label: period,
            value: `${formatCompactStatValue(views)} / ${formatCompactStatValue(visitors)}`
          });
        }
      }
      this.loaded = true;
      this.state = this.rows.length === 0 ? 'empty' : 'loaded';
    } catch (_e) {
      this.state = 'error';
    }
  }

  async retry(): Promise<void> {
    this.loaded = false;
    await this.load(true);
  }
}