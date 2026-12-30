import { newFullId } from './FullContract';
import { FullController } from './FullController';
import { FullScope, sameFullScope } from './FullContract';

export interface FullWorkItem {
  id: string;
  entityId: string;
  operation: string;
  status: string;
  error: string;
  progress: number;
  created: number;
  payload?: string;
}
export interface FullWorkEnvelope { items: FullWorkItem[]; }

export class FullWorkQueue {
  onChanged: (() => void) | null = null;
  private rows: FullWorkItem[] = [];
  private busy: boolean = false;
  private scope: FullScope | null = null;
  private sequence: number = 0;
  private restorePending: Promise<void> = Promise.resolve();
  constructor(private controller: FullController, private feature: string) {}
  items(): FullWorkItem[] { return this.rows; }
  open(scope: FullScope): void { this.scope = scope; this.rows = []; this.restorePending = this.restore(); }
  private async restore(): Promise<void> {
    if (!this.scope || !sameFullScope(this.scope, this.controller.scope())) return;
    const generation = this.controller.generation();
    const loaded = await this.controller.read(this.feature, '');
    if (generation !== this.controller.generation() || !sameFullScope(this.scope, this.controller.scope()) || !loaded.data || loaded.phase === 'error') return;
    const parsed = JSON.parse(loaded.data) as FullWorkEnvelope;
    if (!Array.isArray(parsed.items)) return;
    let recovered = false;
    for (const item of parsed.items) {
      if (item.status === 'uploading') {
        item.status = 'failed'; item.progress = 0;
        item.error = 'Interrupted before confirmation. Check the destination before retrying.';
        recovered = true;
      }
    }
    if (recovered) {
      const result = await this.controller.mutate(this.feature, 'replace', JSON.stringify(parsed),
        this.feature + ':recover:' + newFullId() + ':' + (++this.sequence));
      if (result.phase !== 'ready' || generation !== this.controller.generation()) return;
    }
    this.rows = parsed.items;
    if (this.onChanged) this.onChanged();
  }
  private async persist(next: FullWorkItem[]): Promise<boolean> {
    if (this.busy || !this.scope || !sameFullScope(this.scope, this.controller.scope())) return false;
    const generation = this.controller.generation();
    this.busy = true;
    try {
      const result = await this.controller.mutate(this.feature, 'replace', JSON.stringify({ items: next }),
        this.feature + ':' + newFullId() + ':' + (++this.sequence));
      if (generation !== this.controller.generation() || (result.phase !== 'ready' && result.phase !== 'empty')) return false;
      this.rows = next; if (this.onChanged) this.onChanged(); return true;
    } finally { this.busy = false; }
  }
  async enqueue(entityId: string, operation: string, payload: string = ''): Promise<boolean> {
    await this.restorePending;
    for (const item of this.rows) if (item.entityId === entityId && item.operation === operation && item.status !== 'complete') return false;
    const job: FullWorkItem = { id: 'job-' + newFullId() + '-' + (++this.sequence), entityId: entityId,
      operation: operation, status: 'queued', error: '', progress: 0, created: Date.now(), payload: payload };
    return this.persist(this.rows.concat([job]));
  }
  async update(id: string, status: string, progress: number, error: string): Promise<boolean> {
    await this.restorePending;
    const job = this.rows.find((item: FullWorkItem) => item.id === id);
    if (!job) return false;
    const next = this.rows.map((item: FullWorkItem) => item.id === id ? {
      id: item.id, entityId: item.entityId, operation: item.operation, status: status,
      error: error, progress: progress, created: item.created, payload: item.payload } as FullWorkItem : item);
    return this.persist(next);
  }
  async cancel(id: string): Promise<boolean> { await this.restorePending; return this.persist(this.rows.filter((item: FullWorkItem) => item.id !== id)); }
}
