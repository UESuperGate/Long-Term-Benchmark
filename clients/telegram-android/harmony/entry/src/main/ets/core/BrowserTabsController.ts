import { AccountInstance } from './AccountInstance';

export interface CollapsedBrowserTab {
  id: string;
  url: string;
  title: string;
}

export class BrowserTabsController {
  private readonly account: AccountInstance;
  collapsedTabs: CollapsedBrowserTab[] = [];
  historyUrls: string[] = [];
  bookmarks: string[] = [];

  constructor(account: AccountInstance) {
    this.account = account;
    const hRaw = this.account.storage.getJson('browser', 'history');
    if (hRaw !== null) {
      this.historyUrls = JSON.parse(hRaw) as string[];
    }
    const bRaw = this.account.storage.getJson('browser', 'bookmarks');
    if (bRaw !== null) {
      this.bookmarks = JSON.parse(bRaw) as string[];
    }
  }

  collapseTab(tab: CollapsedBrowserTab): void {
    this.collapsedTabs.push(tab);
  }

  closeAllTabs(): void {
    this.collapsedTabs = [];
  }

  visitUrl(url: string): boolean {
    if (url.indexOf('http') !== 0) {
      return false;
    }
    const next: string[] = [url];
    for (let i = 0; i < this.historyUrls.length; i++) {
      if (this.historyUrls[i] !== url) {
        next.push(this.historyUrls[i]);
      }
    }
    this.historyUrls = next;
    this.persist();
    return true;
  }

  addBookmark(url: string): void {
    if (this.bookmarks.indexOf(url) < 0) {
      this.bookmarks.push(url);
      this.persist();
    }
  }

  clearHistory(confirm: boolean): boolean {
    if (!confirm) {
      return false;
    }
    this.historyUrls = [];
    this.persist();
    return true;
  }

  private persist(): void {
    this.account.storage.putJson('browser', 'history', JSON.stringify(this.historyUrls));
    this.account.storage.putJson('browser', 'bookmarks', JSON.stringify(this.bookmarks));
  }
}
