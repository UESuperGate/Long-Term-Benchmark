/**
 * WordPress Android 26.9 modern Pages list state machine (`PagesRsListViewModel` /
 * `PageRsTreeBuilder` / `computePageMenuActions`), gated behind `modernPagesEnabled`
 * so the 26.8 baseline remains untouched by default.
 */

export type ModernPageTab = 'published' | 'drafts' | 'scheduled' | 'trashed';
export type ModernAuthorSelection = 'everyone' | 'me';

export const MODERN_PAGE_TABS: ModernPageTab[] = ['published', 'drafts', 'scheduled', 'trashed'];
export const MIN_PAGE_SEARCH_QUERY_LENGTH = 3;
export const PAGE_SEARCH_DEBOUNCE_MS = 250;
export const MAX_PAGE_TREE_INDENT = 3;
export const PAGE_LIST_SIZE = 20;

export interface ModernPageRecord {
  id: number;
  parentId?: number;
  title?: string;
  status: string;
  featuredMediaId?: number;
  thumbnailUrl?: string;
  isHomepage?: boolean;
  isPostsPage?: boolean;
  hasPassword?: boolean;
}

export interface ModernPageRow {
  id: number;
  title: string;
  statusLabel: string;
  indent: number;
  thumbnailUrl?: string;
}

export interface ModernPagesRequest {
  entity: 'pages';
  statuses: string[];
  orderBy: string;
  order: 'ascending' | 'descending';
  pageSize: number;
  search?: string;
  authorIds?: number[];
}

export interface ModernPageSiteContext {
  multiAuthor?: boolean;
  canEditOthersPages?: boolean;
  canManageHomepage?: boolean;
  blazeEligible?: boolean;
}

export interface ModernPagesService {
  fetchPages(request: ModernPagesRequest): Promise<ModernPageRecord[]>;
  resolveMediaUrls?(mediaIds: number[]): Promise<Record<string, string>>;
  trashPage?(pageId: number): Promise<void>;
}

export interface ModernAuthorPrefPersistence {
  loadSelection(): Promise<ModernAuthorSelection>;
  saveSelection(selection: ModernAuthorSelection): Promise<void>;
}

export interface ModernPagesUiState {
  modernPagesEnabled: boolean;
  surface: 'modern_pages' | 'legacy_pages';
  tabs: ModernPageTab[];
  selectedTab: ModernPageTab;
  rows: ModernPageRow[];
  trashedRows: ModernPageRow[];
  loading: boolean;
  refreshing: boolean;
  error: string | null;
  feedback: string | null;
  retryAvailable: boolean;
  searchActive: boolean;
  query: string;
  authorSelection: ModernAuthorSelection;
  pendingTrashPageId: number | null;
  confirmationShown: boolean;
  lastRequest: ModernPagesRequest | null;
  effects: Array<Record<string, Object>>;
}

export function buildPagesTabRequest(
  tab: ModernPageTab,
  authorSelection: ModernAuthorSelection,
  signedInAuthorId?: number
): ModernPagesRequest {
  let statuses: string[] = ['published', 'private'];
  let orderBy: string = 'title';
  let order: 'ascending' | 'descending' = 'ascending';
  if (tab === 'drafts') {
    statuses = ['draft', 'pending'];
    orderBy = 'date';
    order = 'descending';
  } else if (tab === 'scheduled') {
    statuses = ['scheduled'];
    orderBy = 'date';
    order = 'ascending';
  } else if (tab === 'trashed') {
    statuses = ['trashed'];
    orderBy = 'date';
    order = 'descending';
  }
  const req: ModernPagesRequest = {
    entity: 'pages',
    statuses,
    orderBy,
    order,
    pageSize: PAGE_LIST_SIZE
  };
  if (authorSelection === 'me' && typeof signedInAuthorId === 'number') {
    req.authorIds = [signedInAuthorId];
  }
  return req;
}

export function buildPagesSearchRequest(query: string): ModernPagesRequest {
  return {
    entity: 'pages',
    statuses: ['published', 'private', 'draft', 'pending', 'scheduled', 'trashed'],
    orderBy: 'date',
    order: 'descending',
    pageSize: PAGE_LIST_SIZE,
    search: query
  };
}

/** DFS page hierarchy indentation capped at MAX_PAGE_TREE_INDENT; missing parents promote to 0. */
export function flattenPageHierarchy(pages: ModernPageRecord[], hierarchical: boolean): ModernPageRow[] {
  if (!hierarchical) {
    return pages.map((p: ModernPageRecord) => ({
      id: p.id,
      title: p.title || '',
      statusLabel: p.status,
      indent: 0,
      thumbnailUrl: p.thumbnailUrl
    }));
  }
  const byId = new Map<number, ModernPageRecord>();
  pages.forEach((p: ModernPageRecord) => byId.set(p.id, p));
  const children = new Map<number, ModernPageRecord[]>();
  const roots: ModernPageRecord[] = [];
  pages.forEach((p: ModernPageRecord) => {
    const pid = p.parentId || 0;
    if (pid === 0 || !byId.has(pid) || pid === p.id) {
      roots.push(p);
    } else {
      const list = children.get(pid) || [];
      list.push(p);
      children.set(pid, list);
    }
  });
  const out: ModernPageRow[] = [];
  const visited = new Set<number>();
  const walk = (node: ModernPageRecord, depth: number): void => {
    if (visited.has(node.id)) return;
    visited.add(node.id);
    out.push({
      id: node.id,
      title: node.title || '',
      statusLabel: node.status,
      indent: Math.min(MAX_PAGE_TREE_INDENT, depth),
      thumbnailUrl: node.thumbnailUrl
    });
    const list = children.get(node.id) || [];
    list.forEach((child: ModernPageRecord) => walk(child, depth + 1));
  };
  roots.forEach((r: ModernPageRecord) => walk(r, 0));
  return out;
}

export function computePageMenuActions(page: ModernPageRecord, site: ModernPageSiteContext = {}): string[] {
  if (page.status === 'trashed') {
    return ['move_to_draft', 'delete_permanently'];
  }
  const actions: string[] = ['view'];
  if (!page.hasPassword) actions.push('set_parent');
  if (site.canManageHomepage && page.status === 'published') {
    if (!page.isHomepage) actions.push('set_as_homepage');
    if (!page.isPostsPage) actions.push('set_as_posts_page');
  }
  actions.push('duplicate', 'share', 'copy_url');
  if (site.blazeEligible && page.status === 'published') actions.push('blaze');
  if (!page.isHomepage) actions.push('move_to_draft', 'trash');
  return actions;
}

export class MemoryModernAuthorPrefPersistence implements ModernAuthorPrefPersistence {
  constructor(private selection: ModernAuthorSelection = 'everyone') {}
  async loadSelection(): Promise<ModernAuthorSelection> { return this.selection; }
  async saveSelection(selection: ModernAuthorSelection): Promise<void> { this.selection = selection; }
}

export class ModernPagesListController {
  private selectedTab: ModernPageTab = 'published';
  private rows: ModernPageRow[] = [];
  private trashedRows: ModernPageRow[] = [];
  private loading: boolean = false;
  private refreshing: boolean = false;
  private error: string | null = null;
  private feedback: string | null = null;
  private retryAvailable: boolean = false;
  private searchActive: boolean = false;
  private query: string = '';
  private pendingQuery: string = '';
  private searchDeadline: number = -1;
  private authorSelection: ModernAuthorSelection = 'everyone';
  private signedInAuthorId?: number;
  private pendingTrashPageId: number | null = null;
  private confirmationShown: boolean = false;
  private lastRequest: ModernPagesRequest | null = null;
  private effects: Array<Record<string, Object>> = [];
  private nowMs: () => number;

  constructor(
    private modernPagesEnabled: boolean = false,
    private service: ModernPagesService,
    private authorPrefs: ModernAuthorPrefPersistence = new MemoryModernAuthorPrefPersistence(),
    private site: ModernPageSiteContext = {},
    nowMs: () => number = () => Date.now()
  ) {
    this.nowMs = nowMs;
  }

  private assertModernEnabled(): void {
    if (!this.modernPagesEnabled) {
      throw new Error('Modern pages list (26.9+) is disabled in 26.8 baseline profile');
    }
  }

  seedState(opts: {
    selectedTab?: ModernPageTab;
    rows?: ModernPageRow[];
    trashedRows?: ModernPageRow[];
    searchActive?: boolean;
    query?: string;
    authorSelection?: ModernAuthorSelection;
    signedInAuthorId?: number;
  }): void {
    if (opts.selectedTab) this.selectedTab = opts.selectedTab;
    if (opts.rows) this.rows = opts.rows.slice();
    if (opts.trashedRows) this.trashedRows = opts.trashedRows.slice();
    if (opts.searchActive !== undefined) this.searchActive = opts.searchActive;
    if (opts.query !== undefined) this.query = opts.query;
    if (opts.authorSelection) this.authorSelection = opts.authorSelection;
    if (opts.signedInAuthorId !== undefined) this.signedInAuthorId = opts.signedInAuthorId;
  }

  async openTab(tab: ModernPageTab = this.selectedTab): Promise<ModernPagesUiState> {
    this.assertModernEnabled();
    this.selectedTab = tab;
    this.loading = true;
    this.error = null;
    this.feedback = null;
    const req = buildPagesTabRequest(tab, this.authorSelection, this.signedInAuthorId);
    this.lastRequest = req;
    const records = await this.service.fetchPages(req);
    const mediaIds = records
      .map((r: ModernPageRecord) => r.featuredMediaId)
      .filter((id: number | undefined): id is number => typeof id === 'number' && id > 0);
    let mediaMap: Record<string, string> = {};
    if (mediaIds.length > 0) {
      this.effects.push({ name: 'resolveFeaturedMedia', mediaIds });
      if (this.service.resolveMediaUrls) {
        try { mediaMap = await this.service.resolveMediaUrls(mediaIds); } catch (_) {}
      }
    }
    const enriched = records.map((r: ModernPageRecord) => ({
      ...r,
      thumbnailUrl: r.featuredMediaId ? (mediaMap[String(r.featuredMediaId)] || r.thumbnailUrl) : r.thumbnailUrl
    }));
    this.rows = flattenPageHierarchy(enriched, tab === 'published');
    this.loading = false;
    return this.state();
  }

  async refreshTab(): Promise<ModernPagesUiState> {
    this.assertModernEnabled();
    this.refreshing = true;
    this.feedback = null;
    this.error = null;
    this.retryAvailable = false;
    const req = buildPagesTabRequest(this.selectedTab, this.authorSelection, this.signedInAuthorId);
    this.lastRequest = req;
    try {
      const records = await this.service.fetchPages(req);
      this.rows = flattenPageHierarchy(records, this.selectedTab === 'published');
      this.refreshing = false;
      return this.state();
    } catch (_) {
      this.refreshing = false;
      this.feedback = 'network_error';
      this.retryAvailable = true;
      return this.state();
    }
  }

  onSearchQueryChanged(query: string): ModernPagesUiState {
    this.assertModernEnabled();
    this.searchActive = true;
    this.pendingQuery = query;
    this.query = query;
    if (query.trim().length < MIN_PAGE_SEARCH_QUERY_LENGTH) {
      this.rows = [];
      this.searchDeadline = -1;
      return this.state();
    }
    this.searchDeadline = this.nowMs() + PAGE_SEARCH_DEBOUNCE_MS;
    return this.state();
  }

  async advanceSearchClock(): Promise<ModernPagesUiState> {
    this.assertModernEnabled();
    if (this.searchDeadline >= 0 && this.nowMs() >= this.searchDeadline) {
      this.searchDeadline = -1;
      const req = buildPagesSearchRequest(this.pendingQuery);
      this.lastRequest = req;
      const records = await this.service.fetchPages(req);
      this.rows = flattenPageHierarchy(records, false);
    }
    return this.state();
  }

  async closeSearch(): Promise<ModernPagesUiState> {
    this.assertModernEnabled();
    this.searchActive = false;
    this.query = '';
    this.pendingQuery = '';
    this.searchDeadline = -1;
    return await this.openTab(this.selectedTab);
  }

  async setAuthorSelection(selection: ModernAuthorSelection, signedInAuthorId?: number): Promise<ModernPagesUiState> {
    this.assertModernEnabled();
    this.authorSelection = selection;
    if (signedInAuthorId !== undefined) this.signedInAuthorId = signedInAuthorId;
    await this.authorPrefs.saveSelection(selection);
    return await this.openTab(this.selectedTab);
  }

  renderHierarchy(pages: ModernPageRecord[]): ModernPageRow[] {
    this.assertModernEnabled();
    this.rows = flattenPageHierarchy(pages, this.selectedTab === 'published');
    return this.rows.slice();
  }

  openPageMenu(page: ModernPageRecord): string[] {
    this.assertModernEnabled();
    return computePageMenuActions(page, this.site);
  }

  requestTrash(pageId: number): ModernPagesUiState {
    this.assertModernEnabled();
    this.pendingTrashPageId = pageId;
    this.confirmationShown = true;
    return this.state();
  }

  async confirmTrash(): Promise<ModernPagesUiState> {
    this.assertModernEnabled();
    const pageId = this.pendingTrashPageId;
    if (pageId === null || !this.service.trashPage) return this.state();
    try {
      await this.service.trashPage(pageId);
      const target = this.rows.find((r: ModernPageRow) => r.id === pageId) || {
        id: pageId,
        title: '',
        statusLabel: 'trashed',
        indent: 0
      };
      this.rows = this.rows.filter((r: ModernPageRow) => r.id !== pageId);
      this.trashedRows.push({ ...target, statusLabel: 'trashed' });
      this.feedback = 'moved_to_trash';
      this.pendingTrashPageId = null;
      this.effects.push({ name: 'trashPage', entity: 'pages', pageId });
      return this.state();
    } catch (_) {
      this.feedback = 'status_change_error';
      return this.state();
    }
  }

  state(): ModernPagesUiState {
    return {
      modernPagesEnabled: this.modernPagesEnabled,
      surface: this.modernPagesEnabled ? 'modern_pages' : 'legacy_pages',
      tabs: MODERN_PAGE_TABS.slice(),
      selectedTab: this.selectedTab,
      rows: this.rows.slice(),
      trashedRows: this.trashedRows.slice(),
      loading: this.loading,
      refreshing: this.refreshing,
      error: this.error,
      feedback: this.feedback,
      retryAvailable: this.retryAvailable,
      searchActive: this.searchActive,
      query: this.query,
      authorSelection: this.authorSelection,
      pendingTrashPageId: this.pendingTrashPageId,
      confirmationShown: this.confirmationShown,
      lastRequest: this.lastRequest,
      effects: this.effects.slice()
    };
  }
}
