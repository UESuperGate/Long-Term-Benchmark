import { StateStorage } from './WikiModel';

/** r/50585 Reading Challenge widget application body (app/widgets delta). */

export const READING_STREAK_GOAL = 25;
export const READING_CHALLENGE_START_DATE = '2026-05-11';
export const READING_CHALLENGE_END_DATE = '2026-06-18';
export const READING_CHALLENGE_REMOVE_DATE = '2026-07-27';

export interface ChallengeClock {
  today(): string;
}

export class FixedChallengeClock implements ChallengeClock {
  constructor(private date: string) {}
  today(): string {
    return this.date;
  }
  set(date: string): void {
    this.date = date;
  }
}

export class SystemChallengeClock implements ChallengeClock {
  today(): string {
    const now = new Date();
    const month = String(now.getMonth() + 1).padStart(2, '0');
    const day = String(now.getDate()).padStart(2, '0');
    return String(now.getFullYear()) + '-' + month + '-' + day;
  }
}

export interface ChallengePreferences {
  enrolled: boolean;
  streak: number;
  lastReadDate?: string;
  enrollmentDate?: string;
}

export interface ChallengePersistence {
  load(): Promise<ChallengePreferences>;
  save(value: ChallengePreferences): Promise<void>;
}

export interface ChallengeEffects {
  heartbeat(state: ChallengeViewState): void;
  updateWidget(): void;
}

export interface ChallengeViewState {
  name: string;
  streak: number;
}

export interface ReadingChallengeUserData {
  currentDate: string;
  enrolled: boolean;
  currentStreak: number;
  hasReadToday: boolean;
  hasActiveStreak: boolean;
}

export function daysBetween(from: string, to: string): number {
  const millis = Date.parse(to + 'T00:00:00Z') - Date.parse(from + 'T00:00:00Z');
  return Math.floor(millis / 86400000);
}

export function afterEnd(today: string, endDate: string = READING_CHALLENGE_END_DATE): boolean {
  return today > endDate;
}

export function hasReadToday(lastReadDate: string | undefined, currentDate: string): boolean {
  return !!lastReadDate && lastReadDate === currentDate;
}

export function hasActiveStreak(lastReadDate: string | undefined, currentDate: string): boolean {
  return !!lastReadDate && daysBetween(lastReadDate, currentDate) <= 1;
}

/** Android ReadingChallengeWidgetRepository.resolveState */
export function resolveChallengeState(userData: ReadingChallengeUserData,
  removeDate: string = READING_CHALLENGE_REMOVE_DATE,
  startDate: string = READING_CHALLENGE_START_DATE,
  endDate: string = READING_CHALLENGE_END_DATE,
  goal: number = READING_STREAK_GOAL): ChallengeViewState {
  if (userData.currentDate > removeDate) {
    return { name: 'challenge_removed', streak: userData.currentStreak };
  }
  if (userData.currentDate < startDate) {
    return { name: 'not_live_yet', streak: userData.currentStreak };
  }
  if (!userData.enrolled) {
    return {
      name: afterEnd(userData.currentDate, endDate) ? 'challenge_concluded_no_streak' : 'not_enrolled',
      streak: userData.currentStreak
    };
  }
  if (userData.currentStreak >= goal) {
    return { name: 'challenge_completed', streak: userData.currentStreak };
  }
  if (afterEnd(userData.currentDate, endDate) && !userData.hasActiveStreak) {
    return {
      name: userData.currentStreak > 0 ? 'challenge_concluded_incomplete' : 'challenge_concluded_no_streak',
      streak: userData.currentStreak
    };
  }
  if (userData.currentStreak === 0) {
    return { name: 'enrolled_not_started', streak: 0 };
  }
  return {
    name: userData.hasReadToday ? 'streak_read_today' : 'streak_needs_reading',
    streak: userData.currentStreak
  };
}

export function widgetCombination(state: ChallengeViewState): string {
  switch (state.name) {
    case 'not_live_yet':
      return 'prelaunch';
    case 'not_enrolled':
      return 'join';
    case 'enrolled_not_started':
      return 'enrolled_empty';
    case 'streak_needs_reading':
      return 'streak_open';
    case 'streak_read_today':
      return 'streak_done_today';
    case 'challenge_completed':
      return 'completed';
    case 'challenge_concluded_incomplete':
    case 'challenge_concluded_no_streak':
      return 'concluded';
    case 'challenge_removed':
      return 'removed';
    default:
      return 'loading';
  }
}

export function challengeSurfaceLabel(state: ChallengeViewState): string {
  switch (state.name) {
    case 'not_live_yet':
      return 'Reading Challenge opens soon';
    case 'not_enrolled':
      return 'Join the Reading Challenge';
    case 'enrolled_not_started':
      return 'Open an article to start your streak';
    case 'streak_needs_reading':
      return 'Day ' + state.streak + ' · read today to continue';
    case 'streak_read_today':
      return 'Day ' + state.streak + ' · done for today';
    case 'challenge_completed':
      return 'Challenge complete · ' + state.streak + ' days';
    case 'challenge_concluded_incomplete':
      return 'Challenge ended · streak ' + state.streak;
    case 'challenge_concluded_no_streak':
      return 'Challenge ended';
    case 'challenge_removed':
      return 'Reading Challenge removed';
    default:
      return 'Reading Challenge';
  }
}

export class MemoryChallengePersistence implements ChallengePersistence {
  constructor(private value: ChallengePreferences = { enrolled: false, streak: 0 }) {}

  async load(): Promise<ChallengePreferences> {
    return {
      enrolled: this.value.enrolled,
      streak: this.value.streak,
      lastReadDate: this.value.lastReadDate,
      enrollmentDate: this.value.enrollmentDate
    };
  }

  async save(value: ChallengePreferences): Promise<void> {
    this.value = {
      enrolled: value.enrolled,
      streak: value.streak,
      lastReadDate: value.lastReadDate,
      enrollmentDate: value.enrollmentDate
    };
  }
}

export class StorageChallengePersistence implements ChallengePersistence {
  constructor(private storage: StateStorage) {}

  async load(): Promise<ChallengePreferences> {
    try {
      const raw = await this.storage.read();
      if (!raw) return { enrolled: false, streak: 0 };
      const parsed = JSON.parse(raw) as ChallengePreferences;
      return {
        enrolled: parsed.enrolled === true,
        streak: Number.isFinite(parsed.streak) ? Math.max(0, Math.floor(Number(parsed.streak))) : 0,
        lastReadDate: parsed.lastReadDate || undefined,
        enrollmentDate: parsed.enrollmentDate || undefined
      };
    } catch (_) {
      return { enrolled: false, streak: 0 };
    }
  }

  async save(value: ChallengePreferences): Promise<void> {
    await this.storage.write(JSON.stringify({
      enrolled: value.enrolled === true,
      streak: value.streak,
      lastReadDate: value.lastReadDate || '',
      enrollmentDate: value.enrollmentDate || ''
    }));
  }
}

export class ReadingChallengeStore {
  private value: ChallengePreferences = { enrolled: false, streak: 0 };
  state: ChallengeViewState = { name: 'loading', streak: 0 };
  private clock: ChallengeClock;
  private persistence: ChallengePersistence;
  private effects: ChallengeEffects;
  private startDate: string;
  private endDate: string;
  private removeDate: string;
  private goal: number;

  constructor(
    clock: ChallengeClock,
    persistence: ChallengePersistence,
    effects: ChallengeEffects,
    startDate: string = READING_CHALLENGE_START_DATE,
    endDate: string = READING_CHALLENGE_END_DATE,
    removeDate: string = READING_CHALLENGE_REMOVE_DATE,
    goal: number = READING_STREAK_GOAL
  ) {
    this.clock = clock;
    this.persistence = persistence;
    this.effects = effects;
    this.startDate = startDate;
    this.endDate = endDate;
    this.removeDate = removeDate;
    this.goal = goal;
  }

  preferences(): ChallengePreferences {
    return {
      enrolled: this.value.enrolled,
      streak: this.value.streak,
      lastReadDate: this.value.lastReadDate,
      enrollmentDate: this.value.enrollmentDate
    };
  }

  async refresh(): Promise<ChallengeViewState> {
    this.value = await this.persistence.load();
    const changed = this.recalculateIfNeeded(this.clock.today());
    if (changed) {
      await this.persistence.save(this.value);
    }
    this.state = this.resolve(this.clock.today());
    return this.state;
  }

  async enroll(): Promise<ChallengeViewState> {
    const today = this.clock.today();
    if (today >= this.startDate && today <= this.endDate) {
      this.value.enrolled = true;
      this.value.enrollmentDate = today;
      await this.persistence.save(this.value);
      this.state = this.resolve(today);
      this.effects.heartbeat(this.state);
      this.effects.updateWidget();
      return this.state;
    }
    this.state = this.resolve(today);
    return this.state;
  }

  async openArticle(): Promise<ChallengeViewState> {
    const today = this.clock.today();
    this.recalculateIfNeeded(today);
    const eligible = today >= this.startDate &&
      today <= this.removeDate &&
      this.value.streak < this.goal &&
      (!afterEnd(today, this.endDate) || hasActiveStreak(this.value.lastReadDate, today));
    if (eligible && this.value.enrolled && this.value.lastReadDate !== today) {
      this.value.lastReadDate = today;
      this.value.streak += 1;
      await this.persistence.save(this.value);
      this.state = this.resolve(today);
      this.effects.heartbeat(this.state);
      this.effects.updateWidget();
      return this.state;
    }
    this.state = this.resolve(today);
    return this.state;
  }

  private recalculateIfNeeded(today: string): boolean {
    // Android: do not reset after end date; completed streaks stay.
    if (afterEnd(today, this.endDate) ||
      this.value.streak >= this.goal ||
      !this.value.lastReadDate) {
      return false;
    }
    if (daysBetween(this.value.lastReadDate, today) > 1) {
      this.value.streak = 0;
      return true;
    }
    return false;
  }

  private resolve(today: string): ChallengeViewState {
    return resolveChallengeState({
      currentDate: today,
      enrolled: this.value.enrolled,
      currentStreak: this.value.streak,
      hasReadToday: hasReadToday(this.value.lastReadDate, today),
      hasActiveStreak: hasActiveStreak(this.value.lastReadDate, today)
    }, this.removeDate, this.startDate, this.endDate, this.goal);
  }
}

/** Harmony FormExtension / Android Glance widget-host binding (r/50585+). */
export type ChallengeWidgetLayout = 'small' | 'large';
export type SmallWidgetSizeName = 'tiny' | 'extra_compact' | 'compact' | 'full';
export type LargeWidgetSizeName = 'tiny' | 'extra_compact' | 'compact' | 'full';

export interface ChallengeFormBinding {
  title: string;
  subtitle: string;
  streakLabel: string;
  stateName: string;
  combination: string;
  cta: string;
  layout: ChallengeWidgetLayout;
  sizeName: string;
}

export interface ChallengeWidgetHostState {
  formIds: string[];
  onboardingShown: boolean;
  installPromptShown: boolean;
}

export function smallWidgetSizeFromConstraint(constraintDp: number): SmallWidgetSizeName {
  if (constraintDp <= 140) return 'tiny';
  if (constraintDp <= 176) return 'extra_compact';
  if (constraintDp <= 230) return 'compact';
  return 'full';
}

export function largeWidgetSizeFromHeight(heightDp: number): LargeWidgetSizeName {
  if (heightDp <= 140) return 'tiny';
  if (heightDp <= 176) return 'extra_compact';
  if (heightDp <= 230) return 'compact';
  return 'full';
}

export function challengeWidgetLayout(widthDp: number, fullWidthThreshold: number = 320): ChallengeWidgetLayout {
  return widthDp >= fullWidthThreshold ? 'large' : 'small';
}

export function challengeCta(state: ChallengeViewState): string {
  switch (state.name) {
    case 'not_enrolled':
      return 'Join';
    case 'enrolled_not_started':
    case 'streak_needs_reading':
      return 'Read';
    case 'streak_read_today':
      return 'Done';
    case 'challenge_completed':
      return 'Reward';
    default:
      return 'Open';
  }
}

/** Android ReadingChallengeWidget provideContent → form binding fields. */
export function challengeFormBinding(
  state: ChallengeViewState,
  widthDp: number = 200,
  heightDp: number = 200
): ChallengeFormBinding {
  const layout = challengeWidgetLayout(widthDp);
  const sizeName = layout === 'large'
    ? largeWidgetSizeFromHeight(heightDp)
    : smallWidgetSizeFromConstraint(Math.min(widthDp, heightDp));
  return {
    title: 'Reading Challenge',
    subtitle: challengeSurfaceLabel(state),
    streakLabel: state.streak > 0 ? String(state.streak) : '',
    stateName: state.name,
    combination: widgetCombination(state),
    cta: challengeCta(state),
    layout,
    sizeName
  };
}

export function isChallengeActive(today: string,
  startDate: string = READING_CHALLENGE_START_DATE,
  endDate: string = READING_CHALLENGE_END_DATE): boolean {
  return today >= startDate && today <= endDate;
}

export function shouldShowChallengeOnboarding(
  host: ChallengeWidgetHostState,
  today: string,
  startDate: string = READING_CHALLENGE_START_DATE,
  endDate: string = READING_CHALLENGE_END_DATE
): boolean {
  return !host.onboardingShown && isChallengeActive(today, startDate, endDate);
}

/** Android ReadingChallengeWidgetRepository.shouldShowWidgetInstallDialog (logged-in assumed via flag). */
export function shouldShowWidgetInstallDialog(
  host: ChallengeWidgetHostState,
  prefs: ChallengePreferences,
  today: string,
  loggedIn: boolean,
  startDate: string = READING_CHALLENGE_START_DATE,
  endDate: string = READING_CHALLENGE_END_DATE
): boolean {
  return host.onboardingShown &&
    !host.installPromptShown &&
    prefs.enrolled === true &&
    loggedIn &&
    isChallengeActive(today, startDate, endDate) &&
    host.formIds.length === 0;
}

export function isChallengeWidgetInstalled(host: ChallengeWidgetHostState): boolean {
  return host.formIds.length > 0;
}

export class MemoryChallengeWidgetHostPersistence {
  constructor(private value: ChallengeWidgetHostState = {
    formIds: [],
    onboardingShown: false,
    installPromptShown: false
  }) {}

  async load(): Promise<ChallengeWidgetHostState> {
    return {
      formIds: this.value.formIds.slice(),
      onboardingShown: this.value.onboardingShown === true,
      installPromptShown: this.value.installPromptShown === true
    };
  }

  async save(value: ChallengeWidgetHostState): Promise<void> {
    this.value = {
      formIds: value.formIds.slice(),
      onboardingShown: value.onboardingShown === true,
      installPromptShown: value.installPromptShown === true
    };
  }
}

export class StorageChallengeWidgetHostPersistence {
  constructor(private storage: StateStorage) {}

  async load(): Promise<ChallengeWidgetHostState> {
    try {
      const raw = await this.storage.read();
      if (!raw) return { formIds: [], onboardingShown: false, installPromptShown: false };
      const parsed = JSON.parse(raw) as ChallengeWidgetHostState;
      const ids = Array.isArray(parsed.formIds)
        ? parsed.formIds.map((id) => String(id)).filter((id) => id.length > 0)
        : [];
      return {
        formIds: ids,
        onboardingShown: parsed.onboardingShown === true,
        installPromptShown: parsed.installPromptShown === true
      };
    } catch (_) {
      return { formIds: [], onboardingShown: false, installPromptShown: false };
    }
  }

  async save(value: ChallengeWidgetHostState): Promise<void> {
    await this.storage.write(JSON.stringify({
      formIds: value.formIds.slice(),
      onboardingShown: value.onboardingShown === true,
      installPromptShown: value.installPromptShown === true
    }));
  }
}

export interface ChallengeWidgetHostPersistence {
  load(): Promise<ChallengeWidgetHostState>;
  save(value: ChallengeWidgetHostState): Promise<void>;
}

/** Tracks FormExtension identities — Harmony stand-in for AppWidgetManager.getAppWidgetIds. */
export class ChallengeWidgetHostRegistry {
  private value: ChallengeWidgetHostState = {
    formIds: [],
    onboardingShown: false,
    installPromptShown: false
  };

  constructor(private persistence: ChallengeWidgetHostPersistence) {}

  snapshot(): ChallengeWidgetHostState {
    return {
      formIds: this.value.formIds.slice(),
      onboardingShown: this.value.onboardingShown,
      installPromptShown: this.value.installPromptShown
    };
  }

  async refresh(): Promise<ChallengeWidgetHostState> {
    this.value = await this.persistence.load();
    return this.snapshot();
  }

  async registerForm(formId: string): Promise<ChallengeWidgetHostState> {
    const id = String(formId || '');
    if (id && this.value.formIds.indexOf(id) < 0) {
      this.value.formIds.push(id);
      await this.persistence.save(this.value);
    }
    return this.snapshot();
  }

  async unregisterForm(formId: string): Promise<ChallengeWidgetHostState> {
    const id = String(formId || '');
    this.value.formIds = this.value.formIds.filter((row) => row !== id);
    await this.persistence.save(this.value);
    return this.snapshot();
  }

  async markOnboardingShown(): Promise<ChallengeWidgetHostState> {
    this.value.onboardingShown = true;
    await this.persistence.save(this.value);
    return this.snapshot();
  }

  async markInstallPromptShown(): Promise<ChallengeWidgetHostState> {
    this.value.installPromptShown = true;
    await this.persistence.save(this.value);
    return this.snapshot();
  }

  formIds(): string[] {
    return this.value.formIds.slice();
  }
}
