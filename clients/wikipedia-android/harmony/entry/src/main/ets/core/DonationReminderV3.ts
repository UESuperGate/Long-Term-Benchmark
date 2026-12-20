/**
 * Wikipedia Android r/50605 Donation Reminder V3 controller
 * (`DonationReminderViewModel` / `DonationReminderHelper`), reusing `Donate.ts` primitives
 * and gated behind `donationReminderV3Enabled` so the r/50603 baseline stays untouched.
 */
import {
  DonationReminderConfig,
  defaultDonationReminderConfig,
  parseDonateAmount,
  recordArticleVisitForReminder,
  consumeReminderPrompt
} from './Donate';

export const V3_AMOUNT_PRESETS: number[] = [1.0, 3.0, 5.0];
export const V3_FREQUENCY_PRESETS: number[] = [5, 10, 20];

export interface DonationConfigReply {
  minimumAmount: number;
  maximumAmount: number;
  serverPresets: number[];
}

export interface DonationReminderPersistence {
  load(): Promise<DonationReminderConfig>;
  save(value: DonationReminderConfig): Promise<void>;
}

export class MemoryDonationReminderV3Persistence implements DonationReminderPersistence {
  private value: DonationReminderConfig;
  constructor(initial?: Partial<DonationReminderConfig>) {
    this.value = Object.assign(defaultDonationReminderConfig(), initial || {});
  }
  async load(): Promise<DonationReminderConfig> { return { ...this.value }; }
  async save(value: DonationReminderConfig): Promise<void> { this.value = { ...value }; }
}

export class DonationReminderV3Controller {
  private surface: string = 'settings';
  private loading: boolean = false;
  private error: string = '';
  private retryVisible: boolean = false;
  private minimumAmount: number = 1.0;
  private maximumAmount: number = 100.0;
  private amountPresets: number[] = [];
  private frequencyPresets: number[] = [];
  private selectedAmount: number = 1.0;
  private selectedFrequency: number = 5;
  private amountSource: string = 'preset:0';
  private frequencySource: string = 'preset:0';
  private amountError: string = '';
  private confirmEnabled: boolean = false;
  private saved: boolean = false;
  private reminderVisible: boolean = false;
  private effects: Array<Record<string, Object>> = [];

  constructor(
    private donationReminderV3Enabled: boolean = false,
    private fetchConfig: () => Promise<DonationConfigReply>,
    private persistence: DonationReminderPersistence = new MemoryDonationReminderV3Persistence()
  ) {}

  private assertEnabled(): void {
    if (!this.donationReminderV3Enabled) {
      throw new Error('Donation Reminder V3 (r/50605) is disabled in r/50603 baseline');
    }
  }

  seedUi(opts: {
    minimumAmount?: number;
    maximumAmount?: number;
    amountPresets?: number[];
    frequencyPresets?: number[];
    selectedAmount?: number;
    selectedFrequency?: number;
    confirmEnabled?: boolean;
  }): void {
    if (opts.minimumAmount !== undefined) this.minimumAmount = opts.minimumAmount;
    if (opts.maximumAmount !== undefined) this.maximumAmount = opts.maximumAmount;
    if (opts.amountPresets) this.amountPresets = opts.amountPresets.slice();
    if (opts.frequencyPresets) this.frequencyPresets = opts.frequencyPresets.slice();
    if (opts.selectedAmount !== undefined) this.selectedAmount = opts.selectedAmount;
    if (opts.selectedFrequency !== undefined) this.selectedFrequency = opts.selectedFrequency;
    if (opts.confirmEnabled !== undefined) this.confirmEnabled = opts.confirmEnabled;
  }

  async loadConfiguration(attempt: number = 1): Promise<Record<string, Object>> {
    this.assertEnabled();
    this.loading = true;
    this.error = '';
    try {
      const cfg = await this.fetchConfig();
      this.minimumAmount = cfg.minimumAmount;
      this.maximumAmount = cfg.maximumAmount;
      this.amountPresets = V3_AMOUNT_PRESETS.slice();
      this.frequencyPresets = V3_FREQUENCY_PRESETS.slice();
      this.selectedAmount = this.amountPresets[0];
      this.selectedFrequency = this.frequencyPresets[0];
      this.loading = false;
      this.retryVisible = false;
      this.confirmEnabled = true;
      this.effects.push({ name: 'fetchDonationConfig', attempt });
    } catch (_) {
      this.loading = false;
      this.error = 'config_unavailable';
      this.retryVisible = true;
      this.effects.push({ name: 'fetchDonationConfig', attempt, result: 'failure' });
    }
    return this.snapshot();
  }

  selectDonationPreset(amount: number, index: number): Record<string, Object> {
    this.assertEnabled();
    this.selectedAmount = amount;
    this.amountSource = 'preset:' + String(index);
    this.amountError = '';
    this.confirmEnabled = true;
    return this.snapshot();
  }

  enterCustomAmount(text: string): Record<string, Object> {
    this.assertEnabled();
    const trimmed = text.trim();
    this.amountSource = 'custom';
    if (!trimmed) {
      this.amountError = 'required';
      this.confirmEnabled = false;
      return this.snapshot();
    }
    const val = parseDonateAmount(trimmed);
    this.selectedAmount = val;
    if (val < this.minimumAmount) {
      this.amountError = 'below_minimum';
      this.confirmEnabled = false;
    } else if (val > this.maximumAmount) {
      this.amountError = 'above_maximum';
      this.confirmEnabled = false;
    } else {
      this.amountError = '';
      this.confirmEnabled = true;
    }
    return this.snapshot();
  }

  selectReadFrequency(frequency: number, index: number): Record<string, Object> {
    this.assertEnabled();
    this.selectedFrequency = frequency;
    this.frequencySource = 'preset:' + String(index);
    return this.snapshot();
  }

  async saveReminder(timestamp: number): Promise<{ state: Record<string, Object>; persistence: DonationReminderConfig }> {
    this.assertEnabled();
    const cur = await this.persistence.load();
    const next: DonationReminderConfig = {
      ...cur,
      userEnabled: true,
      donateAmount: this.selectedAmount,
      articleFrequency: this.selectedFrequency,
      setupTimestamp: timestamp
    };
    await this.persistence.save(next);
    this.saved = true;
    this.effects.push({ name: 'persistDonationReminder' });
    return { state: this.snapshot(), persistence: await this.persistence.load() };
  }

  async recordQualifiedRead(timeSpentSec: number, experimentEnabled: boolean): Promise<DonationReminderConfig> {
    this.assertEnabled();
    const cur = await this.persistence.load();
    const next = recordArticleVisitForReminder(cur, timeSpentSec, experimentEnabled, false);
    await this.persistence.save(next);
    return await this.persistence.load();
  }

  async consumePrompt(currentEpochDay: number, experimentEnabled: boolean = true): Promise<{
    surface: string;
    reminderVisible: boolean;
    persistence: DonationReminderConfig;
    shown: boolean;
  }> {
    this.assertEnabled();
    const cur = await this.persistence.load();
    const res = consumeReminderPrompt(cur, currentEpochDay, experimentEnabled);
    if (res.shown) {
      await this.persistence.save(res.config);
      this.surface = 'donation_reminder';
      this.reminderVisible = true;
    } else {
      this.surface = 'article';
      this.reminderVisible = false;
    }
    return {
      surface: this.surface,
      reminderVisible: this.reminderVisible,
      persistence: await this.persistence.load(),
      shown: res.shown
    };
  }

  snapshot(): Record<string, Object> {
    return {
      donationReminderV3Enabled: this.donationReminderV3Enabled,
      surface: this.surface,
      loading: this.loading,
      error: this.error,
      retryVisible: this.retryVisible,
      amountPresets: this.amountPresets.slice(),
      frequencyPresets: this.frequencyPresets.slice(),
      selectedAmount: this.selectedAmount,
      selectedFrequency: this.selectedFrequency,
      amountSource: this.amountSource,
      frequencySource: this.frequencySource,
      amountError: this.amountError,
      confirmEnabled: this.confirmEnabled,
      saved: this.saved,
      reminderVisible: this.reminderVisible,
      effects: this.effects.slice()
    };
  }
}
