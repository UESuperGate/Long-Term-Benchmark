@ObservedV2
export class PagesRsListPageViewModel {
  @Trace selectedTab: number = 0;
  @Trace searching: boolean = false;
  @Trace query: string = '';

  closeSearch(): void {
    this.searching = false;
    this.query = '';
  }
}
