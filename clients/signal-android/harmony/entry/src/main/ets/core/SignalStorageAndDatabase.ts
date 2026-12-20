// Ported from org.thoughtcrime.securesms.{database, keyvalue, migrations, preferences, storage, backup, restore} + paging/lib
// Source boundary: Signal Android v7.40.2 (556bcda58ae6).

export class SignalKeyValueStore {
  private values: Record<string, string> = {};

  putString(key: string, value: string): void {
    this.values[key] = value;
  }

  getString(key: string, fallback: string = ''): string {
    return Object.prototype.hasOwnProperty.call(this.values, key) ? this.values[key] : fallback;
  }

  putBoolean(key: string, value: boolean): void {
    this.values[key] = value ? 'true' : 'false';
  }

  getBoolean(key: string, fallback: boolean = false): boolean {
    const raw = this.getString(key, '');
    if (raw === 'true') return true;
    if (raw === 'false') return false;
    return fallback;
  }
}

export interface SchemaMigrationStep {
  version: number;
  name: string;
}

export function pendingMigrations(currentVersion: number, targetVersion: number): number[] {
  const out: number[] = [];
  for (let v = currentVersion + 1; v <= targetVersion; v++) {
    out.push(v);
  }
  return out;
}

export function normalizeBackupPassphrase(rawDigits: string): string | null {
  const digits = rawDigits.replace(/\D+/g, '');
  if (digits.length !== 30) {
    return null;
  }
  const groups: string[] = [];
  for (let i = 0; i < 30; i += 5) {
    groups.push(digits.slice(i, i + 5));
  }
  return groups.join(' ');
}

export interface StorageBreakdownSummary {
  photosBytes: number;
  videosBytes: number;
  filesBytes: number;
  audioBytes: number;
  totalBytes: number;
}

export function computeStorageBreakdown(photos: number, videos: number, files: number, audio: number): StorageBreakdownSummary {
  const p = Math.max(0, photos);
  const v = Math.max(0, videos);
  const f = Math.max(0, files);
  const a = Math.max(0, audio);
  return { photosBytes: p, videosBytes: v, filesBytes: f, audioBytes: a, totalBytes: p + v + f + a };
}

export function slicePagedWindow<T>(items: T[], offset: number, limit: number): T[] {
  const start = Math.max(0, offset);
  const count = Math.max(0, limit);
  return items.slice(start, start + count);
}
