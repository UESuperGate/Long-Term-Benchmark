import { newFullId } from './FullContract';
import { FullController } from './FullController';
import { FullFeaturePort, FullFeatureState, FullScope, sameFullScope } from './FullContract';

export interface FullContentItem {
  id: string;
  title: string;
  body: string;
  status: string;
  author: string;
  detail: string;
  date: number;
  parentId: string;
  image: string;
  tags: string;
  excerpt: string;
  slug: string;
  liked: boolean;
  read: boolean;
  revision: number;
  revisions: string[];
  articleId?: string;
  authorEmail?: string;
  authorUrl?: string;
  likeCount?: number;
  likedUsers?: string[];
  serverId?: string;
  accountId?: string;
  siteId?: number;
  localId?: number;
  categoryIds?: string[];
  tagIds?: string[];
  width?: number;
  height?: number;
  localPath?: string;
  priorStatus?: string;
  savedAt?: number;
}

export interface FullContentEnvelope { items: FullContentItem[]; hasMore?: boolean; page?: number; failedIds?: string[]; }
export interface FullUploadPayload { name: string; mime: string; base64: string; }

export function emptyContentItem(): FullContentItem {
  return { id: '', title: '', body: '', status: 'draft', author: '', detail: '', date: Date.now(),
    parentId: '', image: '', tags: '', excerpt: '', slug: '', liked: false, read: false, revision: 0, revisions: [] };
}
function validContentItem(item: FullContentItem, scope: FullScope, requireScope: boolean = false): boolean {
  if (!item || typeof item.id !== 'string' || item.id.length === 0 ||
    typeof item.title !== 'string' || typeof item.body !== 'string' ||
    typeof item.status !== 'string' || typeof item.author !== 'string' ||
    typeof item.parentId !== 'string') return false;
  if (item.accountId !== undefined && item.accountId !== scope.accountId) return false;
  if (item.siteId !== undefined && item.siteId !== scope.siteId) return false;
  if (item.localId !== undefined && item.localId !== scope.localId) return false;
  if (requireScope && (item.accountId !== scope.accountId || item.siteId !== scope.siteId || item.localId !== scope.localId)) return false;
  return true;
}
function matchesContentFilter(item: FullContentItem, filter: string): boolean {
  if (filter === 'all') return true;
  if (filter === 'unread') return !item.read;
  if (filter === 'unreplied') return item.parentId.length === 0 && item.status !== 'trashed' && item.status !== 'trash';
  if (filter === 'published') return item.status === 'published' || item.status === 'private' || item.status === 'publish';
  if (filter === 'draft') return item.status === 'draft' || item.status === 'pending';
  if (filter === 'scheduled') return item.status === 'scheduled' || item.status === 'future';
  if (filter === 'trashed') return item.status === 'trashed' || item.status === 'trash';
  if (filter === 'image' || filter === 'document' || filter === 'video' || filter === 'audio') {
    if (filter === 'document') return item.status.startsWith('application') || item.status.startsWith('text');
    return item.status.startsWith(filter);
  }
  return item.status === filter;
}

export class FullContentPort implements FullFeaturePort {
  onChanged: (() => void) | null = null;
  protected controller: FullController;
  private feature: string;
  protected currentScope: FullScope | null = null;
  private current: FullFeatureState = { load: { phase: 'idle', data: null, stale: false, error: null }, busy: false, error: null, revision: 0 };
  private itemsValue: FullContentItem[] = [];
  private filterValue: string = 'all';
  private searchValue: string = '';
  private authorValue: string = '';
  private pageValue: number = 0;
  private readyPage: number = 0;
  private paged: boolean = false;
  private hasMoreValue: boolean = false;
  private pageRows: Map<number, FullContentItem[]> = new Map<number, FullContentItem[]>();
  private failedIdsValue: string[] = [];
  private activeRequest: number = 0;
  private mutationCounter: number = 0;

  constructor(controller: FullController, feature: string) { this.controller = controller; this.feature = feature; }
  state(): FullFeatureState { return this.current; }
  items(): FullContentItem[] { return this.itemsValue; }
  scopeToken(): string { return this.currentScope ? this.currentScope.accountId + '/' + this.currentScope.siteId + '/' + this.currentScope.localId : ''; }
  scope(): FullScope | null { return this.currentScope; }
  protected active(): boolean { return this.currentScope !== null && sameFullScope(this.currentScope, this.controller.scope()); }
  filter(): string { return this.filterValue; }
  search(): string { return this.searchValue; }
  author(): string { return this.authorValue; }
  page(): number { return this.pageValue; }
  hasMore(): boolean { return this.paged ? this.hasMoreValue : this.visible().length === 20 && this.count() > (this.pageValue + 1) * 20; }
  failedIds(): string[] { return this.failedIdsValue.slice(); }
  open(scope: FullScope): void {
    this.activeRequest++;
    this.currentScope = scope;
    this.itemsValue = [];
    this.pageRows.clear(); this.paged = false; this.hasMoreValue = false; this.readyPage = 0; this.failedIdsValue = [];
    this.filterValue = 'all'; this.searchValue = ''; this.authorValue = ''; this.pageValue = 0;
    this.current = { load: { phase: 'idle', data: null, stale: false, error: null }, busy: false, error: null, revision: this.current.revision + 1 };
    this.emit();
    this.retry().catch((error: Error) => this.fail(error.message));
  }
  dispose(): void { this.activeRequest++; this.currentScope = null; this.onChanged = null; }
  private resetQuery(): void { this.pageValue = 0; this.readyPage = 0; this.pageRows.clear(); this.paged = false; this.hasMoreValue = false; this.itemsValue = []; this.current.load = { phase: 'idle', data: null, stale: false, error: null }; }
  setFilter(value: string): void { this.filterValue = value; this.resetQuery(); this.emit(); this.retry().catch((error: Error) => this.fail(error.message)); }
  setSearch(value: string): void { this.searchValue = value; this.resetQuery(); this.emit(); this.retry().catch((error: Error) => this.fail(error.message)); }
  setAuthor(value: string): void { this.authorValue = value; this.resetQuery(); this.emit(); this.retry().catch((error: Error) => this.fail(error.message)); }
  nextPage(): void { if (this.paged && !this.hasMoreValue) return; if (!this.paged && (this.pageValue + 1) * 20 >= this.count()) return; this.pageValue++; this.emit(); if (this.controller.isRemote() && this.paged) void this.retry(); }
  previousPage(): void { if (this.pageValue > 0) { this.pageValue--; this.emit(); if (this.controller.isRemote() && this.paged && !this.pageRows.has(this.pageValue)) void this.retry(); } }
  visible(): FullContentItem[] {
    const results: FullContentItem[] = [];
    const query = this.searchValue.trim().toLowerCase();
    const source: FullContentItem[] = this.paged ? (this.pageRows.get(this.pageValue) || this.pageRows.get(this.readyPage) || []) : this.itemsValue;
    for (const item of source) {
      if (!matchesContentFilter(item, this.filterValue)) continue;
      if (this.filterValue === 'unreplied' && this.itemsValue.some((reply: FullContentItem) => reply.parentId === item.id && reply.status !== 'trashed' && reply.status !== 'trash')) continue;
      if (this.authorValue && item.author !== this.authorValue) continue;
      if (query && !item.title.toLowerCase().includes(query) && !item.body.toLowerCase().includes(query) && !item.author.toLowerCase().includes(query)) continue;
      results.push(item);
    }
    if (this.paged) return results;
    const start = this.pageValue * 20;
    return results.slice(start, start + 20);
  }
  count(): number {
    const query = this.searchValue.trim().toLowerCase();
    let count = 0;
    for (const item of this.itemsValue) {
      if (!matchesContentFilter(item, this.filterValue)) continue;
      if (this.filterValue === 'unreplied' && this.itemsValue.some((reply: FullContentItem) => reply.parentId === item.id && reply.status !== 'trashed' && reply.status !== 'trash')) continue;
      if (this.authorValue && item.author !== this.authorValue) continue;
      if (query && !item.title.toLowerCase().includes(query) && !item.body.toLowerCase().includes(query) && !item.author.toLowerCase().includes(query)) continue;
      count++;
    }
    return count;
  }
  private mergePages(): void {
    const pages: number[] = Array.from(this.pageRows.keys()).sort((a: number, b: number): number => a - b);
    const seen: Set<string> = new Set<string>();
    const merged: FullContentItem[] = [];
    for (const page of pages) for (const item of this.pageRows.get(page) || []) {
      if (seen.has(item.id)) continue;
      seen.add(item.id); merged.push(item);
    }
    this.itemsValue = merged;
  }
  async retry(): Promise<void> {
    if (!this.active()) return;
    const generation = this.controller.generation();
    const request = ++this.activeRequest;
    const retained = this.current.load.data;
    this.current = { load: { phase: 'loading', data: retained, stale: retained !== null, error: null }, busy: this.current.busy, error: null, revision: this.current.revision + 1 };
    this.emit();
    const query = JSON.stringify({ filter: this.filterValue, search: this.searchValue, author: this.authorValue, page: this.pageValue });
    try {
      const loaded = await this.controller.read(this.feature, query);
      if (request !== this.activeRequest || !this.active() || generation !== this.controller.generation()) return;
      if (loaded.phase === 'ready' || loaded.phase === 'empty') {
        const parsed = loaded.data ? JSON.parse(loaded.data) as FullContentEnvelope : { items: [] } as FullContentEnvelope;
        if (!parsed.items || !Array.isArray(parsed.items) || !this.currentScope) throw new Error('Invalid content response');
        const pagedResponse: boolean = parsed.page !== undefined || parsed.hasMore !== undefined;
        for (const item of parsed.items) if (!validContentItem(item, this.currentScope, pagedResponse)) throw new Error('Mismatched content row');
        if (parsed.page !== undefined || parsed.hasMore !== undefined) {
          if (!Number.isSafeInteger(parsed.page) || parsed.page !== this.pageValue || typeof parsed.hasMore !== 'boolean') throw new Error('Invalid content page');
          const unique: FullContentItem[] = [];
          const seen: Set<string> = new Set<string>();
          for (const item of parsed.items) if (!seen.has(item.id)) { seen.add(item.id); unique.push(item); }
          this.paged = true; this.hasMoreValue = parsed.hasMore; this.pageRows.set(parsed.page, unique); this.readyPage = parsed.page;
          this.mergePages();
        } else {
          this.paged = false; this.pageRows.clear(); this.itemsValue = parsed.items; this.readyPage = this.pageValue;
        }
      }
      this.current = { load: loaded, busy: this.current.busy, error: loaded.error, revision: this.current.revision + 1 };
      this.emit();
    } catch (error) { if (request === this.activeRequest && generation === this.controller.generation()) this.fail((error as Error).message); }
  }
  async replace(items: FullContentItem[], action: string = 'replace', changedIds: string[] = [],
    upload: FullUploadPayload | null = null, stableMutationId: string = ''): Promise<boolean> {
    if (!this.active() || this.current.busy) return false;
    this.activeRequest++;
    this.failedIdsValue = [];
    const scope = this.currentScope;
    const generation = this.controller.generation();
    this.current.busy = true; this.current.error = null; this.emit();
    const mutationId = stableMutationId || this.feature + ':' + newFullId() + ':' + (++this.mutationCounter);
    try {
      const outbound: FullContentItem[] = [];
      for (const item of items) {
        if (!validContentItem(item, scope)) throw new Error('Mismatched outgoing item');
        if (!this.controller.isRemote()) { outbound.push(item); continue; }
        const row = JSON.parse(JSON.stringify(item)) as FullContentItem;
        row.accountId = scope.accountId;
        row.siteId = scope.siteId;
        row.localId = scope.localId;
        row.localPath = undefined;
        if (row.image && row.image.startsWith('file://')) row.image = '';
        outbound.push(row);
      }
      const payload = action === 'replace' ? JSON.stringify({ items: outbound }) :
        JSON.stringify({ items: outbound, changedIds: changedIds, upload: upload });
      const result = await this.controller.mutate(this.feature, action, payload, mutationId);
      if (generation !== this.controller.generation() || scope !== this.currentScope) return false;
      if (result.phase !== 'ready' && result.phase !== 'empty') { this.fail(result.error || 'Could not save changes'); return false; }
      const parsed = result.data ? JSON.parse(result.data) as FullContentEnvelope : { items: items } as FullContentEnvelope;
      if (!parsed.items || !Array.isArray(parsed.items) || !this.currentScope) throw new Error('Invalid saved content');
      for (const item of parsed.items) if (!validContentItem(item, this.currentScope, action !== 'replace' && this.controller.isRemote())) throw new Error('Mismatched saved content row');
      if (parsed.failedIds !== undefined) {
        if (action === 'replace' || !Array.isArray(parsed.failedIds) ||
          parsed.failedIds.some((id: string): boolean => typeof id !== 'string' || !changedIds.includes(id))) throw new Error('Invalid batch receipt');
        this.failedIdsValue = Array.from(new Set<string>(parsed.failedIds));
      }
      const committed: FullContentItem[] = parsed.items.filter((item: FullContentItem): boolean => !this.failedIdsValue.includes(item.id));
      for (const prior of this.itemsValue) if (this.failedIdsValue.includes(prior.id)) committed.push(prior);
      this.itemsValue = committed;
      this.paged = false; this.pageRows.clear(); this.pageValue = 0; this.readyPage = 0;
      const warning: string | null = this.failedIdsValue.length > 0 ? String(this.failedIdsValue.length) + ' items failed' : null;
      this.current.load = { phase: this.itemsValue.length ? 'ready' : 'empty', data: JSON.stringify({ items: committed }), stale: false, error: warning };
      this.current.error = warning;
      return changedIds.length === 0 || this.failedIdsValue.length < changedIds.length;
    } catch (error) { this.fail((error as Error).message); return false; }
    finally { if (generation === this.controller.generation() && scope === this.currentScope) { this.current.busy = false; this.current.revision++; this.emit(); } }
  }
  async put(item: FullContentItem, stableMutationId: string = ''): Promise<boolean> {
    const copy = this.itemsValue.slice();
    const index = copy.findIndex((entry: FullContentItem) => entry.id === item.id);
    if (index >= 0) copy[index] = item; else copy.unshift(item);
    return this.replace(copy, this.controller.isRemote() ? 'upsert' : 'replace', [item.id], null, stableMutationId);
  }
  async remove(id: string): Promise<boolean> { return this.replace(this.itemsValue.filter((item: FullContentItem) => item.id !== id),
    this.controller.isRemote() ? 'delete' : 'replace', [id]); }
  private fail(message: string): void {
    this.current = { load: { phase: 'error', data: this.current.load.data, stale: this.current.load.data !== null, error: message }, busy: this.current.busy, error: message, revision: this.current.revision + 1 };
    this.emit();
  }
  private emit(): void { if (this.onChanged) this.onChanged(); }
}
