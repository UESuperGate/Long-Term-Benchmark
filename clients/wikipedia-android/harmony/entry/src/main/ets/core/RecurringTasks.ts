// Ported from org.wikipedia.recurring.*
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export interface RecurringTask {
  readonly name: string;
  shouldRun(lastRunMs: number, nowMs: number): boolean;
  run(lastRunMs: number, nowMs: number): Promise<void>;
}

export interface RecurringTaskStore {
  getLastRun(name: string): number;
  setLastRun(name: string, timestampMs: number): void;
}

export class InMemoryRecurringTaskStore implements RecurringTaskStore {
  private lastRuns: Record<string, number> = {};

  getLastRun(name: string): number {
    return Object.prototype.hasOwnProperty.call(this.lastRuns, name) ? this.lastRuns[name] : 0;
  }

  setLastRun(name: string, timestampMs: number): void {
    this.lastRuns[name] = timestampMs;
  }

  snapshot(): Record<string, number> {
    const out: Record<string, number> = {};
    Object.keys(this.lastRuns).forEach((k: string) => {
      out[k] = this.lastRuns[k];
    });
    return out;
  }
}

export const ONE_DAY_MS: number = 24 * 60 * 60 * 1000;
export const THIRTY_DAYS_MS: number = 30 * ONE_DAY_MS;

export class DailyEventTask implements RecurringTask {
  readonly name: string = 'daily_event_task';
  private readonly callback: (nowMs: number) => Promise<void> | void;

  constructor(callback: (nowMs: number) => Promise<void> | void) {
    this.callback = callback;
  }

  shouldRun(lastRunMs: number, nowMs: number): boolean {
    return nowMs - lastRunMs > ONE_DAY_MS;
  }

  async run(_lastRunMs: number, nowMs: number): Promise<void> {
    await this.callback(nowMs);
  }
}

export class TalkOfflineCleanupTask implements RecurringTask {
  readonly name: string = 'talk_offline_cleanup_task';
  private readonly cleanup: (cutoffMs: number) => Promise<void> | void;

  constructor(cleanup: (cutoffMs: number) => Promise<void> | void) {
    this.cleanup = cleanup;
  }

  shouldRun(lastRunMs: number, nowMs: number): boolean {
    return nowMs - lastRunMs > ONE_DAY_MS;
  }

  async run(_lastRunMs: number, nowMs: number): Promise<void> {
    await this.cleanup(nowMs - THIRTY_DAYS_MS);
  }
}

export class CategoriesTableCleanupTask implements RecurringTask {
  readonly name: string = 'categories_cleanup_task';
  private readonly cleanup: (cutoffMs: number) => Promise<void> | void;

  constructor(cleanup: (cutoffMs: number) => Promise<void> | void) {
    this.cleanup = cleanup;
  }

  shouldRun(lastRunMs: number, nowMs: number): boolean {
    return nowMs - lastRunMs > ONE_DAY_MS;
  }

  async run(_lastRunMs: number, nowMs: number): Promise<void> {
    await this.cleanup(nowMs - THIRTY_DAYS_MS);
  }
}

export class RecurringTasksExecutor {
  private readonly tasks: RecurringTask[];
  private readonly store: RecurringTaskStore;
  private readonly now: () => number;

  constructor(tasks: RecurringTask[], store: RecurringTaskStore, now: () => number = () => Date.now()) {
    this.tasks = tasks;
    this.store = store;
    this.now = now;
  }

  async run(): Promise<string[]> {
    const executed: string[] = [];
    const currentNow = this.now();
    for (let i = 0; i < this.tasks.length; i++) {
      const task = this.tasks[i];
      const lastRun = this.store.getLastRun(task.name);
      if (task.shouldRun(lastRun, currentNow)) {
        await task.run(lastRun, currentNow);
        this.store.setLastRun(task.name, currentNow);
        executed.push(task.name);
      }
    }
    return executed;
  }
}
