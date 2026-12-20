import { Article, PageRef, ReadingList, SavedPage, pageKey, titleSort, articleDisplayTitle } from './WikiModel';
import { Library } from './Library';
import { MediaWiki, WikiNetworkError } from './MediaWiki';

/** r/50603 Save Article sheet application body (app/readinglist +8 Compose / sheet / ViewModel). */

export const MAX_READING_LISTS_LIMIT = 100;
export const MAX_READING_LIST_ARTICLE_LIMIT = 5000;

export type SavedTab = 'ALL_ARTICLES' | 'COLLECTIONS';
export type SavedArticleFilter = 'ALL_ARTICLES' | 'NOT_IN_COLLECTION';

export type SaveArticleSheetEvent =
  | { kind: 'dismiss' }
  | { kind: 'show_unsave_confirmation'; listIds: number[] }
  | { kind: 'article_removed_from_all' }
  | { kind: 'show_create_collection'; existingTitles: string[] }
  | { kind: 'list_limit_reached' }
  | { kind: 'article_added_to_collection'; listId: number }
  | { kind: 'article_removed_from_collection'; listId: number }
  | { kind: 'collection_article_limit_reached'; listId: number };

export interface SaveArticleUiModel {
  title: string;
  description: string;
  thumbUrl: string;
  isSaved: boolean;
}

export interface SaveCollectionUiModel {
  id: number;
  title: string;
  totalPages: number;
  thumbUrl: string;
  containsArticle: boolean;
}

export interface SaveArticleSheetUiState {
  article: SaveArticleUiModel;
  collections: SaveCollectionUiModel[];
}

export interface ReadingListWithPages {
  list: ReadingList;
  pages: SavedPage[];
}

export interface RedirectResolver {
  resolve(page: Article): Promise<Article>;
}

export class IdentityRedirectResolver implements RedirectResolver {
  async resolve(page: Article): Promise<Article> {
    return page;
  }
}

/** Frozen r/50603 resolves redirects before saving, tolerating transport loss only. */
export class MediaWikiRedirectResolver implements RedirectResolver {
  constructor(private api: MediaWiki) {}
  async resolve(page: Article): Promise<Article> {
    try {
      return await this.api.pageInfo(page);
    } catch (error) {
      if (error instanceof WikiNetworkError && error.status === 0) return page;
      throw error;
    }
  }
}

export function sameArticle(left: PageRef, right: PageRef): boolean {
  return pageKey(left) === pageKey(right);
}

export function listsWithPages(library: Library): ReadingListWithPages[] {
  const state = library.snapshot();
  return state.lists.map((list) => ({
    list,
    pages: state.saved.filter((page) => page.listId === list.id)
  }));
}

export function buildSaveArticleSheetUiState(relations: ReadingListWithPages[], article: Article): SaveArticleSheetUiState {
  const isSaved = relations.some((relation) => relation.pages.some((page) => sameArticle(page.page, article)));
  const collections = relations
    .filter((relation) => relation.list.id !== 0)
    .slice()
    .sort((a, b) => (b.list.modified - a.list.modified) || (b.list.id - a.list.id))
    .map((relation) => ({
      id: relation.list.id,
      title: relation.list.title,
      totalPages: relation.pages.length,
      thumbUrl: relation.pages.find((page) => !!page.page.thumbnail)?.page.thumbnail || '',
      containsArticle: relation.pages.some((page) => sameArticle(page.page, article))
    }));
  return {
    article: {
      title: articleDisplayTitle(article),
      description: article.description || '',
      thumbUrl: article.thumbnail || '',
      isSaved
    },
    collections
  };
}

/** Android ReadingListsViewModel Saved tab / filter rows (application body portion). */
export function filterSavedArticles(
  relations: ReadingListWithPages[],
  filter: SavedArticleFilter,
  query: string = ''
): SavedPage[] {
  const byKey = new Map<string, SavedPage>();
  relations.forEach((relation) => {
    relation.pages.forEach((page) => {
      const key = pageKey(page.page);
      if (!byKey.has(key)) byKey.set(key, page);
    });
  });
  let pages = Array.from(byKey.values());
  if (filter === 'NOT_IN_COLLECTION') {
    const inCustom = new Set<string>();
    relations.filter((relation) => relation.list.id !== 0).forEach((relation) => {
      relation.pages.forEach((page) => inCustom.add(pageKey(page.page)));
    });
    pages = pages.filter((page) => !inCustom.has(pageKey(page.page)));
  }
  const needle = titleSort(query);
  if (!needle) return pages;
  return pages.filter((page) => {
    return titleSort(articleDisplayTitle(page.page)).includes(needle);
  });
}

export function filterCollections(
  relations: ReadingListWithPages[],
  query: string = ''
): ReadingListWithPages[] {
  const collections = relations.filter((relation) => relation.list.id !== 0);
  const needle = titleSort(query);
  if (!needle) return collections;
  return collections.filter((relation) => {
    return titleSort(relation.list.title || '').includes(needle);
  });
}

export class SaveArticleSheetController {
  private article: Article;
  private lastEvent: SaveArticleSheetEvent | null = null;
  private closed: boolean = false;

  constructor(
    private library: Library,
    article: Article,
    private redirect: RedirectResolver = new IdentityRedirectResolver()
  ) {
    this.article = article;
  }

  event(): SaveArticleSheetEvent | null {
    return this.lastEvent;
  }

  takeEvent(): SaveArticleSheetEvent | null {
    const event = this.lastEvent;
    this.lastEvent = null;
    return event;
  }

  uiState(): SaveArticleSheetUiState {
    return buildSaveArticleSheetUiState(listsWithPages(this.library), this.article);
  }

  currentArticle(): Article {
    return this.article;
  }

  close(): void { this.closed = true; }

  /** Android SaveArticleSheetViewModel.init → saveArticle (default-list if absent). */
  async open(): Promise<SaveArticleSheetUiState> {
    const resolved = await this.redirect.resolve(this.article);
    // Android cancels ViewModel initialization when its sheet is destroyed.
    // A late metadata response must not save after dismissal or replacement.
    if (this.closed) return this.uiState();
    this.article = resolved;
    const state = this.library.snapshot();
    const exists = state.saved.some((page) => sameArticle(page.page, this.article));
    if (!exists) await this.library.save(this.article, 0, () => !this.closed);
    return this.uiState();
  }

  private containingListIds(): number[] {
    return this.library.snapshot().saved
      .filter((page) => sameArticle(page.page, this.article))
      .map((page) => page.listId);
  }

  async toggleSaved(): Promise<SaveArticleSheetEvent> {
    const lists = this.containingListIds();
    if (!lists.length) {
      await this.library.save(this.article, 0);
      this.lastEvent = { kind: 'dismiss' };
      return this.lastEvent;
    }
    if (lists.some((id) => id !== 0)) {
      this.lastEvent = { kind: 'show_unsave_confirmation', listIds: lists.slice() };
      return this.lastEvent;
    }
    await this.removeFromLists(lists);
    this.lastEvent = { kind: 'dismiss' };
    return this.lastEvent;
  }

  async confirmUnsave(listIds: number[]): Promise<SaveArticleSheetEvent> {
    await this.removeFromLists(listIds);
    this.lastEvent = { kind: 'article_removed_from_all' };
    return this.lastEvent;
  }

  async requestNewCollection(): Promise<SaveArticleSheetEvent> {
    // Frozen getListsWithoutContents is SELECT * FROM ReadingList, including Saved.
    const lists = this.library.snapshot().lists;
    if (lists.length >= MAX_READING_LISTS_LIMIT) {
      this.lastEvent = { kind: 'list_limit_reached' };
      return this.lastEvent;
    }
    this.lastEvent = {
      kind: 'show_create_collection',
      existingTitles: lists.map((list) => list.title)
    };
    return this.lastEvent;
  }

  async createCollection(title: string, description: string = ''): Promise<SaveArticleSheetEvent> {
    await this.library.createList(title, description);
    const created = this.library.snapshot().lists.find((list) => list.id !== 0 && list.title === title.trim());
    if (!created) throw new Error('List not found');
    await this.library.save(this.article, created.id);
    this.lastEvent = { kind: 'article_added_to_collection', listId: created.id };
    return this.lastEvent;
  }

  async toggleInCollection(collectionId: number): Promise<SaveArticleSheetEvent | undefined> {
    if (collectionId === 0) throw new Error('Use the default-list save control');
    // A queued row click can outlive deletion by sync or another window.
    // Frozen ViewModel returns without emitting an event in this case.
    if (!this.library.snapshot().lists.some((list) => list.id === collectionId)) return undefined;
    const pages = this.library.saved(collectionId);
    const existing = pages.find((page) => sameArticle(page.page, this.article));
    if (existing) {
      await this.library.unsave(this.article, collectionId);
      this.lastEvent = { kind: 'article_removed_from_collection', listId: collectionId };
      return this.lastEvent;
    }
    if (pages.length >= MAX_READING_LIST_ARTICLE_LIMIT) {
      this.lastEvent = { kind: 'collection_article_limit_reached', listId: collectionId };
      return this.lastEvent;
    }
    await this.library.save(this.article, collectionId);
    this.lastEvent = { kind: 'article_added_to_collection', listId: collectionId };
    return this.lastEvent;
  }

  private async removeFromLists(listIds: number[]): Promise<void> {
    for (const listId of listIds) {
      await this.library.unsave(this.article, listId);
    }
  }
}
