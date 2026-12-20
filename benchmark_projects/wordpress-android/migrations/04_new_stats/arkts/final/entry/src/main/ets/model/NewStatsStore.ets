import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { NewStatsEffect, NewStatsInput, NewStatsLeaf } from '../integration/NewStatsPageIntegration';

function record(value: Object | undefined): Record<string, Object> {
  return value === undefined || value === null ? {} : value as Record<string, Object>;
}
function copy(value: Record<string, Object>): Record<string, Object> { return JSON.parse(JSON.stringify(value)) as Record<string, Object>; }
function number(value: Object | undefined): number { return typeof value === 'number' ? value : 0; }
function text(value: Object | undefined): string { return typeof value === 'string' ? value : ''; }
function make(keys: string[], values: Object[]): Record<string, Object> { const result: Record<string, Object> = {}; for (let i = 0; i < keys.length; i++) result[keys[i]] = values[i]; return result; }
function nil(): Object { return JSON.parse('null') as Object; }
function points(value: Object | undefined): Record<string, Object>[] { return Array.isArray(value) ? value as Record<string, Object>[] : []; }
const METRICS: string[] = ['views', 'visitors', 'likes', 'comments', 'posts'];

export class NewStatsStore {
  private state: Record<string, Object> = {};
  private persistence: Record<string, Object> = {};
  private leaf: NewStatsLeaf;
  private prefs: preferences.Preferences;
  private requestGeneration: number = 0;

  private constructor(prefs: preferences.Preferences, input: NewStatsInput) { this.prefs = prefs; this.leaf = input.leaf; }
  static async create(context: common.UIAbilityContext, input: NewStatsInput, initialize: boolean): Promise<NewStatsStore> {
    const prefs = await preferences.getPreferences(context, 'wordpress_new_stats');
    const store = new NewStatsStore(prefs, input);
    if (initialize) {
      await prefs.clear();
      store.state = copy(input.state); store.persistence = copy(input.persistence);
      if (store.state['periodFetchCount'] === undefined) store.state['periodFetchCount'] = 1;
      if (store.state['loadedPeriodData'] === undefined) store.state['loadedPeriodData'] = input.leaf.cachedData();
      const committed = store.state['committedPeriod'] ?? store.state['period'];
      if (committed !== undefined) {
        store.state['committedPeriod'] = committed;
        if (store.state['effectivePeriod'] === undefined) store.state['effectivePeriod'] = committed;
      }
      await store.persist();
    } else {
      store.state = JSON.parse(await prefs.get('state', '{}') as string) as Record<string, Object>;
      store.persistence = JSON.parse(await prefs.get('persistence', '{}') as string) as Record<string, Object>;
    }
    return store;
  }
  currentState(): Record<string, Object> { return copy(this.state); }
  currentPersistence(): Record<string, Object> { return copy(this.persistence); }
  private async persist(): Promise<void> {
    await this.prefs.put('state', JSON.stringify(this.state));
    await this.prefs.put('persistence', JSON.stringify(this.persistence)); await this.prefs.flush();
  }
  private async emit(effect: NewStatsEffect): Promise<void> { await this.leaf.emit(effect); }
  private currentPoints(): Record<string, Object>[] {
    return points(this.state['currentPoints'] ?? this.state['points'] ?? record(this.state['loadedPeriodData'])['points']);
  }
  private previousPoints(): Record<string, Object>[] {
    return points(this.state['previousPoints'] ?? record(this.state['loadedPeriodData'])['previousPoints']);
  }
  private totals(rows: Record<string, Object>[]): Record<string, Object> {
    const totals: Record<string, Object> = {};
    for (const metric of METRICS) totals[metric] = rows.reduce((sum: number, row: Record<string, Object>) => sum + number(row[metric]), 0);
    return totals;
  }
  private header(current: Record<string, Object>, previous: Record<string, Object>): void {
    const metric = text(this.state['selectedMetric']) || 'views';
    const now = number(current[metric]); const before = number(previous[metric]);
    this.state['chartHeader'] = make(['current', 'previous', 'difference'], [now, before, now - before]);
    const values: Record<string, Object> = {};
    for (const key of METRICS) values[key] = number(current[key]);
    this.state['bottomValues'] = values;
  }
  private hourly(): boolean { return ['today', 'yesterday'].includes(text(this.state['period'])); }
  async invoke(name: string, event: Record<string, Object>): Promise<void> {
    if (name === 'loadPeriodData') {
      this.state['loadedPeriodData'] = this.leaf.cachedData();
    } else if (name === 'selectMetric') {
      const metric = text(event['metric']);
      const displayed = text(this.state['displayedMetric'] ?? this.state['selectedMetric']);
      if (metric !== displayed) {
        this.state['selectedMetric'] = metric; this.state['persistedMetric'] = metric;
        this.persistence['selectedMetric'] = metric;
        await this.emit({ name: 'saveSiteStatsConfiguration', siteId: number(this.state['siteId']), selectedMetric: metric });
        const hourlyMetrics = this.state['hourlySeriesMetrics'] as string[] | undefined;
        if (this.hourly() && !(hourlyMetrics ?? ['views']).includes(metric)) this.state['chartState'] = 'unavailable';
        else {
          const data = record(this.state['loadedPeriodData']);
          this.state['chartTotal'] = number(record(data['totals'])[metric]);
          this.state['chartPointValues'] = points(data['points']).map((point: Record<string, Object>) => number(point[metric]));
          await this.emit({ name: 'replotFromLoadedPeriodData' });
        }
      }
    } else if (name === 'selectPeriod') {
      const period = text(event['period']);
      this.state['period'] = period; this.state['selectedPeriod'] = period; this.state['committedPeriod'] = period;
      this.state['persistedOrigin'] = period; this.persistence['origin'] = period;
      const metric = text(this.state['persistedMetric'] ?? this.state['selectedMetric']);
      if (metric.length > 0) {
        this.state['selectedMetric'] = metric; this.state['chartState'] = 'loaded';
        await this.emit({ name: 'fetchStatsForPeriod', period: period });
        await this.leaf.fetch('period', make(['period'], [period]));
        await this.emit({ name: 'replotMetric', metric: metric });
      }
    } else if (name === 'tapChartBucket') {
      const index = number(event['index']); const selected = record(this.state['selectedBar']);
      const committed = this.state['committedPeriod'] ?? this.state['period'];
      if (selected['index'] === index) {
        this.state['selectedBar'] = nil(); this.state['effectivePeriod'] = committed;
        this.header(this.totals(this.currentPoints()), this.totals(this.previousPoints()));
        await this.emit({ name: 'restoreWholePeriodHeader' });
        await this.emit({ name: 'publishEffectivePeriod', period: committed });
      } else {
        const row = this.currentPoints()[index];
        if (row !== undefined && row['isUpcoming'] !== true) {
          const date = text(row['period']); const range = make(['start', 'end'], [date, date]);
          this.state['effectivePeriod'] = make(['type', 'start', 'end'], ['custom', date, date]);
          this.state['selectedBar'] = make(['index', 'canDrillDown'], [index, true]);
          this.header(row, this.previousPoints()[index] ?? {});
          this.state['surfaces'] = make(['viewsChartPeriod', 'topRangeAndOtherCardsPeriod'], [committed, range]);
          await this.emit({ name: 'publishEffectivePeriod', period: range });
        }
      }
    } else if (name === 'drillIntoSelectedBucket') {
      const selected = record(this.state['selectedBar']); const period = record(this.state['effectivePeriod']);
      if (selected['canDrillDown'] === true && period['type'] === 'custom') {
        this.state['committedPeriod'] = copy(period); this.state['selectedBar'] = nil();
        this.state['isLoadingNewPeriodAfterCompletion'] = true;
        this.persistence['period'] = copy(period); this.persistence['origin'] = 'custom';
        await this.emit({ name: 'saveSiteStatsConfiguration', selectedPeriodType: 'custom', customStart: text(period['start']), customEnd: text(period['end']), originPeriodType: 'custom' });
        await this.emit({ name: 'fetchStatsForPeriod', period: make(['start', 'end'], [period['start'], period['end']]) });
        await this.leaf.fetch('period', period);
        this.state['isLoadingNewPeriodAfterCompletion'] = false;
        await this.emit({ name: 'propagatePeriodToVisibleCards' });
      }
    } else if (name === 'navigateBackward') {
      const date = new Date(text(this.state['clockDate']) + 'T00:00:00Z');
      const start = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth() - 1, 1));
      const end = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), 0));
      const period = make(['type', 'start', 'end'], ['custom', start.toISOString().slice(0, 10), end.toISOString().slice(0, 10)]);
      this.state['persistedPeriod'] = period; this.persistence['period'] = period;
      this.persistence['origin'] = this.state['persistedOrigin'];
    } else if (name === 'navigateForwardAfterRestore') {
      const period = record(this.persistence['period'] ?? this.state['persistedPeriod']);
      const origin = text(this.persistence['origin'] ?? this.state['persistedOrigin']);
      this.state['restoredPeriod'] = copy(period); this.state['restoredOrigin'] = origin;
      await this.emit({ name: 'readPersistedStatsConfiguration', siteId: number(this.state['siteId']) });
      await this.emit({ name: 'resolveNextPeriod', period: make(['start', 'end'], [period['start'], period['end']]), origin: origin });
      const end = new Date(text(period['end']) + 'T00:00:00Z');
      const clock = new Date(text(this.state['clockDate']) + 'T00:00:00Z');
      const nextEnd = new Date(Date.UTC(end.getUTCFullYear(), end.getUTCMonth() + 2, 0));
      const atPresent = nextEnd.getTime() >= clock.getTime();
      const next: Object = atPresent ? origin : make(['type', 'start', 'end'], ['custom', new Date(end.getTime() + 86400000).toISOString().slice(0, 10), nextEnd.toISOString().slice(0, 10)]);
      this.state['selectedPeriodAfterNavigation'] = next; this.state['canNavigateForwardAfterNavigation'] = !atPresent;
      this.persistence['period'] = next;
      await this.emit({ name: 'persistPeriodAndOrigin', period: next, origin: origin });
    } else if (name === 'revisitStatsSurface') {
      this.state['needsRevalidation'] = true;
    } else if (name === 'backgroundRevalidationFailure') {
      try { await this.leaf.fetch('backgroundFailure', {}); } catch (_error) { this.state['needsRevalidation'] = true; }
    } else if (name === 'retryBackgroundRevalidation') {
      await this.emit({ name: 'fetchStatsForPeriod', forceRefresh: true, count: 1 });
      try {
        const result = await this.leaf.fetch('revalidate', {});
        this.state['chartState'] = 'loaded'; this.state['views'] = result['views'];
        this.state['loadingPlaceholderVisible'] = false; this.state['needsRevalidation'] = false;
        await this.emit({ name: 'replaceCachedResult', views: number(result['views']) });
      } catch (_error) { this.state['needsRevalidation'] = true; }
    } else if (name === 'pullToRefresh') {
      const oldGeneration = this.requestGeneration; this.requestGeneration++;
      const older = this.leaf.fetch('older', {}).then((result: Record<string, Object>) => {
        if (this.requestGeneration === oldGeneration) this.state['visibleViews'] = result['views'];
      });
      await this.emit({ name: 'invalidateCachedStatsBeforeRefresh' });
      const result = await this.leaf.fetch('refresh', {});
      await this.emit({ name: 'fetchStatsForPeriod', forceRefresh: true, result: result });
      this.state['visibleViews'] = result['views']; this.state['cachedViewsForNextVisit'] = result['views'];
      await this.emit({ name: 'storeRefreshResult', views: number(result['views']) });
      await older; this.state['refreshingAfterCompletion'] = false;
    } else if (name === 'retryLoad') {
      const count = number(this.state['periodFetchCount']) + 1; this.state['periodFetchCount'] = count;
      await this.emit({ name: 'fetchStatsForPeriod', period: this.state['period'], count: count });
      const result = await this.leaf.fetch('retry', {});
      this.state['chartState'] = 'loaded'; this.state['bottomStatsState'] = 'loaded';
      this.state['views'] = result['views']; this.state['previousViews'] = result['previousViews'];
    } else if (name === 'selectLocationType') {
      const type = text(event['locationType']); this.state['selectedLocationType'] = type;
      if (type === 'regions') {
        await this.emit({ name: 'fetchRegionViews', siteId: number(this.state['siteId']) });
        const response = await this.leaf.fetch('regions', {}); const status = number(response['httpStatus']);
        const body = JSON.parse(text(response['body']) || '{}') as Record<string, Object>;
        const code = text(body['error']);
        const planGate = status === 403 && code === 'unauthorized' && this.state['userCanViewStats'] === true;
        const classification = planGate ? 'plan_gated' : ((status === 401 || status === 403) ? 'auth_error' : 'error');
        this.state['regions'] = make(['type', 'isPlanGated', 'isAuthError', 'primaryAction', 'ordinaryRetryVisible'], [classification, planGate, classification === 'auth_error', planGate ? 'explore_plans' : 'retry', !planGate]);
        this.state['countriesStatePreserved'] = this.state['countriesState'];
        await this.emit({ name: 'classifyStatsError', errorCode: code, classification: classification });
        if (planGate) await this.emit({ name: 'exposeExplorePlansAction', destination: text(this.state['planActionDestination']) });
      }
    }
    await this.persist();
  }
}
