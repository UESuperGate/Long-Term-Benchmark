export class TelegramWebTabsBridge {
  openTabsCount: number = 0;

  syncCount(count: number): void {
    this.openTabsCount = count;
  }
}
