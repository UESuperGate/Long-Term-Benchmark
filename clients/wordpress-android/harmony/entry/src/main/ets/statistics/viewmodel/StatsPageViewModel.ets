import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { isHttpSuccess, resolveStatsSite } from '../data/StatsSiteContext';
import { formatCompactStatValue } from '../util/StatsFormatter';

@ObservedV2
export class StatsPageViewModel {
  @Trace state: string = 'loading';
  @Trace disabled: boolean = false;
  @Trace views: string = '0';
  @Trace visitors: string = '0';
  @Trace errorMessage: string = '';
  private loaded: boolean = false;

  async start(): Promise<void> {
    if (this.loaded) {
      return;
    }
    await this.reload();
  }

  async reload(): Promise<void> {
    this.state = 'loading';
    const site = await resolveStatsSite();
    if (site === undefined) {
      this.state = 'error';
      this.errorMessage = 'No site selected';
      return;
    }
  try {
      const summary = await wpComRestClient.getV11(`sites/${site.siteId}/stats/`);
      if (!isHttpSuccess(summary.statusCode)) {
        this.state = 'error';
        return;
      }
      const json = JSON.parse(summary.body) as Record<string, Object>;
      const stats = json['stats'] as Record<string, Object> | undefined;
      this.views = formatCompactStatValue(Number(stats?.['views'] ?? 0));
      this.visitors = formatCompactStatValue(Number(stats?.['visitors'] ?? 0));
      this.disabled = false;
      this.loaded = true;
      this.state = 'loaded';
    } catch (_e) {
      this.state = 'error';
    }
  }
}