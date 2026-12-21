import { AccountInstance } from './AccountInstance';

export interface CollectibleGift {
  id: string;
  priceStars: number;
  limitedRemaining: number;
  visibleOnProfile: boolean;
}

export class GiftsAndVideoController {
  private readonly account: AccountInstance;
  giftCatalog: CollectibleGift[] = [];
  profileGifts: CollectibleGift[] = [];
  availableQualities: string[] = ['auto', '480p', '720p', '1080p'];
  preferredQuality: string = 'auto';
  playbackSpeed: number = 1.0;

  constructor(account: AccountInstance) {
    this.account = account;
    const gRaw = this.account.storage.getJson('gifts', 'profile');
    if (gRaw !== null) {
      this.profileGifts = JSON.parse(gRaw) as CollectibleGift[];
    }
    const q = this.account.storage.getString('video', 'quality');
    if (q !== null) {
      this.preferredQuality = q;
    }
    this.playbackSpeed = this.account.storage.getNumber('video', 'speed', 1.0);
  }

  sendGift(giftId: string, userStars: number, confirm: boolean, shouldFail: boolean = false): boolean {
    if (!confirm || shouldFail) {
      return false;
    }
    for (let i = 0; i < this.giftCatalog.length; i++) {
      const g = this.giftCatalog[i];
      if (g.id === giftId) {
        if (g.limitedRemaining === 0 || userStars < g.priceStars) {
          return false;
        }
        if (g.limitedRemaining > 0) {
          g.limitedRemaining -= 1;
        }
        this.profileGifts.push({
          id: g.id,
          priceStars: g.priceStars,
          limitedRemaining: g.limitedRemaining,
          visibleOnProfile: true,
        });
        this.account.storage.putJson('gifts', 'profile', JSON.stringify(this.profileGifts));
        return true;
      }
    }
    return false;
  }

  toggleGiftVisibility(giftId: string, visible: boolean): boolean {
    for (let i = 0; i < this.profileGifts.length; i++) {
      if (this.profileGifts[i].id === giftId) {
        this.profileGifts[i].visibleOnProfile = visible;
        this.account.storage.putJson('gifts', 'profile', JSON.stringify(this.profileGifts));
        return true;
      }
    }
    return false;
  }

  selectVideoQuality(quality: string, speed: number): boolean {
    if (this.availableQualities.indexOf(quality) < 0) {
      return false;
    }
    this.preferredQuality = quality;
    this.playbackSpeed = speed;
    this.account.storage.putString('video', 'quality', quality);
    this.account.storage.putNumber('video', 'speed', speed);
    return true;
  }
}
