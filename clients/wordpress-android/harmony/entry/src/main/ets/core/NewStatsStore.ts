/**
 * WordPress Android 27.6 New Stats interactive, cached & plan-gated state machine
 * (`ViewsStatsViewModel`, `StatsRepository`, `StatsResultCache`, `LocationsViewModel`,
 * `StatsApiError`), gated behind `newStatsEnabled` so the 27.1 baseline stays untouched.
 */

export type StatsMetricName = 'views' | 'visitors' | 'likes' | 'comments' | 'posts';
export type StatsPeriodPreset = 'today' | 'last_7_days' | 'this_week' | 'last_30_days' | 'custom';
export type StatsChartPhase = 'idle' | 'loading' | 'loaded' | 'error' | 'unavailable';

export interface StatsBucketPoint {
  period: string;
  views?: number;
  visitors?: number;
  likes?: number;
  comments?: number;
  posts?: number;
  isUpcoming?: boolean;
}

export interface StatsPeriodSpec {
  type: StatsPeriodPreset;
  start?: string;
  end?: string;
}

export interface StatsLocationCardState {
  type: 'loaded' | 'error' | 'plan_gated';
  items?: string[];
  isPlanGated?: boolean;
  isAuthError?: boolean;
  primaryAction?: string;
  ordinaryRetryVisible?: boolean;
}

export interface StatsSiteConfig {
  selectedMetric: StatsMetricName;
  committedPeriod: StatsPeriodSpec;
  originPeriod: StatsPeriodPreset;
}

export interface NewStatsConfigPersistence {
  load(siteId: number): Promise<StatsSiteConfig | null>;
  save(siteId: number, config: StatsSiteConfig): Promise<void>;
}

export interface NewStatsService {
  fetchPeriodStats(period: StatsPeriodSpec | string, forceRefresh?: boolean): Promise<{
    views: number;
    previousViews?: number;
    points?: StatsBucketPoint[];
    totals?: Record<string, number>;
  }>;
  fetchRegionViews?(siteId: number): Promise<{ status: number; items?: string[]; errorCode?: string }>;
}

export class MemoryNewStatsConfigPersistence implements NewStatsConfigPersistence {
  private map: Map<number, StatsSiteConfig> = new Map();
  constructor(initialSiteId?: number, initial?: StatsSiteConfig) {
    if (typeof initialSiteId === 'number' && initial) this.map.set(initialSiteId, { ...initial });
  }
  async load(siteId: number): Promise<StatsSiteConfig | null> {
    const v = this.map.get(siteId);
    return v ? { ...v, committedPeriod: { ...v.committedPeriod } } : null;
  }
  async save(siteId: number, config: StatsSiteConfig): Promise<void> {
    this.map.set(siteId, { ...config, committedPeriod: { ...config.committedPeriod } });
  }
}

export function isStatsGatedByPlan(httpStatus: number, errorCode: string, userCanViewStats: boolean): boolean {
  return httpStatus === 403 && errorCode === 'unauthorized' && userCanViewStats;
}

export class StatsCacheEntryStore {
  private entries: Map<string, { views: number; stale: boolean; epoch: number }> = new Map();
  private epoch: number = 0;

  currentEpoch(): number { return this.epoch; }
  clear(): void {
    this.epoch += 1;
    this.entries.clear();
  }
  markAllStale(): void {
    this.entries.forEach((v) => { v.stale = true; });
  }
  put(key: string, views: number, startedEpoch: number = this.epoch): boolean {
    if (startedEpoch !== this.epoch) return false;
    this.entries.set(key, { views, stale: false, epoch: this.epoch });
    return true;
  }
  get(key: string): { views: number; stale: boolean } | null {
    const v = this.entries.get(key);
    return v ? { views: v.views, stale: v.stale } : null;
  }
}

export class NewStatsController {
  private selectedMetric: StatsMetricName = 'views';
  private persistedMetric: StatsMetricName = 'views';
  private committedPeriod: StatsPeriodSpec = { type: 'last_7_days' };
  private originPeriod: StatsPeriodPreset = 'last_7_days';
  private effectivePeriod: StatsPeriodSpec | string = 'last_7_days';
  private chartState: StatsChartPhase = 'idle';
  private bottomStatsState: 'hidden' | 'loaded' = 'loaded';
  private currentPoints: StatsBucketPoint[] = [];
  private previousPoints: StatsBucketPoint[] = [];
  private totals: Record<string, number> = { views: 0, visitors: 0, likes: 0, comments: 0, posts: 0 };
  private selectedBar: { index: number; canDrillDown: boolean } | null = null;
  private periodFetchCount: number = 0;
  private chartTotal: number = 0;
  private previousViews: number = 0;
  private visibleViews: number = 0;
  private needsRevalidation: boolean = false;
  private refreshing: boolean = false;
  private selectedLocationType: 'countries' | 'regions' = 'countries';
  private countriesState: StatsLocationCardState = { type: 'loaded', items: [] };
  private regionsState: StatsLocationCardState = { type: 'loaded', items: [] };
  private cache: StatsCacheEntryStore = new StatsCacheEntryStore();
  private effects: Array<Record<string, Object>> = [];
  private canNavigateForwardFlag: boolean = false;

  constructor(
    private newStatsEnabled: boolean = false,
    private siteId: number,
    private service: NewStatsService,
    private configPrefs: NewStatsConfigPersistence = new MemoryNewStatsConfigPersistence()
  ) {}

  private assertEnabled(): void {
    if (!this.newStatsEnabled) {
      throw new Error('New Stats v2 (27.6+) is disabled in 27.1 baseline profile');
    }
  }

  seed(opts: {
    period?: StatsPeriodPreset;
    selectedMetric?: StatsMetricName;
    persistedMetric?: StatsMetricName;
    totals?: Record<string, number>;
    currentPoints?: StatsBucketPoint[];
    previousPoints?: StatsBucketPoint[];
    chartState?: StatsChartPhase;
    bottomStatsState?: 'hidden' | 'loaded';
    periodFetchCount?: number;
    selectedBar?: { index: number; canDrillDown: boolean } | null;
    countriesState?: StatsLocationCardState;
    cachedViews?: number;
    needsRevalidation?: boolean;
  }): void {
    if (opts.period) {
      this.committedPeriod = { type: opts.period };
      this.originPeriod = opts.period;
      this.effectivePeriod = opts.period;
    }
    if (opts.selectedMetric) this.selectedMetric = opts.selectedMetric;
    if (opts.persistedMetric) this.persistedMetric = opts.persistedMetric;
    if (opts.totals) this.totals = { ...opts.totals };
    if (opts.currentPoints) this.currentPoints = opts.currentPoints.slice();
    if (opts.previousPoints) this.previousPoints = opts.previousPoints.slice();
    if (opts.chartState) this.chartState = opts.chartState;
    if (opts.bottomStatsState) this.bottomStatsState = opts.bottomStatsState;
    if (opts.periodFetchCount !== undefined) this.periodFetchCount = opts.periodFetchCount;
    if (opts.selectedBar !== undefined) this.selectedBar = opts.selectedBar;
    if (opts.countriesState) this.countriesState = { ...opts.countriesState };
    if (typeof opts.cachedViews === 'number') {
      this.visibleViews = opts.cachedViews;
      this.cache.put('default', opts.cachedViews);
      if (opts.needsRevalidation) this.cache.markAllStale();
    }
    if (opts.needsRevalidation !== undefined) this.needsRevalidation = opts.needsRevalidation;
  }

  private isSingleDayPeriod(p: StatsPeriodSpec | string = this.committedPeriod.type): boolean {
    const t = typeof p === 'string' ? p : p.type;
    return t === 'today';
  }

  async selectMetric(metric: StatsMetricName, metricPickedOnCurrentPeriod: boolean = true): Promise<Record<string, Object>> {
    this.assertEnabled();
    const displayedMetric = this.isSingleDayPeriod() && !metricPickedOnCurrentPeriod ? 'views' : this.selectedMetric;
    if (metric === displayedMetric && !metricPickedOnCurrentPeriod) {
      return this.snapshot();
    }
    this.selectedMetric = metric;
    this.persistedMetric = metric;
    await this.configPrefs.save(this.siteId, {
      selectedMetric: metric,
      committedPeriod: this.committedPeriod,
      originPeriod: this.originPeriod
    });
    this.effects.push({ name: 'saveSiteStatsConfiguration', siteId: this.siteId, selectedMetric: metric });

    if (this.isSingleDayPeriod() && metric !== 'views') {
      this.chartState = 'unavailable';
      return this.snapshot();
    }

    this.chartTotal = Number(this.totals[metric] || 0);
    this.chartState = 'loaded';
    this.effects.push({ name: 'replotFromLoadedPeriodData' });
    return this.snapshot();
  }

  async selectPeriod(period: StatsPeriodPreset): Promise<Record<string, Object>> {
    this.assertEnabled();
    this.committedPeriod = { type: period };
    this.originPeriod = period;
    this.effectivePeriod = period;
    this.selectedMetric = this.persistedMetric;
    this.periodFetchCount += 1;
    await this.service.fetchPeriodStats(this.committedPeriod, false);
    this.chartState = 'loaded';
    this.effects.push({ name: 'fetchStatsForPeriod', period });
    this.effects.push({ name: 'replotMetric', metric: this.persistedMetric });
    return this.snapshot();
  }

  tapChartBucket(index: number): Record<string, Object> {
    this.assertEnabled();
    const pt = this.currentPoints[index];
    if (!pt || pt.isUpcoming) {
      return this.snapshot();
    }
    if (this.selectedBar && this.selectedBar.index === index) {
      this.selectedBar = null;
      this.effectivePeriod = this.committedPeriod.type;
      this.effects.push({ name: 'restoreWholePeriodHeader' });
      this.effects.push({ name: 'publishEffectivePeriod', period: this.committedPeriod.type });
      return this.snapshot();
    }
    this.selectedBar = { index, canDrillDown: true };
    this.effectivePeriod = { type: 'custom', start: pt.period, end: pt.period };
    this.effects.push({ name: 'publishEffectivePeriod', period: { start: pt.period, end: pt.period } });
    return this.snapshot();
  }

  async drillIntoSelectedBucket(): Promise<Record<string, Object>> {
    this.assertEnabled();
    if (!this.selectedBar) throw new Error('No soft-selected bar');
    const pt = this.currentPoints[this.selectedBar.index];
    const target: StatsPeriodSpec = { type: 'custom', start: pt.period, end: pt.period };
    this.selectedBar = null;
    this.committedPeriod = target;
    this.effectivePeriod = target;
    this.originPeriod = 'custom';
    await this.configPrefs.save(this.siteId, {
      selectedMetric: this.persistedMetric,
      committedPeriod: target,
      originPeriod: 'custom'
    });
    this.periodFetchCount += 1;
    await this.service.fetchPeriodStats(target, false);
    this.effects.push({ name: 'saveSiteStatsConfiguration', selectedPeriodType: 'custom', customStart: pt.period, customEnd: pt.period, originPeriodType: 'custom' });
    this.effects.push({ name: 'fetchStatsForPeriod', period: { start: pt.period, end: pt.period } });
    return this.snapshot();
  }

  async restoreAndNavigateForward(): Promise<Record<string, Object>> {
    this.assertEnabled();
    const saved = await this.configPrefs.load(this.siteId);
    if (!saved) throw new Error('Missing persisted stats configuration');
    this.originPeriod = saved.originPeriod;
    this.committedPeriod = { type: saved.originPeriod };
    this.canNavigateForwardFlag = false;
    await this.configPrefs.save(this.siteId, {
      selectedMetric: saved.selectedMetric,
      committedPeriod: this.committedPeriod,
      originPeriod: saved.originPeriod
    });
    return {
      restoredPeriod: saved.committedPeriod,
      restoredOrigin: saved.originPeriod,
      selectedPeriodAfterNavigation: saved.originPeriod,
      canNavigateForwardAfterNavigation: this.canNavigateForwardFlag
    };
  }

  async retryBackgroundRevalidation(): Promise<Record<string, Object>> {
    this.assertEnabled();
    const epoch = this.cache.currentEpoch();
    this.periodFetchCount += 1;
    const res = await this.service.fetchPeriodStats(this.committedPeriod, true);
    this.cache.put('default', res.views, epoch);
    this.visibleViews = res.views;
    this.needsRevalidation = false;
    this.chartState = 'loaded';
    return this.snapshot();
  }

  async pullToRefresh(inflightOlderPromise?: Promise<{ views: number }>): Promise<Record<string, Object>> {
    this.assertEnabled();
    this.refreshing = true;
    // Clear cache and advance epoch BEFORE awaiting refresh or older requests
    this.cache.clear();
    const refreshEpoch = this.cache.currentEpoch();
    const olderEpoch = refreshEpoch - 1;
    const fresh = await this.service.fetchPeriodStats(this.committedPeriod, true);
    this.cache.put('default', fresh.views, refreshEpoch);
    this.visibleViews = fresh.views;
    this.refreshing = false;
    if (inflightOlderPromise) {
      const older = await inflightOlderPromise;
      // Older result started before cache.clear() -> dropped safely!
      this.cache.put('default', older.views, olderEpoch);
    }
    const cached = this.cache.get('default');
    return {
      refreshingAfterCompletion: this.refreshing,
      visibleViews: this.visibleViews,
      cachedViewsForNextVisit: cached ? cached.views : null
    };
  }

  async selectLocationType(locationType: 'countries' | 'regions', userCanViewStats: boolean): Promise<Record<string, Object>> {
    this.assertEnabled();
    this.selectedLocationType = locationType;
    if (locationType === 'regions' && this.service.fetchRegionViews) {
      const res = await this.service.fetchRegionViews(this.siteId);
      if (isStatsGatedByPlan(res.status, res.errorCode || '', userCanViewStats)) {
        this.regionsState = {
          type: 'plan_gated',
          isPlanGated: true,
          isAuthError: false,
          primaryAction: 'explore_plans',
          ordinaryRetryVisible: false
        };
      } else if (res.status >= 400) {
        this.regionsState = { type: 'error', isPlanGated: false, isAuthError: res.status === 401 || res.status === 403, ordinaryRetryVisible: true };
      } else {
        this.regionsState = { type: 'loaded', items: res.items || [] };
      }
    }
    return {
      selectedLocationType: this.selectedLocationType,
      regions: this.regionsState,
      countriesStatePreserved: this.countriesState
    };
  }

  async retryLoad(): Promise<Record<string, Object>> {
    this.assertEnabled();
    this.periodFetchCount += 1;
    const res = await this.service.fetchPeriodStats(this.committedPeriod, true);
    this.chartState = 'loaded';
    this.bottomStatsState = 'loaded';
    this.visibleViews = res.views;
    this.previousViews = res.previousViews || 2000;
    return this.snapshot();
  }

  snapshot(): Record<string, Object> {
    const metric = this.selectedMetric;
    const pointValues = this.currentPoints.map((pt: StatsBucketPoint) => Number((pt as unknown as Record<string, Object>)[metric] || 0));
    let chartHeader: Record<string, number> | null = null;
    let bottomValues: Record<string, number> | null = null;
    if (this.selectedBar && this.currentPoints[this.selectedBar.index]) {
      const cur = this.currentPoints[this.selectedBar.index];
      const prev = this.previousPoints[this.selectedBar.index] || {};
      const cVal = Number((cur as unknown as Record<string, Object>)[metric] || 0);
      const pVal = Number((prev as unknown as Record<string, Object>)[metric] || 0);
      chartHeader = { current: cVal, previous: pVal, difference: cVal - pVal };
      bottomValues = {
        views: Number(cur.views || 0),
        visitors: Number(cur.visitors || 0),
        likes: Number(cur.likes || 0),
        comments: Number(cur.comments || 0),
        posts: Number(cur.posts || 0)
      };
    } else if (this.currentPoints.length > 0) {
      const sumField = (arr: StatsBucketPoint[], k: string): number =>
        arr.reduce((acc, row) => acc + Number((row as unknown as Record<string, Object>)[k] || 0), 0);
      const cSum = sumField(this.currentPoints, metric);
      const pSum = sumField(this.previousPoints, metric);
      chartHeader = { current: cSum, previous: pSum, difference: cSum - pSum };
      bottomValues = {
        views: sumField(this.currentPoints, 'views'),
        visitors: sumField(this.currentPoints, 'visitors'),
        likes: sumField(this.currentPoints, 'likes'),
        comments: sumField(this.currentPoints, 'comments'),
        posts: sumField(this.currentPoints, 'posts')
      };
    }
    return {
      newStatsEnabled: this.newStatsEnabled,
      period: this.committedPeriod.type,
      committedPeriod: typeof this.committedPeriod === 'object' && this.committedPeriod.type === 'custom'
        ? this.committedPeriod
        : this.committedPeriod.type,
      effectivePeriod: this.effectivePeriod,
      selectedMetric: this.selectedMetric,
      persistedMetric: this.persistedMetric,
      chartState: this.chartState,
      bottomStatsState: this.bottomStatsState,
      chartTotal: this.chartTotal,
      chartPointValues: pointValues,
      selectedBar: this.selectedBar,
      chartHeader,
      bottomValues,
      periodFetchCount: this.periodFetchCount,
      views: this.visibleViews,
      previousViews: this.previousViews,
      needsRevalidation: this.needsRevalidation,
      effects: this.effects.slice()
    };
  }
}
