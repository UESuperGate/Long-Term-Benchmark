/**
 * Wikipedia Android beta/50604 Evergreen Account Encouragement state machine
 * (`CreateAccountEncourageViewModel` / `CreateAccountEncourageActivity`), gated behind
 * `evergreenAccountEnabled` so the r/50603 baseline stays untouched by default.
 */

export const EVERGREEN_MAX_ORDINARY_IMPRESSIONS = 2;
export const EVERGREEN_PERMANENT_DISMISSAL = 100;
export const EVERGREEN_HISTORY_CUTOFF_DAYS = 365;
export const EVERGREEN_MIN_AGE_DAYS = 7;
export const EVERGREEN_MAX_PAIR_SPAN_DAYS = 14;

export interface EvergreenPrefsState {
  impressions: number;
  lastImpressionDate: string;
}

export interface EvergreenPrefsPersistence {
  load(): Promise<EvergreenPrefsState>;
  save(value: EvergreenPrefsState): Promise<void>;
}

export class MemoryEvergreenPrefsPersistence implements EvergreenPrefsPersistence {
  constructor(private value: EvergreenPrefsState = { impressions: 0, lastImpressionDate: '' }) {}
  async load(): Promise<EvergreenPrefsState> { return { ...this.value }; }
  async save(value: EvergreenPrefsState): Promise<void> { this.value = { ...value }; }
}

function parseIsoDayStrict(iso: string): number | null {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(iso)) return null;
  const parts = iso.split('-').map((x) => Number(x));
  const y = parts[0];
  const m = parts[1];
  const d = parts[2];
  const dt = new Date(Date.UTC(y, m - 1, d));
  if (dt.getUTCFullYear() !== y || dt.getUTCMonth() + 1 !== m || dt.getUTCDate() !== d) return null;
  return Math.floor(dt.getTime() / 86400000);
}

export function daysBetweenIso(fromIso: string, toIso: string): number {
  const a = parseIsoDayStrict(fromIso);
  const b = parseIsoDayStrict(toIso);
  if (a === null || b === null) return NaN;
  return b - a;
}

export function hasReadOnTwoDaysWithinAFortnight(distinctDays: string[], todayIso: string): boolean {
  const todayEpoch = parseIsoDayStrict(todayIso);
  if (todayEpoch === null) return false;
  const inWindow = Array.from(new Set(distinctDays))
    .map((d) => ({ iso: d, epoch: parseIsoDayStrict(d) }))
    .filter((row): row is { iso: string; epoch: number } =>
      row.epoch !== null && (todayEpoch - row.epoch) >= 0 && (todayEpoch - row.epoch) <= EVERGREEN_HISTORY_CUTOFF_DAYS
    )
    .sort((a, b) => a.epoch - b.epoch);
  for (let i = 0; i < inWindow.length; i++) {
    const first = inWindow[i];
    if ((todayEpoch - first.epoch) < EVERGREEN_MIN_AGE_DAYS) continue;
    for (let j = i + 1; j < inWindow.length; j++) {
      const span = inWindow[j].epoch - first.epoch;
      if (span >= 1 && span < EVERGREEN_MAX_PAIR_SPAN_DAYS) return true;
    }
  }
  return false;
}

export function countDistinctReturnDaysSince(distinctDays: string[], lastImpressionIso: string): number | null {
  const lastEpoch = parseIsoDayStrict(lastImpressionIso);
  if (lastEpoch === null) return null;
  const set = new Set<string>();
  distinctDays.forEach((d) => {
    const ep = parseIsoDayStrict(d);
    if (ep !== null && ep > lastEpoch) set.add(d);
  });
  return set.size;
}

export class EvergreenAccountController {
  private registeredAccount: boolean = false;
  private readingDays: string[] = [];
  private surface: 'main' | 'account_encouragement' | 'article' = 'main';
  private visible: boolean = false;
  private currentArticle: string | null = null;
  private effects: Array<Record<string, Object>> = [];

  constructor(
    private evergreenAccountEnabled: boolean = false,
    private clockDate: string,
    private prefs: EvergreenPrefsPersistence = new MemoryEvergreenPrefsPersistence()
  ) {}

  private assertEnabled(): void {
    if (!this.evergreenAccountEnabled) {
      throw new Error('Evergreen Account Encouragement (beta/50604) is disabled in r/50603 baseline');
    }
  }

  setClockDate(date: string): void { this.clockDate = date; }
  setRegisteredAccount(registered: boolean): void { this.registeredAccount = registered; }
  setReadingDays(days: string[]): void { this.readingDays = days.slice(); }
  addReadingDay(day: string): void { this.readingDays.push(day); }

  async evaluateShouldShow(): Promise<{ evaluated: boolean; shouldShow: boolean }> {
    this.assertEnabled();
    if (this.registeredAccount) {
      this.effects.push({ name: 'readPermanentAccountState' });
      return { evaluated: true, shouldShow: false };
    }
    const p = await this.prefs.load();
    if (p.impressions >= EVERGREEN_PERMANENT_DISMISSAL) {
      return { evaluated: true, shouldShow: false };
    }
    if (p.impressions >= EVERGREEN_MAX_ORDINARY_IMPRESSIONS) {
      this.effects.push({ name: 'applyMaximumOrdinaryImpressions', maximum: EVERGREEN_MAX_ORDINARY_IMPRESSIONS });
      return { evaluated: true, shouldShow: false };
    }
    if (p.impressions === 0) {
      const ok = hasReadOnTwoDaysWithinAFortnight(this.readingDays, this.clockDate);
      return { evaluated: true, shouldShow: ok };
    }
    const returnDays = countDistinctReturnDaysSince(this.readingDays, p.lastImpressionDate);
    if (returnDays === null) {
      this.effects.push({ name: 'parsePersistedLastImpressionDate', result: 'invalid' });
      return { evaluated: true, shouldShow: false };
    }
    this.effects.push({ name: 'countDistinctReturnReadingDays', count: returnDays });
    return { evaluated: true, shouldShow: returnDays >= 2 };
  }

  async resumeApplication(): Promise<{
    decision: { evaluated: boolean; shouldShow: boolean; completedWithoutException: boolean };
    surface: string;
    visible: boolean;
    persistence: EvergreenPrefsState;
    effects: Array<Record<string, Object>>;
  }> {
    const decision = await this.evaluateShouldShow();
    if (decision.shouldShow) {
      const p = await this.prefs.load();
      await this.prefs.save({ impressions: p.impressions + 1, lastImpressionDate: this.clockDate });
      this.surface = 'account_encouragement';
      this.visible = true;
      this.effects.push({ name: 'startAuthenticationEncouragementFunnel', interaction: 'impression' });
    } else {
      this.surface = 'main';
      this.visible = false;
    }
    return {
      decision: { ...decision, completedWithoutException: true },
      surface: this.surface,
      visible: this.visible,
      persistence: await this.prefs.load(),
      effects: this.effects.slice()
    };
  }

  async openExternalArticleDeepLink(articleKey: string): Promise<{
    routing: { externalArticleLinkDetected: boolean; encouragementConsidered: boolean };
    surface: string;
    article: string | null;
    visible: boolean;
    persistence: EvergreenPrefsState;
  }> {
    this.assertEnabled();
    this.surface = 'article';
    this.currentArticle = articleKey;
    this.visible = false;
    return {
      routing: { externalArticleLinkDetected: true, encouragementConsidered: false },
      surface: this.surface,
      article: this.currentArticle,
      visible: false,
      persistence: await this.prefs.load()
    };
  }

  async pressPermanentCloseAndRelaunch(): Promise<{
    decisionAfterRelaunch: { evaluated: boolean; shouldShow: boolean };
    surface: string;
    visible: boolean;
    persistence: EvergreenPrefsState;
  }> {
    this.assertEnabled();
    const cur = await this.prefs.load();
    await this.prefs.save({ impressions: EVERGREEN_PERMANENT_DISMISSAL, lastImpressionDate: cur.lastImpressionDate || this.clockDate });
    this.surface = 'main';
    this.visible = false;
    const decisionAfterRelaunch = await this.evaluateShouldShow();
    return {
      decisionAfterRelaunch,
      surface: this.surface,
      visible: this.visible,
      persistence: await this.prefs.load()
    };
  }

  async maybeLater(): Promise<{ surface: string; visible: boolean; persistence: EvergreenPrefsState }> {
    this.assertEnabled();
    this.surface = 'main';
    this.visible = false;
    return { surface: this.surface, visible: this.visible, persistence: await this.prefs.load() };
  }

  async completeCreateAccount(result: 'success_permanent_account' | 'cancelled'): Promise<{
    decisionAfterRelaunch: { evaluated: boolean; shouldShow: boolean };
    account: 'registered' | 'logged_out';
    surface: string;
    visible: boolean;
    persistence: EvergreenPrefsState;
    effects: Array<Record<string, Object>>;
  }> {
    this.assertEnabled();
    this.effects.push({ name: 'launchRegistrationFirstAuthentication', source: 'encourage', createAccountFirst: true });
    if (result === 'success_permanent_account') {
      this.registeredAccount = true;
      this.surface = 'main';
      this.visible = false;
      this.effects.push({ name: 'finishAccountEncouragementAfterLoginResult', result: 'success' });
    } else {
      this.surface = 'main';
      this.visible = false;
    }
    const decisionAfterRelaunch = await this.evaluateShouldShow();
    return {
      decisionAfterRelaunch,
      account: this.registeredAccount ? 'registered' : 'logged_out',
      surface: this.surface,
      visible: this.visible,
      persistence: await this.prefs.load(),
      effects: this.effects.slice()
    };
  }
}
