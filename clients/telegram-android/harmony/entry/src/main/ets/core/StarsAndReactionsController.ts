import { AccountInstance } from './AccountInstance';

export interface StarTransactionRecord {
  id: string;
  amount: number;
  incoming: boolean;
}

export class StarsAndReactionsController {
  private readonly account: AccountInstance;
  starsBalance: number = 0;
  transactions: StarTransactionRecord[] = [];
  postStarCount: number = 0;
  anonymousTopSenders: boolean = false;

  constructor(account: AccountInstance) {
    this.account = account;
    this.starsBalance = this.account.storage.getNumber('stars', 'balance', 0);
    this.postStarCount = this.account.storage.getNumber('stars', 'post_count', 0);
  }

  loadLedger(balance: number, txs: StarTransactionRecord[], shouldFail: boolean = false): boolean {
    if (shouldFail) {
      return false;
    }
    this.starsBalance = balance;
    const seen = new Set<string>();
    const dedup: StarTransactionRecord[] = [];
    for (let i = 0; i < txs.length; i++) {
      if (!seen.has(txs[i].id)) {
        seen.add(txs[i].id);
        dedup.push(txs[i]);
      }
    }
    this.transactions = dedup;
    this.persist();
    return true;
  }

  sendStarReaction(amount: number, anonymous: boolean, confirm: boolean, shouldFail: boolean = false): boolean {
    if (!confirm || amount <= 0 || amount > this.starsBalance || shouldFail) {
      return false;
    }
    this.starsBalance -= amount;
    this.postStarCount += amount;
    this.anonymousTopSenders = anonymous;
    this.persist();
    return true;
  }

  private persist(): void {
    this.account.storage.putNumber('stars', 'balance', this.starsBalance);
    this.account.storage.putNumber('stars', 'post_count', this.postStarCount);
  }
}
