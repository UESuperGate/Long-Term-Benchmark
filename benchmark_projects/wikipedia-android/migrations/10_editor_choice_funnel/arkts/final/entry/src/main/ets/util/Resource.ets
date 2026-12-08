/* Port of util/Resource.kt (r/50610) with a minimal StateFlow stand-in: observers see every value set on the main thread. */
export class Resource<T> {
  kind(): string {
    return 'idle';
  }
}

export class Loading<T> extends Resource<T> {
  kind(): string {
    return 'loading';
  }
}

export class Success<T> extends Resource<T> {
  data: T;

  constructor(data: T) {
    super();
    this.data = data;
  }

  kind(): string {
    return 'success';
  }
}

export class Failure<T> extends Resource<T> {
  throwable: Error;

  constructor(throwable: Error) {
    super();
    this.throwable = throwable;
  }

  kind(): string {
    return 'error';
  }
}

export type Collector<T> = (value: T) => void;

export class MutableStateFlow<T> {
  private collectors: Collector<T>[] = [];
  private current: T;

  constructor(initial: T) {
    this.current = initial;
  }

  get value(): T {
    return this.current;
  }

  set value(v: T) {
    this.current = v;
    for (const collector of this.collectors.slice()) {
      collector(v);
    }
  }

  /** Like `collectLatest` started on the main thread: receives the current value, then every new one. */
  collect(collector: Collector<T>): void {
    this.collectors.push(collector);
    collector(this.current);
  }
}
