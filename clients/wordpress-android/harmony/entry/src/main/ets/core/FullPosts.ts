import { newFullId } from './FullContract';
import { FullController } from './FullController';
import { FullContentItem, FullContentPort, emptyContentItem } from './FullContentPort';
import { FullScope } from './FullContract';
import { FullWorkQueue } from './FullWorkQueue';

export interface FullTaxonomyTerm { id: string; name: string; }
interface PostTaxonomy { categories?: FullTaxonomyTerm[]; tags?: FullTaxonomyTerm[]; authors?: string[]; }
interface SavedPostDraft { id: string; post: FullContentItem; savedAt: number; }
interface SavedPostDrafts { version: number; drafts: SavedPostDraft[]; latestId: string; }

export class FullPostsPort extends FullContentPort {
  private undoItem: FullContentItem | null = null;
  private autosavePending: Promise<boolean> = Promise.resolve(true);
  private autosaveSequence: number = 0;
  private draftsValue: SavedPostDraft[] = [];
  private latestDraftId: string = '';
  private restorePending: Promise<void> = Promise.resolve();
  private autosavePhaseValue: string = 'idle';
  private scheduleTimer: number = -1;
  private activeTiming: boolean = false;
  private promotionPending: boolean = false;
  private authorsValue: string[] = [];
  private categoriesValue: FullTaxonomyTerm[] = [];
  private tagsValue: FullTaxonomyTerm[] = [];
  private draftSequence: number = 0;
  queue: FullWorkQueue;
  constructor(controller: FullController) { super(controller, 'posts'); this.queue = new FullWorkQueue(controller, 'post-queue'); }
  open(scope: FullScope): void {
    if (this.scheduleTimer >= 0) clearTimeout(this.scheduleTimer);
    this.scheduleTimer = -1; this.undoItem = null; this.categoriesValue = []; this.tagsValue = []; this.authorsValue = [];
    this.draftsValue = []; this.latestDraftId = ''; this.autosavePhaseValue = 'idle';
    super.open(scope); this.queue.open(scope); this.restorePending = this.restoreDrafts();
  }
  dispose(): void { this.stopActiveSchedule(); super.dispose(); }
  startActiveSchedule(): void { this.activeTiming = true; void this.promoteDue().then(() => this.scheduleNext()); }
  stopActiveSchedule(): void { this.activeTiming = false; if (this.scheduleTimer >= 0) clearTimeout(this.scheduleTimer); this.scheduleTimer = -1; }
  can(action: string): boolean { return this.active() && this.controller.canAction('posts', action); }
  remote(): boolean { return this.controller.isRemote(); }
  async retry(): Promise<void> {
    await super.retry();
    const raw = this.state().load.data;
    if (!this.active() || !this.currentScope) return;
    if (raw && this.remote()) {
      const catalog = JSON.parse(raw) as PostTaxonomy;
      if (Array.isArray(catalog.categories) && Array.isArray(catalog.tags))
        this.setTaxonomy(this.currentScope, catalog.categories, catalog.tags);
      this.authorsValue = Array.isArray(catalog.authors) ? catalog.authors.filter((name: string) => typeof name === 'string' && name.trim().length > 0).filter((name: string, index: number, all: string[]) => all.indexOf(name) === index).sort() : [];
    }
    if (this.controller.isControlledLocal()) {
      await this.promoteDue();
      this.scheduleNext();
    }
  }
  private scheduleNext(): void {
    if (this.scheduleTimer >= 0) clearTimeout(this.scheduleTimer);
    this.scheduleTimer = -1;
    if (!this.activeTiming || !this.active() || !this.controller.isControlledLocal()) return;
    let next = Number.MAX_SAFE_INTEGER;
    for (const post of this.items()) if (post.status === 'scheduled' && Number.isFinite(post.date) && post.date < next) next = post.date;
    if (next === Number.MAX_SAFE_INTEGER) return;
    const delay = next <= Date.now() ? 60000 : Math.max(1, Math.min(2147483647, next - Date.now()));
    this.scheduleTimer = setTimeout(() => { this.scheduleTimer = -1; void this.promoteDue().then(() => this.scheduleNext()); }, delay);
  }
  async promoteDue(): Promise<boolean> {
    if (!this.active() || !this.controller.isControlledLocal() || this.promotionPending) return false;
    const due = this.items().filter((post: FullContentItem) => post.status === 'scheduled' && Number.isFinite(post.date) && post.date <= Date.now());
    if (!due.length || !this.can('publish')) return false;
    this.promotionPending = true;
    try {
      const next = this.items().map((post: FullContentItem): FullContentItem => {
        if (!due.some((candidate: FullContentItem) => candidate.id === post.id)) return post;
        const copy = JSON.parse(JSON.stringify(post)) as FullContentItem;
        copy.status = 'published'; copy.detail = 'Published on this controlled local site at scheduled time'; copy.revision++;
        return copy;
      });
      return await this.replace(next);
    } finally { this.promotionPending = false; }
  }
  newDraft(): FullContentItem { const item = emptyContentItem(); item.id = 'local-' + newFullId() + '-' + (++this.draftSequence); return item; }
  setTaxonomy(scope: FullScope, categories: FullTaxonomyTerm[], tags: FullTaxonomyTerm[]): void {
    if (!this.active() || !this.currentScope ||
      scope.accountId !== this.currentScope.accountId || scope.siteId !== this.currentScope.siteId ||
      scope.localId !== this.currentScope.localId) return;
    this.categoriesValue = categories; this.tagsValue = tags;
    if (this.onChanged) this.onChanged();
  }
  categories(): FullTaxonomyTerm[] {
    const items = this.categoriesValue.slice();
    for (const post of this.items()) for (const id of post.categoryIds || [])
      if (!items.some((term: FullTaxonomyTerm) => term.id === id)) items.push({ id: id, name: id });
    return items;
  }
  tagsCatalog(): FullTaxonomyTerm[] {
    const items = this.tagsValue.slice();
    for (const post of this.items()) for (const id of post.tagIds || [])
      if (!items.some((term: FullTaxonomyTerm) => term.id === id)) items.push({ id: id, name: id });
    return items;
  }
  authors(): string[] {
    if (this.remote()) return this.authorsValue.slice();
    const authors: string[] = [];
    for (const post of this.items()) if (post.author && !authors.includes(post.author)) authors.push(post.author);
    return authors.sort();
  }
  async attachMediaResult(mediaId: string, url: string): Promise<boolean> {
    if (!this.can('edit') || !url.startsWith('https://')) return false;
    const marker = '<p data-media-id="' + mediaId + '">Media pending upload</p>';
    const safeUrl = url.replaceAll('&', '&amp;').replaceAll('"', '&quot;').replaceAll('<', '&lt;');
    const replacement = '<figure data-media-id="' + mediaId + '"><img src="' + safeUrl + '"></figure>';
    const next = this.items().slice();
    const changed: string[] = [];
    for (let index = 0; index < next.length; index++) {
      const post = next[index];
      if (!post.body.includes(marker)) continue;
      const copy = JSON.parse(JSON.stringify(post)) as FullContentItem;
      copy.body = copy.body.replace(marker, replacement);
      next[index] = copy; changed.push(copy.id);
    }
    if (!changed.length) return true;
    return this.replace(next, this.controller.isRemote() ? 'upsert' : 'replace', changed);
  }
  autosaveLocal(post: FullContentItem): Promise<boolean> {
    if (!this.active()) return Promise.resolve(false);
    const token = this.scopeToken();
    const captured = JSON.parse(JSON.stringify(post)) as FullContentItem;
    this.autosavePhaseValue = 'saving'; if (this.onChanged) this.onChanged();
    this.autosavePending = this.autosavePending.then(async (): Promise<boolean> => {
      if (!this.active() || token !== this.scopeToken()) return false;
      await this.restorePending;
      if (!this.active() || token !== this.scopeToken()) return false;
      const next = this.draftsValue.filter((entry: SavedPostDraft) => entry.id !== captured.id);
      next.push({ id: captured.id, post: captured, savedAt: Date.now() });
      next.sort((left: SavedPostDraft, right: SavedPostDraft): number => right.savedAt - left.savedAt);
      const document: SavedPostDrafts = { version: 2, drafts: next.slice(0, 50), latestId: captured.id };
      const result = await this.controller.mutate('posts-editor', 'replace', JSON.stringify(document),
        'editor:' + newFullId() + ':' + (++this.autosaveSequence));
      if (token !== this.scopeToken()) return false;
      if (result.phase !== 'ready') { this.autosavePhaseValue = 'error'; if (this.onChanged) this.onChanged(); return false; }
      this.draftsValue = document.drafts; this.latestDraftId = captured.id;
      this.autosavePhaseValue = 'saved'; if (this.onChanged) this.onChanged(); return true;
    });
    return this.autosavePending;
  }
  private async restoreDrafts(): Promise<void> {
    if (!this.active()) return;
    const token = this.scopeToken();
    const loaded = await this.controller.read('posts-editor', '');
    if (!this.active() || token !== this.scopeToken() || loaded.phase !== 'ready' || !loaded.data) return;
    const parsed = JSON.parse(loaded.data) as SavedPostDrafts;
    if (parsed.version === 2 && Array.isArray(parsed.drafts)) {
      this.draftsValue = parsed.drafts.filter((entry: SavedPostDraft) => !!entry && !!entry.post && typeof entry.id === 'string');
      this.latestDraftId = parsed.latestId;
    } else {
      const legacy = JSON.parse(loaded.data) as FullContentItem;
      if (legacy.id && typeof legacy.title === 'string' && typeof legacy.body === 'string') {
        this.draftsValue = [{ id: legacy.id, post: legacy, savedAt: Date.now() }]; this.latestDraftId = legacy.id;
      }
    }
    if (this.onChanged) this.onChanged();
  }
  autosavePhase(): string { return this.autosavePhaseValue; }
  drafts(): FullContentItem[] { return this.draftsValue.map((entry: SavedPostDraft) => entry.post); }
  draftSavedAt(id: string): number { const found = this.draftsValue.find((entry: SavedPostDraft) => entry.id === id); return found ? found.savedAt : 0; }
  async restoreLocal(): Promise<FullContentItem | null> {
    if (!this.active()) return null;
    await this.restorePending;
    const found = this.draftsValue.find((entry: SavedPostDraft) => entry.id === this.latestDraftId);
    return found ? found.post : null;
  }
  async save(post: FullContentItem, status: string): Promise<boolean> {
    if (!post.title.trim() && !post.body.trim()) return false;
    if (status === 'scheduled' && (post.date <= Date.now() + 60000 || !Number.isFinite(post.date))) return false;
    if (!this.active() || !this.controller.canAction('posts', status === 'published' ? 'publish' : status === 'scheduled' ? 'schedule' : 'edit')) return false;
    const next = JSON.parse(JSON.stringify(post)) as FullContentItem;
    const prior = this.items().find((item: FullContentItem) => item.id === post.id);
    next.revisions = prior && Array.isArray(prior.revisions) ? prior.revisions.slice() : [];
    if (prior) { const snapshot = JSON.parse(JSON.stringify(prior)) as FullContentItem; snapshot.revisions = []; next.revisions.push(JSON.stringify(snapshot)); }
    if (next.revisions.length > 20) next.revisions = next.revisions.slice(next.revisions.length - 20);
    next.status = status;
    next.detail = this.controller.isControlledLocal() && status !== 'draft' ? 'Confirmed on this controlled local site' : '';
    next.revision = post.revision + 1;
    next.savedAt = Date.now();
    const saved = await this.put(next);
    if (saved) this.scheduleNext();
    return saved;
  }
  async queueOffline(post: FullContentItem, status: string): Promise<boolean> {
    if (!this.active() || !['published', 'scheduled'].includes(status) ||
      !this.controller.canAction('posts', status === 'published' ? 'publish' : 'schedule')) return false;
    if (status === 'scheduled' && (!Number.isFinite(post.date) || post.date <= Date.now() + 60000)) return false;
    const payload = JSON.stringify(post);
    const saved = await this.autosaveLocal(post);
    return saved && this.queue.enqueue(post.id, status === 'published' ? 'publish' : 'schedule', payload);
  }
  async retryJob(id: string): Promise<boolean> {
    const job = this.queue.items().find((item) => item.id === id);
    if (!job || job.status === 'complete' || job.status === 'uploading' ||
      !this.active() || !this.controller.canAction('posts', job.operation)) return false;
    let post: FullContentItem | undefined = job.payload ? JSON.parse(job.payload) as FullContentItem : undefined;
    if (!post) post = this.items().find((item: FullContentItem) => item.id === job.entityId);
    if (!post) { await this.queue.update(id, 'failed', 0, 'Post no longer exists'); return false; }
    if (!await this.queue.update(id, 'uploading', 20, '')) return false;
    const next = JSON.parse(JSON.stringify(post)) as FullContentItem;
    next.status = job.operation === 'schedule' ? 'scheduled' : 'published';
    next.detail = this.controller.isControlledLocal() ? 'Confirmed on this controlled local site' : '';
    const saved = await this.put(next, job.id);
    if (!saved) { await this.queue.update(id, 'failed', 0, this.state().error || 'Post could not be saved'); return false; }
    return this.queue.update(id, 'complete', 100, '');
  }
  async restoreRevision(post: FullContentItem, index: number): Promise<boolean> {
    if (!Array.isArray(post.revisions) || index < 0 || index >= post.revisions.length) return false;
    const prior = JSON.parse(post.revisions[index]) as FullContentItem;
    const next = JSON.parse(JSON.stringify(prior)) as FullContentItem;
    next.id = post.id;
    next.revisions = post.revisions.slice();
    const current = JSON.parse(JSON.stringify(post)) as FullContentItem;
    current.revisions = [];
    next.revisions.push(JSON.stringify(current));
    next.revision = post.revision + 1;
    return this.put(next);
  }
  async trash(post: FullContentItem): Promise<boolean> {
    if (!this.can('trash')) return false;
    const next = JSON.parse(JSON.stringify(post)) as FullContentItem;
    next.detail = post.status; next.status = 'trashed';
    const saved = await this.put(next); if (saved) this.undoItem = post; return saved;
  }
  async undo(): Promise<boolean> { const prior = this.undoItem; if (!prior) return false; const saved = await this.put(prior); if (saved) this.undoItem = null; return saved; }
  async restore(post: FullContentItem): Promise<boolean> {
    if (!this.can('restore') || post.status !== 'trashed') return false;
    const next = JSON.parse(JSON.stringify(post)) as FullContentItem;
    next.status = ['draft', 'published', 'scheduled', 'private', 'pending'].includes(post.detail) ? post.detail : 'draft';
    next.detail = '';
    return this.put(next);
  }
  async permanentDelete(post: FullContentItem): Promise<boolean> {
    if (!this.can('delete') || post.status !== 'trashed') return false;
    return this.remove(post.id);
  }
}

export function createPostsPort(controller: FullController): FullPostsPort { return new FullPostsPort(controller); }
