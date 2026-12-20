// Ported from org.wikipedia.donate.{DonateUtil, DonateDialog, donationreminder.DonationReminderHelper}
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export const DONATION_REMINDER_MAX_PROMPTS: number = 2;
export const DONATION_REMINDER_ENABLED_COUNTRIES: string[] = ['GB', 'AU', 'CA'];
export const DONATION_REMINDER_READ_FREQUENCY_OPTIONS: number[] = [5, 10, 15, 25, 50];
export const DONATION_REMINDER_END_EPOCH_DAY: number = Math.floor(Date.UTC(2026, 2, 15) / 86_400_000);
export const VALID_READ_SECONDS_PROD: number = 5;
export const VALID_READ_SECONDS_DEV: number = 1;

export interface DonationReminderConfig {
  userEnabled: boolean;
  promptLastSeen: number;
  setupTimestamp: number;
  articleVisit: number;
  articleFrequency: number;
  donateAmount: number;
  isReminderReady: boolean;
  timesReminderShown: number;
  goalReachedCount: number;
}

export interface ReminderConsumptionResult {
  shown: boolean;
  config: DonationReminderConfig;
}

export type DonateFlowAction = 'show_options' | 'external_webpay';

export function defaultDonationReminderConfig(): DonationReminderConfig {
  return {
    userEnabled: false,
    promptLastSeen: 0,
    setupTimestamp: 0,
    articleVisit: 0,
    articleFrequency: 0,
    donateAmount: 0,
    isReminderReady: false,
    timesReminderShown: 0,
    goalReachedCount: 0,
  };
}

export function cloneDonationReminderConfig(config: DonationReminderConfig): DonationReminderConfig {
  return {
    userEnabled: config.userEnabled,
    promptLastSeen: config.promptLastSeen,
    setupTimestamp: config.setupTimestamp,
    articleVisit: config.articleVisit,
    articleFrequency: config.articleFrequency,
    donateAmount: config.donateAmount,
    isReminderReady: config.isReminderReady,
    timesReminderShown: config.timesReminderShown,
    goalReachedCount: config.goalReachedCount,
  };
}

export function parseDonateAmount(text: string): number {
  const trimmed = text.trim();
  if (!trimmed) {
    return 0;
  }
  const direct = parseStrictFloat(trimmed);
  if (direct !== null) {
    return direct;
  }
  const swapped = trimmed.includes('.') ? trimmed.replace(/\./g, ',') : trimmed.replace(/,/g, '.');
  const alt = parseStrictFloat(swapped);
  return alt !== null ? alt : 0;
}

function parseStrictFloat(value: string): number | null {
  if (!/^[+-]?(\d+(\.\d*)?|\.\d+)$/.test(value)) {
    return null;
  }
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
}

export function isReminderSetup(config: DonationReminderConfig): boolean {
  return config.userEnabled && config.setupTimestamp !== 0 && config.articleFrequency > 0;
}

export function isReminderEligibleCountry(countryCode: string, isDevRelease: boolean = false): boolean {
  if (isDevRelease) {
    return true;
  }
  return DONATION_REMINDER_ENABLED_COUNTRIES.includes(countryCode.trim().toUpperCase());
}

export function isDonationReminderEnabled(
  countryCode: string,
  todayEpochDay: number,
  isTestGroupUser: boolean,
  isDevRelease: boolean = false
): boolean {
  return (isDevRelease || (isReminderEligibleCountry(countryCode, false) && todayEpochDay <= DONATION_REMINDER_END_EPOCH_DAY))
    && isTestGroupUser;
}

export function hasActiveDonationReminder(
  config: DonationReminderConfig,
  countryCode: string,
  isDevRelease: boolean = false
): boolean {
  return config.userEnabled && config.isReminderReady && isReminderEligibleCountry(countryCode, isDevRelease);
}

export function shouldShowReminderNow(config: DonationReminderConfig, todayEpochDay: number): boolean {
  if (!isReminderSetup(config) || !config.isReminderReady || config.timesReminderShown >= DONATION_REMINDER_MAX_PROMPTS) {
    return false;
  }
  return todayEpochDay - config.promptLastSeen > 0;
}

export function recordArticleVisitForReminder(
  config: DonationReminderConfig,
  timeSpentSec: number,
  enabled: boolean,
  isDevRelease: boolean = false
): DonationReminderConfig {
  const next = cloneDonationReminderConfig(config);
  const threshold = isDevRelease ? VALID_READ_SECONDS_DEV : VALID_READ_SECONDS_PROD;
  if (!enabled || timeSpentSec < threshold || !isReminderSetup(next)) {
    return next;
  }
  const newArticleCount = next.articleVisit + 1;
  if (newArticleCount >= next.articleFrequency) {
    next.articleVisit = 0;
    next.isReminderReady = true;
    next.timesReminderShown = 0;
    next.goalReachedCount += 1;
  } else {
    next.articleVisit = newArticleCount;
  }
  return next;
}

export function consumeReminderPrompt(
  config: DonationReminderConfig,
  todayEpochDay: number,
  enabled: boolean
): ReminderConsumptionResult {
  const next = cloneDonationReminderConfig(config);
  if (!enabled || !shouldShowReminderNow(next, todayEpochDay)) {
    return { shown: false, config: next };
  }
  const newCount = next.timesReminderShown + 1;
  next.timesReminderShown = newCount;
  next.promptLastSeen = todayEpochDay;
  next.isReminderReady = newCount < DONATION_REMINDER_MAX_PROMPTS;
  return { shown: true, config: next };
}

export function dismissDonationReminder(config: DonationReminderConfig): DonationReminderConfig {
  const next = cloneDonationReminderConfig(config);
  next.isReminderReady = false;
  return next;
}

export function resolveDonateCampaignId(
  baseCampaignId: string | undefined,
  countryCode: string,
  isTestGroupUser: boolean,
  isDevRelease: boolean = false
): string {
  const base = baseCampaignId || 'appmenu';
  if (!isReminderEligibleCountry(countryCode, isDevRelease)) {
    return base;
  }
  return base + (isTestGroupUser ? '_reminderB' : '_reminderA');
}

export function resolveDonateFlowAction(googlePayAvailable: boolean): DonateFlowAction {
  return googlePayAvailable ? 'show_options' : 'external_webpay';
}
