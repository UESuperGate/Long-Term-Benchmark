import { FullLoad, FullRepository, FullScope, fullScopeKey, validFullScope } from './FullContract';
import { FullAdminDocument, FullPlugin, FullDiagnostic } from './FullAdmin';
import { FullJetpackDocument } from './FullReaderJetpack';
import { FullContentEnvelope, emptyContentItem } from './FullContentPort';
import { controlledRead, controlledAction, FullControlledReader, FullControlledArticle } from './FullControlled';

export interface FullStorage {
  read(): string;
  write(value: string): void;
}
export interface FullTransport {
  call(operation: string, scope: FullScope, feature: string, query: string,
    action: string, payload: string, mutationId: string): Promise<string>;
}
interface ReblogRequest { postId: string; note: string; }
interface FullEntry {
  scope: string;
  feature: string;
  value: string;
  localValue: string | null;
}
interface FullMutation {
  scope: string;
  feature: string;
  mutationId: string;
}
interface FullSnapshotData {
  version: number;
  entries: FullEntry[];
  mutations: FullMutation[];
}
function copySnapshot(source: FullSnapshotData): FullSnapshotData {
  return JSON.parse(JSON.stringify(source)) as FullSnapshotData;
}
function validateDocument(value: string, limit: number = 4194304): void {
  if (value.length > limit) throw new Error('Feature document is too large');
  const parsed = JSON.parse(value) as Object;
  if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) throw new Error('Invalid feature document');
}
function loadSnapshot(storage: FullStorage): FullSnapshotData {
  const raw = storage.read();
  if (raw.length === 0) return { version: 1, entries: [], mutations: [] };
  const snapshot = JSON.parse(raw) as FullSnapshotData;
  if (snapshot === null || snapshot.version !== 1 || !Array.isArray(snapshot.entries) ||
    !Array.isArray(snapshot.mutations)) throw new Error('Unsupported full workspace snapshot');
  for (const entry of snapshot.entries) {
    if (typeof entry.scope !== 'string' || typeof entry.feature !== 'string' ||
      typeof entry.value !== 'string' || (entry.localValue !== null && typeof entry.localValue !== 'string')) {
      throw new Error('Damaged full workspace snapshot');
    }
    validateDocument(entry.value);
  }
  for (const mutation of snapshot.mutations) {
    if (typeof mutation.scope !== 'string' || typeof mutation.feature !== 'string' ||
      typeof mutation.mutationId !== 'string') throw new Error('Damaged mutation ledger');
  }
  return snapshot;
}
function entryFor(snapshot: FullSnapshotData, scope: string, feature: string): FullEntry | null {
  for (const entry of snapshot.entries) if (entry.scope === scope && entry.feature === feature) return entry;
  return null;
}
function privateLocal(feature: string): boolean {
  return feature === 'post-queue' || feature === 'media-queue' || feature === 'posts-editor' ||
    feature === 'notification-settings' || feature === 'comment-drafts' || feature === 'comment-undo';
}
function loadOf(value: string): FullLoad<string> {
  return { phase: value === '{"items":[]}' ? 'empty' : 'ready', data: value, stale: false, error: null };
}
export class FullSnapshotRepository implements FullRepository {
  private snapshot: FullSnapshotData;
  constructor(private storage: FullStorage, private transport: FullTransport | null,
    private controlledLocal: boolean = true) {
    this.snapshot = loadSnapshot(storage);
  }
  private check(scope: FullScope, feature: string): string {
    if (!validFullScope(scope) || feature.length === 0 || feature.length > 80 ||
      feature.indexOf('/') >= 0) throw new Error('Invalid scoped feature');
    return fullScopeKey(scope);
  }
  private commit(next: FullSnapshotData): void {
    this.storage.write(JSON.stringify(next));
    this.snapshot = next;
  }
  async read(scope: FullScope, feature: string, query: string): Promise<FullLoad<string>> {
    if (this.transport === null && !this.controlledLocal && !privateLocal(feature))
      return { phase: 'unavailable', data: null, stale: false, error: 'Full service is not configured' };
    const key = this.check(scope, feature);
    if (query.length > 2048) throw new Error('Query is too long');
    if (this.transport !== null && !privateLocal(feature)) {
      const value = await this.transport.call('read', scope, feature, query, '', '', '');
      validateDocument(value);
      return loadOf(value);

    }
    const entry = entryFor(this.snapshot, key, feature);
    const raw = entry === null ? controlledRead(feature, scope) : entry.value;
    if (this.controlledLocal && feature === 'admin') {
      const admin = JSON.parse(raw) as FullAdminDocument;
      if (Array.isArray(admin.diagnostics)) {
        admin.diagnostics = admin.diagnostics.filter((row: FullDiagnostic) => row.id !== 'storage');
        const docs = this.snapshot.entries.filter((row: FullEntry) => row.scope === key);
        admin.diagnostics.push({ id: 'storage', label: 'Private storage', status: 'Checked locally',
          detail: docs.length + ' saved documents · ' + new Date().toISOString() });
        return loadOf(JSON.stringify(admin));
      }
    }
    return loadOf(raw);
  }
  async mutate(scope: FullScope, feature: string, action: string, payload: string,
    mutationId: string, accept?: () => boolean): Promise<FullLoad<string>> {
    const key = this.check(scope, feature);
    if (mutationId.length === 0 || mutationId.length > 160)
      throw new Error('Invalid mutation');
    for (const mutation of this.snapshot.mutations) {
      if (mutation.scope === key && mutation.feature === feature && mutation.mutationId === mutationId) {
        const saved = entryFor(this.snapshot, key, feature);
        return loadOf(saved === null ? '{"items":[]}' : saved.value);
      }
    }
    // A 32 MiB private attachment expands to about 43 MiB in Base64.
    // Only upload requests get the larger limit. Stored responses never carry the bytes.
    validateDocument(payload, feature === 'media' && action === 'upload' && this.transport !== null ?
      48 * 1024 * 1024 : 4194304);
    let value = payload;
    if (this.transport !== null && !privateLocal(feature)) {
      value = await this.transport.call('mutate', scope, feature, '', action, payload, mutationId);
    } else if (action !== 'replace' && this.controlledLocal && !privateLocal(feature)) {
      const saved = entryFor(this.snapshot, key, feature);
      value = controlledAction(feature, action, payload,
        saved === null ? controlledRead(feature, scope) : saved.value, scope);
      if (feature === 'jetpack' && action === 'scan') {
        const record = entryFor(this.snapshot, key, 'admin');
        const admin = JSON.parse(record ? record.value : controlledRead('admin', scope)) as FullAdminDocument;
        const tools = JSON.parse(value) as FullJetpackDocument;
        const attention = admin.plugins.filter((plugin: FullPlugin) => plugin.installed && plugin.active && !plugin.autoUpdate);
        tools.scans[0].issues = attention.length;
        tools.scans[0].detail = attention.length ? 'Local check · automatic updates off for ' +
          attention.map((plugin: FullPlugin) => plugin.name).join(', ') : 'All active local plugins have automatic updates enabled';
        value = JSON.stringify(tools);
      }
    } else if (action !== 'replace' || (!this.controlledLocal && !privateLocal(feature))) {
      return { phase: 'unavailable', data: null, stale: false, error: 'A configured service is required' };
    }
    if (accept !== undefined && !accept()) throw new Error('Site or permission changed');
    validateDocument(value);
    const next = copySnapshot(this.snapshot);
    let entry = entryFor(next, key, feature);
    if (entry === null) { entry = { scope: key, feature: feature, value: value, localValue: null }; next.entries.push(entry); }
    else entry.value = value;
    if (this.transport === null && feature === 'reader' && action === 'reblog') {
      const request = JSON.parse(payload) as ReblogRequest;
      const reader = JSON.parse(value) as FullControlledReader;
      const article = reader.articles.find((row: FullControlledArticle) => row.id === request.postId);
      if (!article) throw new Error('Choose a local article first');
      const posts = entryFor(next, key, 'posts');
      const collection = JSON.parse(posts === null ? '{"items":[]}' : posts.value) as FullContentEnvelope;
      const post = emptyContentItem();
      post.id = 'reblog-' + mutationId;
      post.status = 'published';
      post.title = article.title;
      post.body = request.note + '\n\n' + article.body + '\n— ' + article.author + ' · ' + article.source;
      post.author = 'Local editor';
      post.revision = 1;
      collection.items.unshift(post);
      const updated = JSON.stringify(collection);
      validateDocument(updated);
      if (posts !== null) posts.value = updated;
      else next.entries.push({ scope: key, feature: 'posts', value: updated, localValue: null });
    }
    next.mutations.push({ scope: key, feature: feature, mutationId: mutationId });
    if (next.mutations.length > 4096) next.mutations = next.mutations.slice(next.mutations.length - 4096);
    this.commit(next);
    return loadOf(value);
  }
  async saveLocal(scope: FullScope, feature: string, value: string): Promise<void> {
    if (this.transport === null && !this.controlledLocal && !privateLocal(feature))
      throw new Error('Full service is not configured');
    const key = this.check(scope, feature);
    if (value.length > 4194304) throw new Error('Local value is too large');
    const next = copySnapshot(this.snapshot);
    let entry = entryFor(next, key, feature);
    if (entry === null) { entry = { scope: key, feature: feature, value: '{"items":[]}', localValue: value }; next.entries.push(entry); }
    else entry.localValue = value;
    this.commit(next);
  }
  localValue(scope: FullScope, feature: string): string | null {
    const key = this.check(scope, feature);
    const entry = entryFor(this.snapshot, key, feature);
    return entry === null ? null : entry.localValue;
  }
}
