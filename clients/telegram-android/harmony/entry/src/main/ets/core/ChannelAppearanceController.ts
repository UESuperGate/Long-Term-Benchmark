import { AccountInstance } from './AccountInstance';
import { ChannelBoostsController } from './ChannelBoostsController';

export class ChannelAppearanceController {
  private readonly account: AccountInstance;
  private readonly boosts: ChannelBoostsController;
  channelColors: Map<string, number> = new Map<string, number>();

  constructor(account: AccountInstance, boosts: ChannelBoostsController) {
    this.account = account;
    this.boosts = boosts;
    const raw = this.account.storage.getString('channel_ui', 'colors');
    if (raw !== null && raw.length > 0) {
      const parts = raw.split(';');
      for (let i = 0; i < parts.length; i++) {
        const kv = parts[i].split('=');
        if (kv.length === 2) {
          this.channelColors.set(kv[0], Number(kv[1]));
        }
      }
    }
  }

  setChannelAppearance(channelId: string, colorIdx: number, requiredLevel: number, isAdmin: boolean, shouldFail: boolean = false): boolean {
    if (!isAdmin || shouldFail) {
      return false;
    }
    if (this.boosts.boostLevel(channelId) < requiredLevel) {
      return false;
    }
    this.channelColors.set(channelId, colorIdx);
    const pairs: string[] = [];
    this.channelColors.forEach((v: number, k: string) => pairs.push(`${k}=${v}`));
    this.account.storage.putString('channel_ui', 'colors', pairs.join(';'));
    return true;
  }
}
