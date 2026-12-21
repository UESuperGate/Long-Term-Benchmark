import { AccountInstance } from './AccountInstance';

export class ChannelBoostsController {
  private readonly account: AccountInstance;
  channelBoosts: Map<string, number> = new Map<string, number>();
  availableBoostSlots: number = 2;
  slotCooldownActive: boolean = false;
  activeGiveaways: number = 0;

  constructor(account: AccountInstance) {
    this.account = account;
    this.restore();
  }

  boostChannel(channelId: string, shouldFail: boolean = false): boolean {
    if (this.availableBoostSlots <= 0 || this.slotCooldownActive || shouldFail) {
      return false;
    }
    const cur = this.channelBoosts.get(channelId);
    this.channelBoosts.set(channelId, (cur !== undefined ? cur : 0) + 1);
    this.availableBoostSlots -= 1;
    this.slotCooldownActive = true;
    this.persist();
    return true;
  }

  boostLevel(channelId: string): number {
    const cnt = this.channelBoosts.get(channelId);
    return cnt !== undefined ? cnt : 0;
  }

  launchGiveaway(channelId: string, giftCount: number, confirm: boolean, shouldFail: boolean = false): boolean {
    if (!confirm || shouldFail || giftCount <= 0) {
      return false;
    }
    this.activeGiveaways += 1;
    const prev = this.channelBoosts.get(channelId);
    this.channelBoosts.set(channelId, (prev !== undefined ? prev : 0) + giftCount * 4);
    this.persist();
    return true;
  }

  private persist(): void {
    const pairs: string[] = [];
    this.channelBoosts.forEach((v: number, k: string) => pairs.push(`${k}=${v}`));
    this.account.storage.putString('boosts', 'counts', pairs.join(';'));
    this.account.storage.putNumber('boosts', 'slots', this.availableBoostSlots);
    this.account.storage.putNumber('boosts', 'giveaways', this.activeGiveaways);
  }

  private restore(): void {
    const bRaw = this.account.storage.getString('boosts', 'counts');
    if (bRaw !== null && bRaw.length > 0) {
      this.channelBoosts.clear();
      const parts = bRaw.split(';');
      for (let i = 0; i < parts.length; i++) {
        const kv = parts[i].split('=');
        if (kv.length === 2) {
          this.channelBoosts.set(kv[0], Number(kv[1]));
        }
      }
    }
    this.availableBoostSlots = this.account.storage.getNumber('boosts', 'slots', 2);
    this.activeGiveaways = this.account.storage.getNumber('boosts', 'giveaways', 0);
  }
}
