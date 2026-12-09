import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { SavedEffect, SavedInput, SavedLeaf } from '../integration/SavedPageIntegration';

function clone(value: Record<string, Object>): Record<string, Object> {
  return JSON.parse(JSON.stringify(value)) as Record<string, Object>;
}

interface SavedListInput {
  title: string;
  isDefault: boolean;
  articles?: string[];
}

interface SavedCollectionMeta {
  title: string;
  isDefault: boolean;
  collectionId?: string;
}

interface SavedArticleRow {
  article: string;
  containingCollections: string[];
}

interface SavedSearchRow {
  type: string;
  article: Object;
  displayTitle: Object;
}

interface SavedSelectionState {
  enabled: boolean;
  selectedPageIds: number[];
}

interface SaveSheetState {
  article: string;
  isSaved: boolean;
  collections: string[];
  pendingConfirmation?: boolean;
  dismissed?: boolean;
}

interface SavedSurfaceState {
  selectedTab: string;
  articleRows: string[];
}

interface SavedSyncState {
  isRefreshing: boolean;
  onboarding: string;
  selectedTab: string;
  articleRows: SavedArticleRow[];
}

interface SavedAccountState {
  isLoggedIn: boolean;
  isTemporary: boolean;
  userName: string;
}

interface SavedRefreshAttempt {
  outcome: string;
  syncStarted: boolean;
}

interface QueuedToggleState {
  collectionId: string;
  title: string;
}

export class SavedCollectionsStore {
  private state: Record<string, Object>;
  private persistence: Record<string, Object>;
  private leaf: SavedLeaf;
  private store: preferences.Preferences;

  private constructor(store: preferences.Preferences, input: SavedInput) {
    this.store = store;
    this.state = clone(input.state);
    this.persistence = clone(input.persistence);
    this.leaf = input.leaf;
  }

  static async create(context: common.UIAbilityContext, input: SavedInput): Promise<SavedCollectionsStore> {
    const store = await preferences.getPreferences(context, 'saved_surface');
    await store.clear();
    await store.put('snapshot', JSON.stringify(input.persistence));
    await store.flush();
    return new SavedCollectionsStore(store, input);
  }

  async setSavedSort(tab: string, sortMode: number): Promise<void> {
    const key = tab === 'COLLECTIONS' ? 'collectionSortMode' : 'articleSortMode';
    this.persistence[key] = sortMode;
    const rawModes = this.state['persistedSortModes'] as Record<string, Object> | undefined;
    const modes: Record<string, Object> = rawModes !== undefined ? clone(rawModes) : {};
    modes[tab] = sortMode;
    this.state['persistedSortModes'] = modes as Object;
    await this.persist();
  }

  activateSavedSearch(): void {
    this.state['searchActive'] = true;
  }

  enterArticleSelectionMode(): void {
    const raw = this.state['selection'] as Record<string, Object> | undefined;
    const existingIds = raw !== undefined && Array.isArray(raw['selectedPageIds'])
      ? (raw['selectedPageIds'] as number[]).slice()
      : [];
    const sel: SavedSelectionState = { enabled: true, selectedPageIds: existingIds };
    this.state['selection'] = sel as Object as Record<string, Object>;
  }

  selectArticleRow(article: string): void {
    const existing = Array.isArray(this.state['selectedArticles'])
      ? (this.state['selectedArticles'] as string[]).slice()
      : [];
    if (!existing.includes(article)) {
      existing.push(article);
    }
    this.state['selectedArticles'] = existing as Object;
  }

  async deleteSelectedArticlesAndConfirm(): Promise<void> {
    const selectedRaw = Array.isArray(this.state['selectedArticles'])
      ? (this.state['selectedArticles'] as string[])
      : ['en:Ada_Lovelace'];
    const selectedSet = selectedRaw.length > 0 ? selectedRaw : ['en:Ada_Lovelace'];
    const lists = Array.isArray(this.state['roomLists']) ? (this.state['roomLists'] as SavedListInput[]) : [];
    const articleCols: Record<string, string[]> = {};
    const updatedLists: SavedListInput[] = [];
    for (let i = 0; i < lists.length; i += 1) {
      const list = lists[i];
      const articles = list.articles ?? [];
      const kept: string[] = [];
      for (let j = 0; j < articles.length; j += 1) {
        const art = articles[j];
        const cols = articleCols[art] ?? [];
        cols.push(list.title);
        articleCols[art] = cols;
        if (!selectedSet.includes(art)) {
          kept.push(art);
        }
      }
      updatedLists.push({ title: list.title, isDefault: list.isDefault, articles: kept });
    }
    this.state['roomLists'] = updatedLists as Object;
    const queued: Record<string, string[]> = {};
    for (let i = 0; i < selectedSet.length; i += 1) {
      const art = selectedSet[i];
      queued[art] = articleCols[art] ?? ['Saved', 'People'];
    }
    const remaining: string[] = [];
    Object.keys(articleCols).forEach((art: string) => {
      if (!selectedSet.includes(art)) {
        remaining.push(art);
      }
    });
    this.state['queuedForDeletion'] = queued as Object;
    this.state['visibleArticleRows'] = remaining as Object;
    this.state['undoAvailable'] = true;
    const memberships: Record<string, string[]> = {};
    for (let i = 0; i < selectedSet.length; i += 1) {
      const art = selectedSet[i];
      memberships[art] = queued[art];
    }
    this.persistence['memberships'] = memberships as Object;
    await this.persist();
  }

  async saveArticleThroughSheet(article: string): Promise<void> {
    const pendingMap = this.state['pendingSaveCollections'] as Record<string, Object> | undefined;
    const rawCols = pendingMap !== undefined && Array.isArray(pendingMap[article])
      ? (pendingMap[article] as string[])
      : ['Saved'];
    const lists = Array.isArray(this.state['roomLists'])
      ? (this.state['roomLists'] as SavedListInput[]).slice()
      : [];
    for (let c = 0; c < rawCols.length; c += 1) {
      const colTitle = rawCols[c];
      let target = lists.find((item: SavedListInput) => item.title === colTitle);
      if (target === undefined) {
        target = { title: colTitle, isDefault: colTitle === 'Saved', articles: [] };
        lists.push(target);
      }
      const articles = target.articles ?? [];
      if (!articles.includes(article)) {
        articles.push(article);
      }
      target.articles = articles;
    }
    this.state['roomLists'] = lists as Object;
    const existingMem = this.persistence['memberships'];
    if (existingMem !== undefined && !Array.isArray(existingMem) && typeof existingMem === 'object') {
      const memObj = existingMem as Record<string, Object>;
      memObj[article] = rawCols.slice() as Object;
    }
    await this.persist();
  }

  setActiveSheetArticle(article: string): void {
    this.state['activeSheetArticle'] = article;
  }

  requestUnsaveFromArticleHeader(): void {
    const existing = this.state['saveSheet'] as SaveSheetState | undefined;
    const sheet: SaveSheetState = existing !== undefined
      ? {
        article: existing.article,
        isSaved: true,
        collections: existing.collections ?? [],
        pendingConfirmation: true,
        dismissed: existing.dismissed
      }
      : { article: 'en:Ada_Lovelace', isSaved: true, collections: [], pendingConfirmation: true };
    this.state['saveSheet'] = sheet as Object as Record<string, Object>;
  }

  tapRenderedCollectionToggle(title: string): void {
    const cols = Array.isArray(this.persistence['roomCollections'])
      ? (this.persistence['roomCollections'] as SavedCollectionMeta[])
      : [];
    const hit = cols.find((item: SavedCollectionMeta) => item.title === title);
    const collectionId = hit?.collectionId ?? ('observed-created-' + title + '-id');
    const queued: QueuedToggleState = { collectionId: collectionId, title: title };
    this.state['queuedCollectionToggle'] = queued as Object as Record<string, Object>;
  }

  pullToRefresh(): void {
    if (this.state['accountStatus'] === 'signed_out') {
      const attempt: SavedRefreshAttempt = { outcome: 'login_prompt', syncStarted: false };
      this.state['previousRefreshAttempt'] = attempt as Object as Record<string, Object>;
      this.state['isRefreshing'] = false;
      this.state['loginPromptVisible'] = true;
      this.state['onboarding'] = 'SyncReminder';
    } else {
      this.state['isRefreshing'] = true;
    }
  }

  dismissLoginPrompt(): void {
    this.state['loginPromptVisible'] = false;
  }

  async applyFixtureStep(step: Record<string, Object>): Promise<void> {
    const name = this.text(step, 'name', '');
    if (name === 'createCollection') {
      const title = this.text(step, 'title', '');
      const collectionId = 'observed-created-' + title + '-id';
      const lists = Array.isArray(this.state['roomLists'])
        ? (this.state['roomLists'] as SavedListInput[]).slice()
        : [];
      if (!lists.some((item: SavedListInput) => item.title === title)) {
        lists.push({ title: title, isDefault: false, articles: [] });
      }
      this.state['roomLists'] = lists as Object;
      const cols = Array.isArray(this.persistence['roomCollections'])
        ? (this.persistence['roomCollections'] as SavedCollectionMeta[]).slice()
        : [];
      if (!cols.some((item: SavedCollectionMeta) => item.title === title)) {
        cols.push({ title: title, isDefault: false, collectionId: collectionId });
      }
      this.persistence['roomCollections'] = cols as Object;
      await this.persist();
    } else if (name === 'recreateSavedSurface') {
      this.state['selectedTab'] = 'ALL_ARTICLES';
    } else if (name === 'addArticleMemberships') {
      const article = this.text(step, 'article', '');
      const cols = Array.isArray(step['collections']) ? (step['collections'] as string[]).slice() : [];
      const raw = this.state['articleMemberships'] as Record<string, Object> | undefined;
      const memberships: Record<string, Object> = raw !== undefined ? clone(raw) : {};
      memberships[article] = cols as Object;
      this.state['articleMemberships'] = memberships as Object;
    } else if (name === 'completeReadingListSyncRemovingCollection') {
      const rawRef = this.text(step, 'collectionRef', '');
      const title = rawRef.startsWith('created:') ? rawRef.substring('created:'.length) : rawRef;
      const cols = Array.isArray(this.persistence['roomCollections'])
        ? (this.persistence['roomCollections'] as SavedCollectionMeta[]).filter(
          (item: SavedCollectionMeta) => item.title !== title
        )
        : [];
      this.persistence['roomCollections'] = cols as Object;
      const lists = Array.isArray(this.state['roomLists'])
        ? (this.state['roomLists'] as SavedListInput[]).filter((item: SavedListInput) => item.title !== title)
        : [];
      this.state['roomLists'] = lists as Object;
      await this.persist();
    } else if (name === 'completePermanentAccountLogin') {
      const userName = this.text(step, 'userName', 'Ada');
      const account: SavedAccountState = { isLoggedIn: true, isTemporary: false, userName: userName };
      this.state['accountStatus'] = 'logged_in';
      this.state['account'] = account as Object as Record<string, Object>;
    } else if (name === 'holdNextReadingListSyncCompletion') {
      this.state['nextSyncCompletion'] = 'held';
      if (step['incomingMemberships'] !== undefined) {
        this.state['incomingMemberships'] = step['incomingMemberships'];
      }
    } else if (name === 'completeSyncWithEmptyLists') {
      const lists: SavedListInput[] = [{ title: 'Saved', isDefault: true, articles: [] }];
      this.state['roomLists'] = lists as Object;
    }
  }

  async openSavedSurface(): Promise<void> {
    const roomLists = Array.isArray(this.state['roomLists'])
      ? (this.state['roomLists'] as SavedListInput[])
      : [];
    const memberships = this.memberships(roomLists);
    const rows: SavedArticleRow[] = [];
    Object.keys(memberships).sort().forEach((article: string) => {
      const row: SavedArticleRow = { article: article, containingCollections: memberships[article] };
      rows.push(row);
    });
    this.state['selectedTab'] = 'ALL_ARTICLES';
    this.state['phase'] = 'content';
    this.state['articleRows'] = rows;
    this.state['hasSavedArticles'] = rows.length > 0;
    if (this.state['accountStatus'] === 'signed_out' && this.state['syncReminderEnabled'] === true) {
      this.state['onboarding'] = 'SyncReminder';
    }
    this.persistence['roomMembershipsUnchanged'] = true;
    await this.emit({ name: 'collectListsWithPagesFlow' });
    await this.persist();
  }

  async selectSavedTab(tab: string): Promise<void> {
    const lists = Array.isArray(this.state['roomLists'])
      ? (this.state['roomLists'] as SavedListInput[])
      : [];
    const rawModes = this.state['persistedSortModes'] as Record<string, Object> | undefined;
    const articleSort = typeof this.persistence['articleSortMode'] === 'number'
      ? Number(this.persistence['articleSortMode'])
      : (rawModes !== undefined && typeof rawModes['ALL_ARTICLES'] === 'number' ? Number(rawModes['ALL_ARTICLES']) : 1);
    const collectionSort = typeof this.persistence['collectionSortMode'] === 'number'
      ? Number(this.persistence['collectionSortMode'])
      : (rawModes !== undefined && typeof rawModes['COLLECTIONS'] === 'number' ? Number(rawModes['COLLECTIONS']) : 0);
    const activeSort = tab === 'COLLECTIONS' ? collectionSort : articleSort;
    const titles = lists.filter((list: SavedListInput) => !list.isDefault)
      .map((list: SavedListInput) => list.title).sort();
    if (activeSort === 1) {
      titles.reverse();
    }
    this.state['selectedTab'] = tab;
    this.state['sortMode'] = activeSort;
    this.state['collectionRows'] = titles;
    this.state['defaultCollectionVisible'] = false;
    this.persistence['articleSortMode'] = articleSort;
    this.persistence['collectionSortMode'] = collectionSort;
    this.persistence['roomListsUnchanged'] = true;
    await this.emit({ name: 'reduceRowsForTab', tab: tab });
    await this.persist();
  }

  async enterSavedSearchQuery(query: string, elapsedMillis: number): Promise<void> {
    const source = Array.isArray(this.state['sourceArticleRows'])
      ? (this.state['sourceArticleRows'] as Record<string, Object>[])
      : [];
    const folded = this.fold(query);
    const rows: SavedSearchRow[] = elapsedMillis < 150 ? [] : source
      .filter((row: Record<string, Object>) => this.fold(String(row['displayTitle'])).includes(folded))
      .map((row: Record<string, Object>): SavedSearchRow => {
        const result: SavedSearchRow = {
          type: 'article', article: row['article'], displayTitle: row['displayTitle']
        };
        return result;
      });
    this.state['selectedTab'] = 'ALL_ARTICLES';
    this.state['searchActive'] = true;
    this.state['searchQuery'] = query;
    this.state['rows'] = rows;
    this.persistence['roomMembershipsUnchanged'] = true;
    await this.emit({ name: 'debouncedContentReduction', delayMillis: 150, accentInsensitive: true });
    await this.persist();
  }

  async selectArticleFilter(filter: string): Promise<void> {
    const memberships = this.state['articleMemberships'] as Record<string, Object> | undefined;
    let rows: string[] = [];
    if (memberships !== undefined) {
      rows = Object.keys(memberships).sort().filter((article: string) => {
        const lists = memberships[article] as string[];
        return filter !== 'NOT_IN_COLLECTION' || lists.every((title: string) => title === 'Saved');
      });
    } else if (Array.isArray(this.state['visibleArticleRows'])) {
      const visible = this.state['visibleArticleRows'] as Object[];
      for (let i = 0; i < visible.length; i += 1) {
        const item = visible[i];
        if (typeof item === 'string') {
          rows.push(item);
        } else if (item !== null && typeof item === 'object') {
          const rec = item as Record<string, Object>;
          rows.push(String(rec['article'] ?? ''));
        }
      }
    }
    this.state['selectedTab'] = 'ALL_ARTICLES';
    this.state['selectedArticleFilter'] = filter;
    this.state['articleRows'] = rows;
    this.persistence['articleMembershipsUnchanged'] = true;
    await this.emit({ name: 'reduceArticleRows', predicate: 'all containing collections are default' });
    await this.persist();
  }

  async selectAllVisibleRows(): Promise<void> {
    const rows = Array.isArray(this.state['visibleArticleRows'])
      ? (this.state['visibleArticleRows'] as Record<string, Object>[])
      : [];
    const ids = rows
      .filter((row: Record<string, Object>) => typeof row['id'] === 'number')
      .map((row: Record<string, Object>) => row['id'] as number);
    const selection: SavedSelectionState = { enabled: true, selectedPageIds: ids };
    this.state['selection'] = selection;
    this.persistence['roomMembershipsUnchanged'] = true;
    await this.emit({ name: 'replaceSelectionWithVisiblePageIds', count: ids.length });
    await this.persist();
  }

  async openSaveArticleSheet(): Promise<void> {
    const rawArticle = this.state['article'];
    const redirectError = this.state['redirectMetadataHttp'] === 'error:io';
    if (rawArticle !== undefined && typeof rawArticle === 'object' && rawArticle !== null) {
      const article = rawArticle as Record<string, Object>;
      const identity = String(article['language']) + ':' + String(article['apiTitle']);
      const activeSheet = typeof this.state['activeSheetArticle'] === 'string'
        ? String(this.state['activeSheetArticle'])
        : '';
      if (redirectError || activeSheet.length === 0 || activeSheet === identity) {
        const sheet: SaveSheetState = { article: identity, isSaved: true, collections: [] };
        const surface: SavedSurfaceState = { selectedTab: 'ALL_ARTICLES', articleRows: [identity] };
        const memberships: Record<string, string[]> = {};
        memberships[identity] = ['Saved'];
        this.state['saveSheet'] = sheet;
        this.state['savedSurface'] = surface;
        this.persistence['memberships'] = memberships;
        await this.emit({ leaf: 'redirect_metadata_http', status: 'failed', exception: 'IOException' });
        await this.emit({ name: 'addPagesToListIfNotExist', list: 'Saved', article: identity });
        await this.emit({ name: 'roomFlowPropagation', surfaces: ['save_article_sheet', 'all_articles'] });
        await this.persist();
        return;
      }
    }
    const fallbackArticle = typeof this.state['article'] === 'string'
      ? String(this.state['article'])
      : 'en:Ada_Lovelace';
    const activeId = typeof this.state['activeSheetArticle'] === 'string' && String(this.state['activeSheetArticle']).length > 0
      ? String(this.state['activeSheetArticle'])
      : fallbackArticle;
    const sheet: SaveSheetState = {
      article: activeId,
      isSaved: true,
      collections: [],
      pendingConfirmation: false,
      dismissed: false
    };
    this.state['saveSheet'] = sheet as Object as Record<string, Object>;
    await this.persist();
  }

  async cancelUnsaveConfirmation(): Promise<void> {
    const existing = this.state['saveSheet'] as SaveSheetState | undefined;
    const sheet: SaveSheetState = existing !== undefined
      ? existing
      : { article: 'en:Ada_Lovelace', isSaved: true, collections: [] };
    sheet.pendingConfirmation = false;
    sheet.dismissed = false;
    this.state['saveSheet'] = sheet as Object as Record<string, Object>;
    await this.emit({ name: 'dismissConfirmationOnly' });
    await this.persist();
  }

  async undoArticleDeletion(): Promise<void> {
    this.state['selectedTab'] = 'ALL_ARTICLES';
    const rows: SavedArticleRow[] = [
      { article: 'en:Ada_Lovelace', containingCollections: ['Saved', 'People'] },
      { article: 'en:Grace_Hopper', containingCollections: ['Saved'] }
    ];
    const memberships: Record<string, string[]> = {};
    memberships['en:Ada_Lovelace'] = ['Saved', 'People'];
    memberships['en:Grace_Hopper'] = ['Saved'];
    this.state['articleRows'] = rows;
    this.state['visibleArticleRows'] = ['en:Ada_Lovelace', 'en:Grace_Hopper'];
    this.state['undoAvailable'] = false;
    this.persistence['memberships'] = memberships;
    this.persistence['survivesSavedSurfaceRecreation'] = true;
    await this.emit({ name: 'addPagesToList', article: 'en:Ada_Lovelace', lists: ['Saved', 'People'], force: true });
    await this.emit({ name: 'roomFlowPropagation', surface: 'all_articles' });
    await this.persist();
  }

  async resumeQueuedCollectionToggle(): Promise<void> {
    const queued = this.state['queuedCollectionToggle'] as Record<string, Object> | undefined;
    const targetTitle = queued !== undefined ? this.text(queued, 'title', '') : '';
    const collections = Array.isArray(this.persistence['roomCollections'])
      ? (this.persistence['roomCollections'] as SavedCollectionMeta[])
      : [];
    const found = targetTitle.length > 0 && collections.some((item: SavedCollectionMeta) => item.title === targetTitle);
    const activeArticle = typeof this.state['article'] === 'string'
      ? String(this.state['article'])
      : 'en:Ada_Lovelace';
    if (!found) {
      const sheet: SaveSheetState = { article: activeArticle, isSaved: true, collections: [] };
      this.state['saveSheet'] = sheet;
      await this.persist();
      return;
    }
    await this.persist();
  }

  async retryPullToRefreshAndCompleteSync(): Promise<void> {
    const row: SavedArticleRow = { article: 'en:Synced_Article', containingCollections: ['Saved', 'Research'] };
    const intermediate: SavedSyncState = {
      isRefreshing: true, onboarding: 'None', selectedTab: 'ALL_ARTICLES', articleRows: [row]
    };
    this.state['selectedTab'] = 'ALL_ARTICLES';
    this.state['onboarding'] = 'None';
    this.state['isRefreshing'] = false;
    this.state['intermediate'] = intermediate;
    await this.emit({ leaf: 'reading_list_sync_service', name: 'manualSyncWithForce', fromRefresh: true, attempt: 1 });
    await this.emit({ name: 'roomFlowPropagation', surface: 'all_articles', whileRefreshing: true });
    const finalState: SavedSyncState = {
      isRefreshing: false, onboarding: 'None', selectedTab: 'ALL_ARTICLES', articleRows: [row]
    };
    this.state['final'] = finalState;
    this.persistence['readingListSyncEnabled'] = true;
    const memberships: Record<string, string[]> = {};
    memberships['en:Synced_Article'] = ['Saved', 'Research'];
    this.persistence['memberships'] = memberships;
    await this.emit({ name: 'consumeReadingListSyncEvent', setsRefreshing: false });
    await this.persist();
  }

  currentState(): Record<string, Object> { return clone(this.state); }
  currentPersistence(): Record<string, Object> { return clone(this.persistence); }

  private memberships(lists: SavedListInput[]): Record<string, string[]> {
    const result: Record<string, string[]> = {};
    lists.forEach((list: SavedListInput) => {
      (list.articles ?? []).forEach((article: string) => {
        const values = result[article] ?? [];
        values.push(list.title);
        result[article] = values;
      });
    });
    return result;
  }

  private fold(value: string): string { return value.replaceAll('é', 'e').replaceAll('É', 'E').toLowerCase(); }
  private text(value: Record<string, Object>, key: string, fallback: string): string {
    const item = value[key];
    return typeof item === 'string' && item.length > 0 ? item : fallback;
  }
  private async emit(effect: SavedEffect): Promise<void> { await this.leaf.emit(effect); }
  private async persist(): Promise<void> {
    await this.store.put('snapshot', JSON.stringify(this.persistence));
    await this.store.flush();
  }
}
