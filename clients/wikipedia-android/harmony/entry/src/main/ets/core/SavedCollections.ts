import { Library } from './Library';
import { ReadingList, SavedPage, pageKey, titleSort, articleDisplayTitle } from './WikiModel';
import { SavedTab, SavedArticleFilter, listsWithPages, filterSavedArticles, filterCollections } from './SaveArticleSheet';

export const SAVED_SEARCH_DEBOUNCE_MS = 150;
export interface SavedCollectionsState {
  tab: SavedTab;
  filter: SavedArticleFilter;
  query: string;
  pages: SavedPage[];
  collections: ReadingList[];
  sort: number;
}

/** r/50603 Saved content state. Each read rebuilds from the current durable library. */
export class SavedCollectionsController {
  private tab: SavedTab = 'ALL_ARTICLES';
  private filter: SavedArticleFilter = 'ALL_ARTICLES';
  private query: string = '';
  private pendingQuery: string = '';
  private due: number = 0;
  private hasContentEmission: boolean = false;
  constructor(private library: Library, private now: () => number = () => Date.now()) {}
  selectTab(tab: SavedTab): void { this.tab = tab; }
  selectFilter(filter: SavedArticleFilter): void { this.filter = filter; }
  search(query: string): void {
    this.pendingQuery = query;
    this.due = query.length ? this.now() + SAVED_SEARCH_DEBOUNCE_MS : 0;
    if (!query.length) this.query = '';
  }
  async sort(mode: number): Promise<void> {
    await this.library.readingSort(mode, this.tab === 'ALL_ARTICLES');
  }
  state(): SavedCollectionsState {
    if (this.now() >= this.due) {
      this.query = this.pendingQuery;
      this.hasContentEmission = true;
    }
    const snapshot = this.library.snapshot();
    const sort = this.tab === 'ALL_ARTICLES' ? snapshot.readingPageSort || 0 : snapshot.readingListSort || 0;
    // uiState starts empty until its first debounced content emission. Once
    // subscribed, a new query keeps the previously emitted projection warm.
    if (!this.hasContentEmission) {
      return {tab:this.tab, filter:this.filter, query:this.query, pages:[], collections:[], sort};
    }
    const relations = listsWithPages(this.library);
    const pages = this.tab === 'ALL_ARTICLES' ? filterSavedArticles(relations, this.filter, this.query) : [];
    const collections = this.tab === 'COLLECTIONS' ? filterCollections(relations, this.query).map((value) => value.list) : [];
    // Searching preserves database iteration order, as buildSearchRows does upstream.
    if (!this.query) {
      pages.sort((a, b) => this.compare(articleDisplayTitle(a.page), articleDisplayTitle(b.page), a.modified, b.modified, sort));
      collections.sort((a, b) => this.compare(a.title, b.title, a.modified, b.modified, sort));
    }
    return {tab:this.tab, filter:this.filter, query:this.query, pages, collections, sort};
  }
  visiblePageKeys(): string[] { return this.state().pages.map((value) => pageKey(value.page)); }
  private compare(left: string, right: string, leftTime: number, rightTime: number, mode: number): number {
    if (mode === 2 || mode === 3) return (rightTime - leftTime) * (mode === 2 ? 1 : -1);
    const a = titleSort(left), b = titleSort(right);
    return (a < b ? -1 : a > b ? 1 : 0) * (mode === 1 ? -1 : 1);
  }
}
