import { LocalPostsListRepository, PostListRow } from '../repository/LocalPostsListRepository';
import { EditorLauncher } from '../../editor/EditorLauncher';

@ObservedV2
export class PostRsListPageViewModel {
  @Trace selectedTab: number = 0;
  @Trace searching: boolean = false;
  @Trace searchQuery: string = '';
  @Trace loading: boolean = false;
  @Trace rows: PostListRow[] = [];
  @Trace error: boolean = false;
  private siteLocalId: number = 0;

  setSiteLocalId(localId: number): void {
    this.siteLocalId = localId;
  }

  siteIdForNavigation(): number {
    return this.siteLocalId;
  }

  async reload(): Promise<void> {
    this.loading = true;
    this.error = false;
    try {
      if (this.searching && this.searchQuery.trim().length >= 2) {
        this.rows = await LocalPostsListRepository.search(this.siteLocalId, this.searchQuery);
      } else {
        this.rows = await LocalPostsListRepository.listForTab(this.siteLocalId, this.selectedTab);
      }
    } catch (_) {
      this.error = true;
      this.rows = [];
    } finally {
      this.loading = false;
    }
  }

  selectTab(index: number): void {
    this.selectedTab = index;
    this.reload();
  }

  startSearch(): void {
    this.searching = true;
    this.searchQuery = '';
    this.rows = [];
  }

  stopSearch(): void {
    this.searching = false;
    this.searchQuery = '';
    this.reload();
  }

  setSearchQuery(value: string): void {
    this.searchQuery = value;
    if (value.trim().length >= 2 || value.length === 0) {
      this.reload();
    }
  }

  async resolveCreateEditorRoute(): Promise<string> {
    return await EditorLauncher.resolveEditorRoute({
      siteLocalId: this.siteLocalId,
      isNewPost: true
    });
  }
}