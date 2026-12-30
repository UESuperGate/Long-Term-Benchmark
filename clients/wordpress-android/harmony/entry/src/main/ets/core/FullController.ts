import { FullCapabilities, FullLoad, FullRepository, FullScope, fullError, fullIdle,
  fullScopeKey, sameFullScope, validFullScope } from './FullContract';

export class FullController {
  private activeScope: FullScope | null = null;
  private epoch: number = 0;
  private cacheEpoch: number = 0;
  private loads: Map<string, FullLoad<string>> = new Map<string, FullLoad<string>>();
  private requests: Map<string, number> = new Map<string, number>();
  private queries: Map<string, string> = new Map<string, string>();
  private denied: Set<string> = new Set<string>();
  private restrictions: Map<string, string[]> = new Map<string, string[]>();
  private permissionVersion: Map<string, number> = new Map<string, number>();
  private locks: Set<string> = new Set<string>();
  constructor(private repository: FullRepository, private changed: () => void,
    private remoteEnabled: boolean = false, private controlledLocal: boolean = true) {}
  open(scope: FullScope | null): void {
    if (sameFullScope(this.activeScope, scope)) return;
    if (scope !== null && !validFullScope(scope)) throw new Error('Invalid selected site');
    this.activeScope = scope === null ? null : {
      accountId: scope.accountId, siteId: scope.siteId, localId: scope.localId
    };
    this.epoch += 1;
    this.loads.clear();
    this.requests.clear();
    this.queries.clear();
    this.changed();
  }
  scope(): FullScope | null { return this.activeScope; }
  isControlledLocal(): boolean { return this.controlledLocal && !this.remoteEnabled; }
  isRemote(): boolean { return this.remoteEnabled; }
  generation(): number { return this.epoch; }
  clearCachedReads(): void {
    this.cacheEpoch += 1;
    this.loads.clear();
    this.requests.clear();
    this.queries.clear();
    this.changed();
  }
  setWritable(scope: FullScope, feature: string, writable: boolean): void {
    if (!sameFullScope(scope, this.activeScope)) return;
    const key = fullScopeKey(scope) + '/' + feature;
    if (this.denied.has(key) === !writable) return;
    if (writable) this.denied.delete(key);
    else this.denied.add(key);
    this.permissionVersion.set(key, (this.permissionVersion.get(key) || 0) + 1);
    this.changed();
  }
  private writable(feature: string): boolean {
    return this.activeScope !== null && (this.remoteEnabled || this.controlledLocal) &&
      !this.denied.has(fullScopeKey(this.activeScope) + '/' + feature);
  }
  capabilities(): FullCapabilities {
    const hasSite = this.activeScope !== null && (this.remoteEnabled || this.controlledLocal);
    return { posts: this.writable('posts'), media: this.writable('media'), comments: this.writable('comments'),
      notifications: this.writable('notifications'), mySite: this.writable('mysite'), admin: this.writable('admin'),
      reader: this.writable('reader'), jetpack: this.writable('jetpack'), remoteEffects: hasSite && this.remoteEnabled };
  }
  state(feature: string): FullLoad<string> { return this.loads.get(feature) || fullIdle(); }
  setDeniedActions(scope: FullScope, feature: string, actions: string[]): void {
    if (!sameFullScope(scope, this.activeScope)) return;
    const key = fullScopeKey(scope) + '/' + feature;
    const next = actions.slice().sort();
    if (JSON.stringify(next) === JSON.stringify(this.restrictions.get(key) || [])) return;
    this.restrictions.set(key, next);
    this.permissionVersion.set(key, (this.permissionVersion.get(key) || 0) + 1);
    this.changed();
  }
  canAction(feature: string, action: string): boolean {
    if (!this.activeScope || !this.canMutate(feature)) return false;
    const actions = this.restrictions.get(fullScopeKey(this.activeScope) + '/' + feature);
    if (action === 'reblog' && !this.canAction('posts', 'publish')) return false;
    return !actions || !actions.includes(action);
  }
  private canMutate(feature: string): boolean {
    const caps = this.capabilities();
    if (feature === 'posts') return caps.posts;
    if (feature === 'media') return caps.media;
    if (feature === 'comments') return caps.comments;
    if (feature === 'notifications') return caps.notifications;
    if (feature === 'mysite') return caps.mySite;
    if (feature === 'admin') return caps.admin;
    if (feature === 'reader') return caps.reader && this.activeScope !== null;
    if (feature === 'jetpack') return caps.jetpack;
    if (feature === 'post-queue' || feature === 'posts-editor') return caps.posts;
    if (feature === 'media-queue') return caps.media;
    if (feature === 'comment-drafts' || feature === 'comment-undo') return caps.comments;
    return feature === 'notification-settings' && caps.notifications;
  }
  async read(feature: string, query: string): Promise<FullLoad<string>> {
    const scope = this.activeScope;
    if (scope === null) return { phase: 'unavailable', data: null, stale: false, error: 'Select a site' };
    const previous = this.loads.get(feature);
    const prior = previous === undefined ? null : previous.data;
    const serial = (this.requests.get(feature) || 0) + 1;
    this.requests.set(feature, serial);
    this.queries.set(feature, query);
    const epoch = this.epoch;
    const cacheEpoch = this.cacheEpoch;
    this.loads.set(feature, { phase: 'loading', data: prior, stale: prior !== null, error: null });
    this.changed();
    try {
      const result = await this.repository.read(scope, feature, query);
      if (epoch !== this.epoch || cacheEpoch !== this.cacheEpoch || !sameFullScope(this.activeScope, scope) ||
        this.requests.get(feature) !== serial || this.queries.get(feature) !== query) return this.state(feature);
      this.loads.set(feature, result);
      this.changed();
      return result;
    } catch (error) {
      if (epoch !== this.epoch || cacheEpoch !== this.cacheEpoch || !sameFullScope(this.activeScope, scope) ||
        this.requests.get(feature) !== serial || this.queries.get(feature) !== query) return this.state(feature);
      const failed = fullError((error as Error).message || 'Request failed', prior);
      this.loads.set(feature, failed);
      this.changed();
      return failed;
    }
  }
  async mutate(feature: string, action: string, payload: string,
    mutationId: string): Promise<FullLoad<string>> {
    const scope = this.activeScope;
    if (scope === null) return { phase: 'unavailable', data: null, stale: false, error: 'Select a site' };
    if (!this.canAction(feature, action)) {
      return { phase: 'unavailable', data: null, stale: false, error: 'This action is unavailable' };
    }
    const lock = fullScopeKey(scope) + '/' + feature;
    const postLock = fullScopeKey(scope) + '/posts';
    if (this.locks.has(lock) || (action === 'reblog' && this.locks.has(postLock))) return { phase: 'error', data: this.state(feature).data,
      stale: this.state(feature).data !== null, error: 'An action is already pending' };
    this.locks.add(lock);
    if (action === 'reblog') this.locks.add(postLock);
    const epoch = this.epoch;
    const prior = this.state(feature).data;
    try {
      const permissionKey = fullScopeKey(scope) + '/' + (feature === 'posts-editor' || feature === 'post-queue' ?
        'posts' : feature === 'media-queue' ? 'media' : feature === 'notification-settings' ? 'notifications' : feature);
      const version = this.permissionVersion.get(permissionKey);
      const accept = (): boolean => epoch === this.epoch && sameFullScope(this.activeScope, scope) &&
        this.permissionVersion.get(permissionKey) === version && this.canAction(feature, action);
      const result = await this.repository.mutate(scope, feature, action, payload, mutationId, accept);
      if (!accept()) return fullError('Site or permission changed', null);
      if (epoch === this.epoch && sameFullScope(this.activeScope, scope) &&
        this.canMutate(feature) &&
        result.phase !== 'unavailable' && result.phase !== 'error') {
        this.requests.set(feature, (this.requests.get(feature) || 0) + 1);
        this.loads.set(feature, result);
        this.changed();
      }
      return result;
    } catch (error) {
      const failed = fullError((error as Error).message || 'Action failed', prior);
      if (epoch === this.epoch && sameFullScope(this.activeScope, scope) &&
        this.canMutate(feature)) {
        this.loads.set(feature, failed);
        this.changed();
      }
      return failed;
    } finally {
      this.locks.delete(lock);
      if (action === 'reblog') this.locks.delete(postLock);
    }
  }
  async saveLocal(feature: string, value: string): Promise<void> {
    const scope = this.activeScope;
    if (scope === null) throw new Error('Select a site');
    if (!this.canMutate(feature)) throw new Error('This action is unavailable');
    await this.repository.saveLocal(scope, feature, value);
    if (sameFullScope(this.activeScope, scope)) this.changed();
  }
}
