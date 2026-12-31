export interface ParentSearchPageItem {
  id: number
  title: string
}

import { LocalPostsListRepository } from '../../posts/repository/LocalPostsListRepository';

@ObservedV2
export class PageParentSearchPageViewModel {
  @Trace pages: ParentSearchPageItem[] = []
  @Trace query: string = ''
  @Trace selectedId: number = 0
  private localSiteId: number = 0;

  setSiteLocalId(localId: number): void {
    this.localSiteId = localId;
    void this.reload();
  }

  async reload(): Promise<void> {
    const rows = await LocalPostsListRepository.listPages(this.localSiteId, '');
    this.pages = rows.map((row) => ({ id: row.localId, title: row.title }));
  }

  results(): ParentSearchPageItem[] {
    const query = this.query.toLocaleLowerCase()
    if (query.length === 0) return []
    return this.pages.filter((page: ParentSearchPageItem) =>
      page.id !== 0 && page.title.toLocaleLowerCase().includes(query))
  }

  select(id: number): void {
    this.selectedId = id
  }
}
