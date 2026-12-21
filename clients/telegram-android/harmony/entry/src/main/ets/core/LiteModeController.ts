import { AccountInstance } from './AccountInstance';

export class LiteModeController {
  private readonly account: AccountInstance;
  masterEnabled: boolean = false;
  stickerAnimEnabled: boolean = true;
  chatAnimEnabled: boolean = true;
  batteryThresholdPct: number = 15;

  constructor(account: AccountInstance) {
    this.account = account;
    this.masterEnabled = this.account.storage.getBoolean('lite', 'master', false);
    this.batteryThresholdPct = this.account.storage.getNumber('lite', 'threshold', 15);
  }

  setBatteryThreshold(pct: number): number {
    const clamped = Math.max(5, Math.min(100, pct));
    this.batteryThresholdPct = clamped;
    this.account.storage.putNumber('lite', 'threshold', clamped);
    return clamped;
  }

  evaluateBatteryLevel(currentPct: number): boolean {
    const autoLite = currentPct <= this.batteryThresholdPct;
    this.masterEnabled = autoLite;
    this.stickerAnimEnabled = !autoLite;
    this.chatAnimEnabled = !autoLite;
    return autoLite;
  }

  toggleMaster(enabled: boolean): void {
    this.masterEnabled = enabled;
    this.stickerAnimEnabled = !enabled;
    this.chatAnimEnabled = !enabled;
    this.account.storage.putBoolean('lite', 'master', enabled);
  }
}
