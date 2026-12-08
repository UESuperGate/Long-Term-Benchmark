/* Platform leaves of the Signal sticker slice. Do not change this file. */

export interface Cancellable {
  cancel(): void;
}

export interface MainScheduler {
  post(block: () => void): void;
  postDelayed(delayMs: number, block: () => void): Cancellable;
}

export interface BackgroundExecutor {
  execute(block: () => void): void;
}

export interface WallClock {
  currentTimeMillis(): number;
}

export type DbRow = Record<string, Object | null>;

export interface SqlTable {
  rows: DbRow[];
  insert(values: DbRow): number;
  delete(row: DbRow): void;
}

export interface SqlDatabase {
  table(name: string): SqlTable;
}

export interface BlobStore {
  write(data: string): string;
  read(path: string): string;
  delete(path: string): void;
}

export interface RemoteConfigValues {
  internalUser: boolean;
}

export interface AccountValues {
  isMultiDevice: boolean;
}

export interface Job {
  factoryKey: string;
  serialize(): Record<string, Object | null>;
}

export interface JobManager {
  add(job: Job): void;
}

export interface StorageService {
  scheduleSyncForDataChange(): void;
}

export interface MessageSender {
  sendSticker(packId: string, packKey: string, stickerId: number, emoji: string): void;
}

export interface PlatformUi {
  showSnackbar(message: string, args: Object[]): void;
  startActivity(activity: string, extras: Record<string, Object | null>): void;
}
