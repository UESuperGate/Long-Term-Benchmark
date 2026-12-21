import { AccountInstance } from './AccountInstance';

export interface SavedMessageRecord {
  id: number;
  originPeer: string;
  tag: string;
  text: string;
}

export class SavedMessagesController {
  private readonly account: AccountInstance;
  items: SavedMessageRecord[] = [];
  activeTagFilter: string = '';
  previewQuoteEnabled: boolean = true;

  constructor(account: AccountInstance) {
    this.account = account;
    const raw = this.account.storage.getJson('saved', 'items');
    if (raw !== null) {
      this.items = JSON.parse(raw) as SavedMessageRecord[];
    }
  }

  addSavedMessage(item: SavedMessageRecord): void {
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].id === item.id) {
        return;
      }
    }
    this.items.push(item);
    this.account.storage.putJson('saved', 'items', JSON.stringify(this.items));
  }

  filterByTag(tag: string): SavedMessageRecord[] {
    this.activeTagFilter = tag;
    if (tag.length === 0) {
      return this.items.slice();
    }
    const out: SavedMessageRecord[] = [];
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].tag === tag) {
        out.push(this.items[i]);
      }
    }
    return out;
  }
}
