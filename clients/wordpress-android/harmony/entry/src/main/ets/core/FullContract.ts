import { Scope } from './MigrationContract';

export type FullScope = Scope;
export type FullPhase = 'idle' | 'loading' | 'ready' | 'empty' | 'error' | 'unavailable';
export interface FullLoad<T> {
  phase: FullPhase;
  data: T | null;
  stale: boolean;
  error: string | null;
}
export interface FullCapabilities {
  posts: boolean;
  media: boolean;
  comments: boolean;
  notifications: boolean;
  mySite: boolean;
  admin: boolean;
  reader: boolean;
  jetpack: boolean;
  remoteEffects: boolean;
}
export interface FullFeatureState {
  load: FullLoad<string>;
  busy: boolean;
  error: string | null;
  revision: number;
}
export interface FullRepository {
  read(scope: FullScope, feature: string, query: string): Promise<FullLoad<string>>;
  mutate(scope: FullScope, feature: string, action: string, payload: string, mutationId: string, accept?: () => boolean): Promise<FullLoad<string>>;
  saveLocal(scope: FullScope, feature: string, value: string): Promise<void>;
}
export interface FullFeaturePort {
  onChanged: (() => void) | null;
  open(scope: FullScope): void;
  state(): FullFeatureState;
  retry(): Promise<void>;
  dispose(): void;
}
export function fullScopeKey(scope: FullScope): string {
  return scope.accountId + '/' + String(scope.siteId) + '/' + String(scope.localId);
}
export function sameFullScope(a: FullScope | null, b: FullScope | null): boolean {
  if (a === null || b === null) return a === b;
  return a.accountId === b.accountId && a.siteId === b.siteId && a.localId === b.localId;
}
export function validFullScope(scope: FullScope): boolean {
  return scope.accountId.length > 0 && scope.accountId.length <= 128 &&
    Number.isSafeInteger(scope.siteId) && Number.isSafeInteger(scope.localId) &&
    scope.siteId >= 0 && scope.localId > 0;
}
export function fullIdle(): FullLoad<string> {
  return { phase: 'idle', data: null, stale: false, error: null };
}
export function fullError(message: string, prior: string | null): FullLoad<string> {
  return { phase: 'error', data: prior, stale: prior !== null, error: message };
}

// A process nonce distinguishes fresh loaders that share a frozen clock. A sequence
// distinguishes multiple new operations in one tick. Explicit retry IDs take priority.
const instanceId = Math.random().toString(36).slice(2) + Math.random().toString(36).slice(2);
let operationSequence: number = 0;
export function newFullId(): string {
  operationSequence++;
  return Date.now().toString(36) + '-' + instanceId + '-' + operationSequence.toString(36);
}
