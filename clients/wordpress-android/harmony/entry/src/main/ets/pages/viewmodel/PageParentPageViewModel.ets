import { LocalPostsListRepository } from '../../posts/repository/LocalPostsListRepository';
import { ParentSearchPageItem } from './PageParentSearchPageViewModel'

@ObservedV2
export class PageParentPageViewModel {
  @Trace selectedParentId: number = 0
  @Trace initialParentId: number = 0
  @Trace searchExpanded: boolean = false
  @Trace query: string = ''
  @Trace pages: ParentSearchPageItem[] = []
  private localSiteId: number = 0;

  setSiteLocalId(localId: number, initialParentId: number): void {
    this.localSiteId = localId;
    this.initialParentId = initialParentId;
    this.selectedParentId = initialParentId;
    this.reloadPages();
  }

  async reloadPages(): Promise<void> {
    const rows = await LocalPostsListRepository.listPages(this.localSiteId, this.query);
    this.pages = rows.map((row) => ({ localId: row.localId, title: row.title, level: 0 }));
  }

  selectParent(id: number): void {
    this.selectedParentId = id
  }

  selectTopLevel(): void {
    this.selectedParentId = 0
  }

  openSearch(): void {
    this.query = ''
    this.searchExpanded = true
  }

  closeSearch(): void {
    this.query = ''
    this.searchExpanded = false
    this.reloadPages();
  }

  setQuery(value: string): void {
    this.query = value;
    this.reloadPages();
  }

  canSave(): boolean {
    return !this.searchExpanded && this.selectedParentId !== this.initialParentId
  }
}
