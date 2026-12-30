import { newFullId } from './FullContract';
import { FullController } from './FullController';
import { FullFeaturePort, FullFeatureState, FullLoad, FullScope, sameFullScope } from './FullContract';

// All feature documents are owned by FullRepository. A port only projects a
// document for its current site and never commits a pending edit to UI state.
export class FullDocumentPort implements FullFeaturePort {
  onChanged: (() => void) | null = null;
  private current: FullFeatureState = {
    load: { phase: 'idle', data: null, stale: false, error: null }, busy: false, error: null, revision: 0
  };
  private request: number = 0;
  private serial: number = 0;
  private retryIds: Map<string, string> = new Map<string, string>();
  private boundScope: FullScope | null = null;
  private boundGeneration: number = -1;

  constructor(protected controller: FullController, private feature: string) {}

  private publish(): void {
    this.current.revision += 1;
    if (this.onChanged !== null) this.onChanged();
  }

  open(scope: FullScope): void {
    this.request += 1;
    this.boundScope = { accountId: scope.accountId, siteId: scope.siteId, localId: scope.localId };
    this.boundGeneration = this.controller.generation();
    this.current = {
      load: { phase: 'idle', data: null, stale: false, error: null }, busy: false, error: null,
      revision: this.current.revision + 1
    };
    this.publish();
    void this.retry();
  }

  private bindingCurrent(): boolean {
    if (this.boundScope !== null && this.boundGeneration === this.controller.generation() &&
      sameFullScope(this.boundScope, this.controller.scope())) return true;
    if (this.current.load.phase !== 'idle' || this.current.busy) {
      this.request += 1;
      this.current = { load: { phase: 'idle', data: null, stale: false, error: null },
        busy: false, error: 'Site changed', revision: this.current.revision + 1 };
      this.publish();
    }
    return false;
  }
  state(): FullFeatureState { this.bindingCurrent(); return this.current; }
  isControlled(): boolean { return this.controller.isControlledLocal(); }
  can(action: string): boolean { return this.bindingCurrent() && this.controller.canAction(this.feature, action); }

  async retry(): Promise<void> {
    if (!this.bindingCurrent() || this.current.busy) return;
    const id: number = ++this.request;
    const previous: string | null = this.current.load.data;
    this.current.load = { phase: 'loading', data: previous, stale: previous !== null, error: null };
    this.publish();
    const result: FullLoad<string> = await this.controller.read(this.feature, '');
    if (id !== this.request) return;
    this.current.load = result;
    this.current.error = result.error;
    this.publish();
  }

  async replace(value: string): Promise<boolean> {
    if (!this.bindingCurrent()) return false;
    if (!this.can('replace')) { this.current.error = 'Permission changed'; this.publish(); return false; }
    if (this.current.busy) return false;
    const id: number = this.request;
    const scope: FullScope | null = this.controller.scope();
    if (scope === null) { this.current.error = 'Choose a site first'; this.publish(); return false; }
    this.current.busy = true;
    this.current.error = null;
    this.publish();
    this.serial += 1;
    const mutationId: string = this.feature + ':' + newFullId() + ':' + String(this.serial);
    try {
      const result: FullLoad<string> = await this.controller.mutate(this.feature, 'replace', value, mutationId);
      if (id !== this.request) return false;
      if (result.phase !== 'ready' && result.phase !== 'empty') {
        this.current.error = result.error === null ? 'Save did not complete' : result.error;
        return false;
      }
      this.current.load = result;
      return true;
    } catch (error) {
      if (id === this.request) this.current.error = (error as Error).message;
      return false;
    } finally {
      if (id === this.request) { this.current.busy = false; this.publish(); }
    }
  }

  async remote(action: string, payload: string): Promise<boolean> {
    if (!this.bindingCurrent()) return false;
    if (!this.can(action)) { this.current.error = 'Permission changed'; this.publish(); return false; }
    if (this.current.busy) return false;
    const id: number = this.request;
    const scope: FullScope | null = this.controller.scope();
    if (scope === null) { this.current.error = 'Choose a site first'; this.publish(); return false; }
    this.current.busy = true;
    this.current.error = null;
    this.publish();
    const retryKey: string = scope.accountId + '/' + String(scope.siteId) + '/' + String(scope.localId) + '/' + action + '/' + payload;
    const knownId: string | undefined = this.retryIds.get(retryKey);
    let mutationId: string = knownId === undefined ? '' : knownId;
    if (mutationId.length === 0) {
      this.serial += 1;
      mutationId = this.feature + ':' + action + ':' + newFullId() + ':' + String(this.serial);
      this.retryIds.set(retryKey, mutationId);
    }
    try {
      const result: FullLoad<string> = await this.controller.mutate(this.feature, action, payload, mutationId);
      if (id !== this.request) return false;
      if (result.phase !== 'ready') {
        this.current.error = result.error === null ? 'Service unavailable' : result.error;
        return false;
      }
      this.current.load = result;
      this.retryIds.delete(retryKey);
      return true;
    } catch (error) {
      if (id === this.request) this.current.error = (error as Error).message;
      return false;
    } finally {
      if (id === this.request) { this.current.busy = false; this.publish(); }
    }
  }

  dispose(): void {
    this.request += 1;
    this.boundScope = null;
    this.boundGeneration = -1;
    this.onChanged = null;
  }
}
