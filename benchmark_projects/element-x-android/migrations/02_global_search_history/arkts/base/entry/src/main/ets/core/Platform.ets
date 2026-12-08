/*
 * Platform helpers of libraries/featureflag and libraries/core (Element X Android v26.09.2), reduced to
 * what the global search screen needs. [Poller] stands in for `while (condition) delay(intervalMs)` loops
 * launched in a coroutine scope.
 */
export enum FeatureFlags {
  MessageSearch = 'MessageSearch'
}

export interface FeatureFlagService {
  isFeatureEnabled(flag: FeatureFlags): boolean;
}

/** A launched job which can be cancelled. */
export interface Cancellable {
  cancel(): void;
}

export type PollCondition = () => boolean;
export type PollDone = () => void;

export interface Poller {
  /**
   * Re-evaluates [condition] every [intervalMs] milliseconds and calls [onDone] once it returns false.
   * The returned job stops polling when cancelled.
   */
  pollWhile(intervalMs: number, condition: PollCondition, onDone: PollDone): Cancellable;
}

export enum AsyncStatus {
  Uninitialized = 'uninitialized',
  Loading = 'loading',
  Success = 'success'
}

/** Mirrors libraries/architecture AsyncData. */
export class AsyncData<T> {
  status: AsyncStatus;
  data: T | null;

  constructor(status: AsyncStatus, data: T | null = null) {
    this.status = status;
    this.data = data;
  }

  static uninitialized<T>(): AsyncData<T> {
    return new AsyncData<T>(AsyncStatus.Uninitialized);
  }

  static loading<T>(): AsyncData<T> {
    return new AsyncData<T>(AsyncStatus.Loading);
  }

  static success<T>(data: T): AsyncData<T> {
    return new AsyncData<T>(AsyncStatus.Success, data);
  }
}
