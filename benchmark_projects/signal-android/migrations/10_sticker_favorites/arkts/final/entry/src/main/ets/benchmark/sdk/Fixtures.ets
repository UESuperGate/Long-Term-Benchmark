/* Fixture-backed implementations of sdk leaves for ArkTS Signal stickers slice. Do not change this file. */
import {
  AccountValues,
  BackgroundExecutor,
  BlobStore,
  Cancellable,
  DbRow,
  Job,
  JobManager,
  MainScheduler,
  MessageSender,
  PlatformUi,
  RemoteConfigValues,
  SqlDatabase,
  SqlTable,
  StorageService,
  WallClock
} from '../../sdk/Sdk';

export class EffectLog {
  rows: Record<string, Object | null>[] = [];

  emit(row: Record<string, Object | null>): void {
    this.rows.push(row);
  }

  clear(): void {
    this.rows = [];
  }
}

class ClockTask {
  time: number;
  seq: number;
  block: () => void;
  cancelled: boolean = false;

  constructor(time: number, seq: number, block: () => void) {
    this.time = time;
    this.seq = seq;
    this.block = block;
  }
}

class TaskCancellable implements Cancellable {
  private task: ClockTask;
  constructor(task: ClockTask) { this.task = task; }
  cancel(): void { this.task.cancelled = true; }
}

export class FixtureClock implements MainScheduler, WallClock {
  now: number = 1000000;
  private seq: number = 0;
  private tasks: ClockTask[] = [];

  currentTimeMillis(): number {
    return this.now;
  }

  post(block: () => void): void {
    this.postDelayed(0, block);
  }

  postDelayed(delayMs: number, block: () => void): Cancellable {
    this.seq += 1;
    const task = new ClockTask(this.now + delayMs, this.seq, block);
    this.tasks.push(task);
    return new TaskCancellable(task);
  }

  advance(ms: number): void {
    this.now += ms;
  }

  drainDue(): void {
    while (true) {
      let bestIdx = -1;
      for (let i = 0; i < this.tasks.length; i++) {
        const t = this.tasks[i];
        if (t.cancelled || t.time > this.now) {
          continue;
        }
        if (bestIdx < 0) {
          bestIdx = i;
        } else {
          const cur = this.tasks[bestIdx];
          if (t.time < cur.time || (t.time === cur.time && t.seq < cur.seq)) {
            bestIdx = i;
          }
        }
      }
      if (bestIdx < 0) {
        break;
      }
      const next = this.tasks.splice(bestIdx, 1)[0];
      next.block();
    }
    this.tasks = this.tasks.filter((t: ClockTask) => !t.cancelled);
  }
}

export class FixtureExecutor implements BackgroundExecutor {
  private queue: (() => void)[] = [];

  execute(block: () => void): void {
    this.queue.push(block);
  }

  drain(): boolean {
    if (this.queue.length === 0) {
      return false;
    }
    while (this.queue.length > 0) {
      const fn = this.queue.shift();
      if (fn !== undefined) {
        fn();
      }
    }
    return true;
  }
}

function cloneRow(src: DbRow): DbRow {
  const copy: DbRow = {};
  const keys = Object.keys(src);
  for (const k of keys) {
    copy[k] = src[k];
  }
  return copy;
}

export class FixtureSqlTable implements SqlTable {
  rows: DbRow[] = [];
  private nextId: number = 1;

  constructor(initialRows: DbRow[]) {
    for (const raw of initialRows) {
      const copy = cloneRow(raw);
      const id = copy['_id'];
      if (typeof id === 'number') {
        if (id >= this.nextId) {
          this.nextId = id + 1;
        }
      } else {
        copy['_id'] = this.nextId;
        this.nextId += 1;
      }
      this.rows.push(copy);
    }
  }

  insert(values: DbRow): number {
    const copy = cloneRow(values);
    const idVal = copy['_id'];
    let assigned: number;
    if (typeof idVal === 'number') {
      assigned = idVal;
      if (assigned >= this.nextId) {
        this.nextId = assigned + 1;
      }
    } else {
      assigned = this.nextId;
      this.nextId += 1;
      copy['_id'] = assigned;
    }
    this.rows.push(copy);
    return assigned;
  }

  delete(row: DbRow): void {
    const idx = this.rows.indexOf(row);
    if (idx >= 0) {
      this.rows.splice(idx, 1);
    }
  }
}

export class FixtureSqlDatabase implements SqlDatabase {
  private tables: Map<string, FixtureSqlTable> = new Map<string, FixtureSqlTable>();

  constructor(given: Record<string, Object>) {
    const dbObj = given['database'] !== undefined ? (given['database'] as Record<string, Object>) : ({} as Record<string, Object>);
    for (const name of ['sticker_pack', 'sticker', 'attachment']) {
      const arr = Array.isArray(dbObj[name]) ? (dbObj[name] as DbRow[]) : [];
      const table = new FixtureSqlTable(arr);
      if (name === 'sticker' && dbObj['seedFavorites'] !== undefined && typeof dbObj['seedFavorites'] === 'object') {
        const seed = dbObj['seedFavorites'] as Record<string, Object>;
        const packId = typeof seed['packId'] === 'string' ? (seed['packId'] as string) : '';
        const count = typeof seed['count'] === 'number' ? (seed['count'] as number) : 0;
        const filePath = typeof seed['filePath'] === 'string' ? (seed['filePath'] as string) : '';
        const baseFav = typeof seed['baseFavoritedAt'] === 'number' ? (seed['baseFavoritedAt'] as number) : 100;
        for (let i = 1; i <= count; i++) {
          const row: DbRow = {};
          row['pack_id'] = packId;
          row['sticker_id'] = i;
          row['cover'] = 0;
          row['emoji'] = '⭐';
          row['content_type'] = 'image/webp';
          row['file_path'] = filePath;
          row['last_used'] = 0;
          row['favorited_at'] = baseFav + i;
          table.insert(row);
        }
      }
      this.tables.set(name, table);
    }
  }

  table(name: string): SqlTable {
    let t = this.tables.get(name);
    if (t === undefined) {
      t = new FixtureSqlTable([]);
      this.tables.set(name, t);
    }
    return t;
  }
}

export class FixtureBlobStore implements BlobStore {
  private files: Map<string, string> = new Map<string, string>();
  private failReads: Set<string> = new Set<string>();
  private nextBlobId: number = 1;
  private log: EffectLog;

  constructor(given: Record<string, Object>, log: EffectLog) {
    this.log = log;
    const blobs = given['blobs'];
    if (blobs !== undefined && typeof blobs === 'object') {
      const rec = blobs as Record<string, Object>;
      for (const path of Object.keys(rec)) {
        const val = rec[path];
        if (typeof val === 'string') {
          this.files.set(path, val);
        }
      }
    }
    const fails = given['failBlobReads'];
    if (Array.isArray(fails)) {
      const failsArr = fails as Object[];
      for (let i = 0; i < failsArr.length; i++) {
        const item = failsArr[i];
        if (typeof item === 'string') {
          this.failReads.add(item);
        }
      }
    }
  }

  write(data: string): string {
    const path = `/data/blobs/sticker_${this.nextBlobId}.webp`;
    this.nextBlobId += 1;
    this.files.set(path, data);
    const row: Record<string, Object | null> = {};
    row['name'] = 'blobWrite';
    row['path'] = path;
    this.log.emit(row);
    return path;
  }

  read(path: string): string {
    if (this.failReads.has(path)) {
      throw new Error(`corrupt blob at ${path}`);
    }
    const data = this.files.get(path);
    if (data === undefined) {
      throw new Error(`missing blob at ${path}`);
    }
    return data;
  }

  delete(path: string): void {
    if (this.files.delete(path)) {
      const row: Record<string, Object | null> = {};
      row['name'] = 'blobDelete';
      row['path'] = path;
      this.log.emit(row);
    }
  }

  exists(path: string | null): boolean {
    return path !== null && this.files.has(path);
  }
}

export class FixtureRemoteConfig implements RemoteConfigValues {
  internalUser: boolean;
  constructor(given: Record<string, Object>) {
    this.internalUser = given['internalUser'] === undefined ? true : Boolean(given['internalUser']);
  }
}

export class FixtureAccountValues implements AccountValues {
  isMultiDevice: boolean;
  constructor(given: Record<string, Object>) {
    this.isMultiDevice = given['isMultiDevice'] === undefined ? false : Boolean(given['isMultiDevice']);
  }
}

export class FixtureJobManager implements JobManager {
  private log: EffectLog;
  constructor(log: EffectLog) { this.log = log; }

  add(job: Job): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'enqueueJob';
    row['factoryKey'] = job.factoryKey;
    row['data'] = job.serialize();
    this.log.emit(row);
  }
}

export class FixtureStorageService implements StorageService {
  private log: EffectLog;
  constructor(log: EffectLog) { this.log = log; }

  scheduleSyncForDataChange(): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'scheduleStorageSync';
    this.log.emit(row);
  }
}

export class FixtureMessageSender implements MessageSender {
  private log: EffectLog;
  constructor(log: EffectLog) { this.log = log; }

  sendSticker(packId: string, packKey: string, stickerId: number, emoji: string): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'sendSticker';
    row['packId'] = packId;
    row['packKey'] = packKey;
    row['stickerId'] = stickerId;
    row['emoji'] = emoji;
    this.log.emit(row);
  }
}

export class FixturePlatformUi implements PlatformUi {
  private log: EffectLog;
  constructor(log: EffectLog) { this.log = log; }

  showSnackbar(message: string, args: Object[]): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'snackbar';
    row['message'] = message;
    row['args'] = args;
    this.log.emit(row);
  }

  startActivity(activity: string, extras: Record<string, Object | null>): void {
    const row: Record<string, Object | null> = {};
    row['name'] = 'startActivity';
    row['activity'] = activity;
    row['extras'] = extras;
    this.log.emit(row);
  }
}
