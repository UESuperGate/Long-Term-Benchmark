@ObservedV2
export class PagesPageViewModel {
  @Trace selectedTab: number = 0;
  @Trace searching: boolean = false;
  @Trace query: string = '';
  // TODO(data-layer): Load pages, author permissions, and refresh state from the selected site.
  selectTab(index: number): void { this.selectedTab = index; }
  toggleSearch(): void { this.searching = !this.searching; if (!this.searching) { this.query = ''; } }
  setQuery(value: string): void { this.query = value; }
}
