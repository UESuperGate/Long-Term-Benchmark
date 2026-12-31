export interface SearchListPageItem {
  localId: number
  title: string
  group: string
}

@ObservedV2
export class SearchListPageViewModel {
  @Trace query: string = ''
  @Trace items: SearchListPageItem[] = []
  @Trace hasResult: boolean = false
  private localSiteId: number = 0;

  setSiteLocalId(localId: number): void {
    this.localSiteId = localId;
  }

  async applyQuery(value: string): Promise<void> {
    this.query = value;
    const { LocalPostsListRepository } = await import('../../posts/repository/LocalPostsListRepository');
    const pages = await LocalPostsListRepository.listPages(this.localSiteId, value);
    this.items = pages.map((page) => ({ localId: page.localId, title: page.title, group: 'pages' }));
    this.hasResult = this.items.length > 0;
  }

  emptyForQuery(): boolean {
    return this.query.trim().length > 0 && !this.hasResult;
  }
}
