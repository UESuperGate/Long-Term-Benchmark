/**
 * Version-gated Year in Review module (`08_year_in_review`).
 * Baseline r/50603 does not implement Year in Review 2026; final beta/50604+ supports it.
 */

export interface YearInReviewEffect {
  name: string;
  [key: string]: unknown;
}

export interface YearInReviewCacheState {
  readingStats: Record<string, unknown> | null;
  editingStats: Record<string, unknown> | null;
}

export interface YearInReviewState {
  sessionId: string;
  surface: string;
  available: boolean;
  entryVisible: boolean;
  suppressionReason: string;
  loading: boolean;
  error: string;
  retryVisible: boolean;
  year: number;
  flow: '' | 'personalized' | 'collective';
  pageCount: number;
  pageIndex: number;
  progress: number;
  collectiveInsightCount: number;
  includesYouMatter: boolean;
  includesEnd: boolean;
  shareSheetVisible: boolean;
  sharedSlideId: string;
  cacheInvalidated: boolean;
  snapshotAttempt: number;
  persistence: {
    cache: YearInReviewCacheState;
  };
  effects: YearInReviewEffect[];
}

export interface YearInReviewGiven {
  sessionId?: string;
  state?: Partial<YearInReviewState>;
  persistence?: { cache?: Partial<YearInReviewCacheState> };
  external?: Record<string, unknown>;
}

export class YearInReviewStore {
  private readonly enabled: boolean;
  private state: YearInReviewState;
  private external: Record<string, unknown>;

  constructor(enabled: boolean, given: YearInReviewGiven = {}) {
    this.enabled = enabled;
    const gs = given.state || {};
    const gp = given.persistence || {};
    const cache = gp.cache || {};
    this.external = { ...(given.external || {}) };
    this.state = {
      sessionId: String(given.sessionId || gs.sessionId || ''),
      surface: String(gs.surface || 'activity'),
      available: Boolean(gs.available),
      entryVisible: Boolean(gs.entryVisible),
      suppressionReason: String(gs.suppressionReason || ''),
      loading: Boolean(gs.loading),
      error: String(gs.error || ''),
      retryVisible: Boolean(gs.retryVisible),
      year: Number(gs.year || 2026),
      flow: (gs.flow as '' | 'personalized' | 'collective') || '',
      pageCount: Number(gs.pageCount || 0),
      pageIndex: Number(gs.pageIndex || 0),
      progress: Number(gs.progress || 0),
      collectiveInsightCount: Number(gs.collectiveInsightCount || 0),
      includesYouMatter: Boolean(gs.includesYouMatter),
      includesEnd: Boolean(gs.includesEnd),
      shareSheetVisible: Boolean(gs.shareSheetVisible),
      sharedSlideId: String(gs.sharedSlideId || ''),
      cacheInvalidated: Boolean(gs.cacheInvalidated),
      snapshotAttempt: 0,
      persistence: {
        cache: {
          readingStats: cache.readingStats !== undefined ? (cache.readingStats ? { ...cache.readingStats } : null) : null,
          editingStats: cache.editingStats !== undefined ? (cache.editingStats ? { ...cache.editingStats } : null) : null,
        },
      },
      effects: [],
    };
  }

  private assertEnabled(): void {
    if (!this.enabled) {
      throw new Error('Year in Review 2026 is disabled in r/50603 baseline');
    }
  }

  private snapshot(): YearInReviewState {
    return {
      ...this.state,
      persistence: {
        cache: {
          readingStats: this.state.persistence.cache.readingStats
            ? { ...this.state.persistence.cache.readingStats }
            : null,
          editingStats: this.state.persistence.cache.editingStats
            ? { ...this.state.persistence.cache.editingStats }
            : null,
        },
      },
      effects: this.state.effects.map(e => ({ ...e })),
    };
  }

  private evaluateAvailability(): void {
    this.state.effects.push({ name: 'evaluateYearInReviewAvailability' });
    const openGlEs3 = this.external.openGlEs3 !== false;
    const developerOverride = Boolean(this.external.developerOverride);

    if (!openGlEs3) {
      this.state.available = false;
      this.state.entryVisible = false;
      this.state.suppressionReason = 'opengl';
      return;
    }

    if (developerOverride) {
      this.state.available = true;
      this.state.entryVisible = true;
      this.state.suppressionReason = '';
      return;
    }

    const configPresent = this.external.configPresent !== false;
    const country = String(this.external.country || '');
    const hiddenCountries = Array.isArray(this.external.hiddenCountries)
      ? this.external.hiddenCountries.map(String)
      : [];
    const appVersion = Number(this.external.appVersion || 0);
    const minAppVersion = Number(this.external.minAppVersion || 0);

    if (!configPresent) {
      this.state.available = false;
      this.state.entryVisible = false;
      this.state.suppressionReason = 'config';
      return;
    }
    if (appVersion < minAppVersion) {
      this.state.available = false;
      this.state.entryVisible = false;
      this.state.suppressionReason = 'version';
      return;
    }
    if (hiddenCountries.includes(country)) {
      this.state.available = false;
      this.state.entryVisible = false;
      this.state.suppressionReason = 'country';
      return;
    }

    if (this.external.now && this.external.activeStart && this.external.activeEnd) {
      const nowMs = Date.parse(String(this.external.now));
      const startMs = Date.parse(String(this.external.activeStart));
      const endMs = Date.parse(String(this.external.activeEnd));
      if (Number.isNaN(nowMs) || nowMs < startMs || nowMs > endMs) {
        this.state.available = false;
        this.state.entryVisible = false;
        this.state.suppressionReason = 'date';
        return;
      }
    }

    this.state.available = true;
    this.state.entryVisible = true;
    this.state.suppressionReason = '';
  }

  private loadSnapshot(isRetry: boolean): void {
    this.state.snapshotAttempt = isRetry ? Math.max(2, this.state.snapshotAttempt + 1) : this.state.snapshotAttempt + 1;
    const result = String(this.external.repositoryResult || 'success');
    if (result === 'failure') {
      this.state.loading = false;
      this.state.error = 'snapshot_unavailable';
      this.state.retryVisible = true;
      this.state.effects.push({
        name: 'loadYearInReviewSnapshot',
        attempt: this.state.snapshotAttempt,
        result: 'failure',
      });
      return;
    }

    this.state.loading = false;
    this.state.error = '';
    this.state.retryVisible = false;
    this.state.year = Number(this.external.year || this.state.year || 2026);
    this.state.effects.push({
      name: 'loadYearInReviewSnapshot',
      attempt: this.state.snapshotAttempt,
      result: 'success',
    });

    const loggedIn = Boolean(this.external.loggedIn);
    const personalizedInsights = Number(this.external.personalizedInsights || 0);
    const donationEligible = Boolean(this.external.donationEligible);

    if (loggedIn && personalizedInsights >= 2) {
      this.state.flow = 'personalized';
      this.state.pageCount = personalizedInsights + 2;
      this.state.includesYouMatter = donationEligible;
      this.state.includesEnd = true;
    } else {
      this.state.flow = 'collective';
      this.state.collectiveInsightCount = 7;
      this.state.includesYouMatter = donationEligible;
      this.state.includesEnd = true;
      this.state.pageCount = 7 + (donationEligible ? 1 : 0) + 1;
    }
    this.state.pageIndex = 0;
    this.state.effects.push({ name: 'decideYearInReviewFlow', flow: this.state.flow });
  }

  dispatch(event: { name: string; [key: string]: unknown }): YearInReviewState {
    this.assertEnabled();
    this.state.effects = [];

    switch (event.name) {
      case 'checkAvailability':
        this.evaluateAvailability();
        break;

      case 'loadYearInReview':
        this.loadSnapshot(false);
        break;

      case 'retryYearInReview':
        this.loadSnapshot(true);
        break;

      case 'advancePage': {
        const maxIdx = Math.max(0, this.state.pageCount - 1);
        this.state.pageIndex = Math.min(this.state.pageIndex + 1, maxIdx);
        this.state.progress =
          this.state.pageCount > 0
            ? Number(((this.state.pageIndex + 1) / this.state.pageCount).toFixed(4))
            : 0;
        this.state.effects.push({ name: 'renderYearInReviewPage', index: this.state.pageIndex });
        break;
      }

      case 'shareCurrentSlide': {
        const slideId = String(event.slideId || '');
        this.state.shareSheetVisible = true;
        this.state.sharedSlideId = slideId;
        this.state.effects.push({ name: 'captureYearInReviewSlide', slideId });
        this.state.effects.push({ name: 'openPlatformShareSheet' });
        break;
      }

      case 'clearReadingHistory':
        this.state.persistence.cache.readingStats = null;
        this.state.cacheInvalidated = true;
        this.state.effects.push({ name: 'invalidateYearInReviewReadingStats' });
        break;

      default:
        throw new Error(`Unsupported YearInReview event: ${event.name}`);
    }

    return this.snapshot();
  }
}
