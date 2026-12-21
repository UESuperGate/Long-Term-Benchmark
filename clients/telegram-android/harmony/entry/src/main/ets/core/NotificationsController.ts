import { AccountInstance } from './AccountInstance';

export interface RingtoneEntry {
  id: string;
  title: string;
  durationSec: number;
  sizeBytes: number;
}

export interface BillingTier {
  id: string;
  title: string;
  priceLabel: string;
}

export class NotificationsController {
  private readonly account: AccountInstance;
  globalAutoDeleteDays: number = 0;
  topicMuteOverrides: Map<string, boolean> = new Map<string, boolean>();
  ringtones: RingtoneEntry[] = [];
  assignedRingtoneId: string = 'default';
  billingCatalog: BillingTier[] = [];
  pendingPurchase: boolean = false;

  constructor(account: AccountInstance) {
    this.account = account;
    this.restore();
  }

  setGlobalAutoDelete(days: number, save: boolean, shouldFail: boolean = false): boolean {
    if (!save || days < 0 || days > 365 || shouldFail) {
      return false;
    }
    this.globalAutoDeleteDays = days;
    this.account.storage.putNumber('notif', 'autodelete_days', days);
    return true;
  }

  setTopicMute(chatId: string, topicId: number, muted: boolean): boolean {
    this.topicMuteOverrides.set(`${chatId}:${topicId}`, muted);
    return true;
  }

  uploadRingtone(item: RingtoneEntry): boolean {
    if (item.durationSec > 5 || item.sizeBytes > 307200) {
      return false;
    }
    this.ringtones.push(item);
    this.assignedRingtoneId = item.id;
    this.persistRingtones();
    return true;
  }

  deleteRingtone(id: string): boolean {
    const next: RingtoneEntry[] = [];
    let removed = false;
    for (let i = 0; i < this.ringtones.length; i++) {
      if (this.ringtones[i].id === id) {
        removed = true;
      } else {
        next.push(this.ringtones[i]);
      }
    }
    this.ringtones = next;
    if (removed && this.assignedRingtoneId === id) {
      this.assignedRingtoneId = 'default';
    }
    this.persistRingtones();
    return removed;
  }

  loadBillingProducts(catalog: BillingTier[]): boolean {
    this.billingCatalog = catalog.slice();
    return true;
  }

  executeBillingFlow(confirm: boolean, shouldFail: boolean = false): boolean {
    this.pendingPurchase = true;
    if (!confirm || shouldFail) {
      this.pendingPurchase = false;
      return false;
    }
    this.pendingPurchase = false;
    this.account.isPremium = true;
    return true;
  }

  private persistRingtones(): void {
    this.account.storage.putJson('notif', 'ringtones', JSON.stringify(this.ringtones));
    this.account.storage.putString('notif', 'ringtone_id', this.assignedRingtoneId);
  }

  private restore(): void {
    this.globalAutoDeleteDays = this.account.storage.getNumber('notif', 'autodelete_days', 0);
    const rRaw = this.account.storage.getJson('notif', 'ringtones');
    if (rRaw !== null) {
      this.ringtones = JSON.parse(rRaw) as RingtoneEntry[];
    }
    const rid = this.account.storage.getString('notif', 'ringtone_id');
    if (rid !== null) {
      this.assignedRingtoneId = rid;
    }
  }
}
