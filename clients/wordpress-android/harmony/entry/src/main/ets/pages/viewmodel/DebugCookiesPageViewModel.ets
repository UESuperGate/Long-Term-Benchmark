export interface DebugCookieRow {
  key: string;
  host: string;
  name: string;
  value: string;
}

@ObservedV2
export class DebugCookiesPageViewModel {
  @Trace host: string = '';
  @Trace name: string = '';
  @Trace value: string = '';
  // TODO(data-layer): hydrate persisted debug cookies and synchronize HTTP and WebView cookie stores.
  @Trace items: DebugCookieRow[] = [];

  setCookie(): void {
    if (!this.host.trim() || !this.name.trim()) return;
    const row: DebugCookieRow = { key: this.host + '_' + this.name, host: this.host, name: this.name, value: this.value };
    this.items = [...this.items.filter((item: DebugCookieRow) => item.key !== row.key), row]
      .sort((a: DebugCookieRow, b: DebugCookieRow) => a.key.localeCompare(b.key));
  }

  selectCookie(row: DebugCookieRow): void {
    this.host = row.host;
    this.name = row.name;
    this.value = row.value;
  }

  deleteCookie(row: DebugCookieRow): void {
    this.items = this.items.filter((item: DebugCookieRow) => item.key !== row.key);
  }
}
