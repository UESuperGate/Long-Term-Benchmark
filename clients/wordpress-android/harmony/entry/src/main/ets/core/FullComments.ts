import { newFullId } from './FullContract';
import { FullController } from './FullController';
import { FullContentItem, FullContentPort, emptyContentItem } from './FullContentPort';
import { FullScope } from './FullContract';

export interface CommentDraft { id: string; mode: string; body: string; author: string; email: string; url: string; }
interface CommentDraftDocument { drafts: CommentDraft[]; }
interface CommentUndoEntry { before: FullContentItem; afterRevision: number; deleted: boolean; }
interface CommentUndoDocument { entries: CommentUndoEntry[]; }
export interface CommentBatchResult { changed: string[]; failed: string[]; }

export class FullCommentsPort extends FullContentPort {
  private selectedIds: string[] = [];
  private draftsValue: CommentDraft[] = [];
  private undoValue: CommentUndoEntry[] = [];
  private pendingDraft: CommentDraftDocument | null = null;
  private savingDraft: boolean = false;
  private localSequence: number = 0;
  private restoreSerial: number = 0;
  constructor(controller: FullController) { super(controller, 'comments'); }
  open(scope: FullScope): void {
    this.selectedIds = []; this.draftsValue = []; this.undoValue = []; this.pendingDraft = null; this.restoreSerial++;
    super.open(scope); void this.restorePrivate(this.restoreSerial);
  }
  private async restorePrivate(serial: number): Promise<void> {
    const generation = this.controller.generation();
    const drafts = await this.controller.read('comment-drafts', '');
    const undo = await this.controller.read('comment-undo', '');
    if (serial !== this.restoreSerial || generation !== this.controller.generation() || !this.active()) return;
    try {
      if (drafts.phase === 'ready' && drafts.data) {
        const parsed = JSON.parse(drafts.data) as CommentDraftDocument;
        if (Array.isArray(parsed.drafts)) this.draftsValue = parsed.drafts;
      }
      if (undo.phase === 'ready' && undo.data) {
        const parsed = JSON.parse(undo.data) as CommentUndoDocument;
        if (Array.isArray(parsed.entries)) this.undoValue = parsed.entries;
      }
      if (this.onChanged) this.onChanged();
    } catch (error) { }
  }
  private nextId(): string { this.localSequence++; return 'local-' + newFullId() + '-' + this.localSequence; }
  async create(author: string, body: string, articleId: string = ''): Promise<boolean> {
    if (!author.trim() || !body.trim() || !this.controller.canAction('comments', 'reply')) return false;
    const item = emptyContentItem(); item.id = this.nextId(); item.author = author.trim();
    item.title = 'Comment from ' + item.author; item.body = body.trim(); item.status = 'pending'; item.articleId = articleId;
    item.revision = 1;
    return this.put(item);
  }
  selected(): string[] { return this.selectedIds; }
  can(action: string): boolean { return this.controller.canAction('comments', action); }
  toggle(id: string): void {
    this.selectedIds = this.selectedIds.includes(id) ? this.selectedIds.filter((value: string) => value !== id) : this.selectedIds.concat([id]);
    if (this.onChanged) this.onChanged();
  }
  private async saveUndo(entries: CommentUndoEntry[]): Promise<void> {
    const result = await this.controller.mutate('comment-undo', 'replace', JSON.stringify({ entries: entries }), 'undo:' + newFullId() + ':' + (++this.localSequence));
    if (result.phase !== 'ready') throw new Error(result.error || 'Could not save undo');
    this.undoValue = entries;
  }
  async moderate(ids: string[], status: string): Promise<boolean> {
    const result = await this.moderateBatch(ids, status);
    return result.changed.length > 0 && result.failed.length === 0;
  }
  async moderateBatch(ids: string[], status: string): Promise<CommentBatchResult> {
    const outcome: CommentBatchResult = { changed: [], failed: [] };
    if (!this.active() || !ids.length || !['approved', 'pending', 'spam', 'trash', 'restore', 'delete'].includes(status) ||
      !this.controller.canAction('comments', status === 'delete' ? 'delete' : 'moderate')) {
      outcome.failed = ids.slice(); return outcome;
    }
    const prior = this.items().slice();
    const changed: FullContentItem[] = [];
    const receipts: CommentUndoEntry[] = [];
    for (const item of prior) {
      if (!ids.includes(item.id)) { changed.push(item); continue; }
      if (status === 'restore' && item.status !== 'spam' && item.status !== 'trash') { changed.push(item); outcome.failed.push(item.id); continue; }
      const next = JSON.parse(JSON.stringify(item)) as FullContentItem;
      if (status === 'delete') {
        receipts.push({ before: item, afterRevision: item.revision, deleted: true });
      } else {
        if (status === 'restore') next.status = item.priorStatus === 'approved' ? 'approved' : 'pending';
        else { if (status === 'spam' || status === 'trash') next.priorStatus = item.status === 'approved' ? 'approved' : 'pending'; next.status = status; }
        next.revision++;
        changed.push(next);
        receipts.push({ before: item, afterRevision: next.revision, deleted: false });
      }
      outcome.changed.push(item.id);
    }
    for (const id of ids) if (!prior.some((item: FullContentItem) => item.id === id)) outcome.failed.push(id);
    if (!outcome.changed.length) return outcome;
    const saved = await this.replace(changed, this.controller.isRemote() ? (status === 'delete' ? 'delete' : 'moderate') : 'replace', outcome.changed);
    if (!saved) { outcome.failed = ids.slice(); outcome.changed = []; return outcome; }
    const remoteFailed = this.failedIds();
    if (remoteFailed.length) {
      outcome.failed = outcome.failed.concat(remoteFailed);
      outcome.changed = outcome.changed.filter((id: string) => !remoteFailed.includes(id));
    }
    try { await this.saveUndo(receipts.filter((receipt: CommentUndoEntry) => outcome.changed.includes(receipt.before.id))); }
    catch (error) { this.undoValue = []; }
    this.selectedIds = this.selectedIds.filter((id: string) => !outcome.changed.includes(id));
    return outcome;
  }
  canUndo(): boolean { return this.undoValue.length > 0; }
  async undo(): Promise<boolean> {
    if (!this.active() || !this.undoValue.length || !this.controller.canAction('comments', 'moderate')) return false;
    const rows = this.items().slice();
    for (const receipt of this.undoValue) {
      const index = rows.findIndex((item: FullContentItem) => item.id === receipt.before.id);
      if (receipt.deleted) { if (index >= 0) return false; rows.unshift(receipt.before); }
      else { if (index < 0 || rows[index].revision !== receipt.afterRevision) return false; rows[index] = receipt.before; }
    }
    if (!await this.replace(rows)) return false;
    try { await this.saveUndo([]); } catch (error) { this.undoValue = []; }
    return true;
  }
  async like(item: FullContentItem): Promise<boolean> {
    if (!this.controller.canAction('comments', 'like')) return false;
    const latest = this.items().find((row: FullContentItem) => row.id === item.id);
    if (!latest) return false;
    const next = JSON.parse(JSON.stringify(latest)) as FullContentItem;
    next.liked = !next.liked; next.likeCount = Math.max(0, (next.likeCount || 0) + (next.liked ? 1 : -1)); next.revision++;
    return this.put(next);
  }
  async edit(item: FullContentItem, body: string, author: string = '', email: string = '', url: string = ''): Promise<boolean> {
    if (!this.controller.canAction('comments', 'edit') || !body.trim() ||
      (email.trim() && (!email.includes('@') || email.includes(' '))) ||
      (url.trim() && !url.startsWith('https://') && !url.startsWith('http://'))) return false;
    const latest = this.items().find((row: FullContentItem) => row.id === item.id);
    if (!latest) return false;
    const next = JSON.parse(JSON.stringify(latest)) as FullContentItem;
    next.body = body.trim(); if (author.trim()) next.author = author.trim();
    next.authorEmail = email.trim(); next.authorUrl = url.trim(); next.revision++;
    return this.put(next);
  }
  async reply(parent: FullContentItem, body: string): Promise<boolean> {
    if (!this.controller.canAction('comments', 'reply') || !body.trim() || !parent.id) return false;
    const reply = emptyContentItem(); reply.id = this.nextId(); reply.parentId = parent.id;
    reply.articleId = parent.articleId || ''; reply.body = body.trim(); reply.title = 'Reply to ' + parent.author;
    reply.status = 'approved'; reply.revision = 1;
    return this.put(reply);
  }
  draft(id: string, mode: string): CommentDraft | null {
    const source = this.pendingDraft ? this.pendingDraft.drafts : this.draftsValue;
    const found = source.find((value: CommentDraft) => value.id === id && value.mode === mode);
    return found || null;
  }
  async saveDraft(id: string, mode: string, body: string, author: string, email: string, url: string): Promise<boolean> {
    if (!this.active()) return false;
    const source = this.pendingDraft ? this.pendingDraft.drafts : this.draftsValue;
    const drafts = source.filter((value: CommentDraft) => value.id !== id || value.mode !== mode);
    if (body || author || email || url) drafts.push({ id: id, mode: mode, body: body, author: author, email: email, url: url });
    this.pendingDraft = { drafts: drafts };
    if (this.savingDraft) return true;
    this.savingDraft = true;
    const generation = this.controller.generation();
    try {
      while (this.pendingDraft && generation === this.controller.generation() && this.active()) {
        const next = this.pendingDraft;
        this.pendingDraft = null;
        const result = await this.controller.mutate('comment-drafts', 'replace', JSON.stringify(next), 'draft:' + newFullId() + ':' + (++this.localSequence));
        if (result.phase !== 'ready') return false;
        this.draftsValue = next.drafts;
      }
      return true;
    } finally { this.savingDraft = false; }
  }
}
export function createCommentsPort(controller: FullController): FullCommentsPort { return new FullCommentsPort(controller); }
