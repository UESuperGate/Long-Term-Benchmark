import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { isHttpSuccess, resolveStatsSite } from '../data/StatsSiteContext';

function dayStatsQuery(date: string): Record<string, string> {
  const query = {} as Record<string, string>;
  query.unit = 'day';
  query.quantity = '1';
  query.date = date;
  return query;
}

@ObservedV2
export class NewStatsPageViewModel {
  @Trace tabIndex: number = 0;
  @Trace state: string = 'loading';
  @Trace periodTitle: string = '';
  @Trace trafficSummary: string = '';
  @Trace subscribersSummary: string = '';

  async start(): Promise<void> {
    this.state = 'loading';
    const site = await resolveStatsSite();
    if (site === undefined) {
      this.state = 'error';
      return;
    }
    const today = new Date().toISOString().substring(0, 10);
    this.periodTitle = today;
    try {
      const visitsQuery = dayStatsQuery(today);
      const visits = await wpComRestClient.getV11(`sites/${site.siteId}/stats/visits/`, visitsQuery);
      const subsQuery = dayStatsQuery(today);
      const subs = await wpComRestClient.getV11(`sites/${site.siteId}/stats/subscribers/`, subsQuery);
      if (isHttpSuccess(visits.statusCode)) {
        const v = JSON.parse(visits.body) as Record<string, Object>;
        const data = v['data'] as string[][] | undefined;
        const fields = v['fields'] as string[] | undefined;
        const viewsIdx = fields?.indexOf('views') ?? -1;
        if (data !== undefined && data.length > 0 && viewsIdx >= 0) {
          this.trafficSummary = data[data.length - 1][viewsIdx] ?? '0';
        }
      }
      if (isHttpSuccess(subs.statusCode)) {
        const s = JSON.parse(subs.body) as Record<string, Object>;
        const data = s['data'] as string[][] | undefined;
        const fields = s['fields'] as string[] | undefined;
        const subsIdx = fields?.indexOf('subscribers') ?? -1;
        if (data !== undefined && data.length > 0 && subsIdx >= 0) {
          this.subscribersSummary = data[data.length - 1][subsIdx] ?? '0';
        }
      }
      this.state = 'loaded';
    } catch (_e) {
      this.state = 'error';
    }
  }
}