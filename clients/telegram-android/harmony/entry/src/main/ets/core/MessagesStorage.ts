export interface DiskStorageAdapter {
  read(key: string): string | null;
  write(key: string, value: string): void;
  remove(key: string): void;
  clear(): void;
}

export class InMemoryDiskStorage implements DiskStorageAdapter {
  private readonly store: Map<string, string> = new Map<string, string>();

  read(key: string): string | null {
    const val = this.store.get(key);
    return val !== undefined ? val : null;
  }

  write(key: string, value: string): void {
    this.store.set(key, value);
  }

  remove(key: string): void {
    this.store.delete(key);
  }

  clear(): void {
    this.store.clear();
  }
}

export class MessagesStorage {
  readonly adapter: DiskStorageAdapter;
  schemaVersion: number = 114;

  constructor(adapter?: DiskStorageAdapter) {
    this.adapter = adapter !== undefined ? adapter : new InMemoryDiskStorage();
  }

  putString(table: string, key: string, value: string): void {
    this.adapter.write(`${table}:${key}`, value);
  }

  getString(table: string, key: string): string | null {
    return this.adapter.read(`${table}:${key}`);
  }

  putNumber(table: string, key: string, value: number): void {
    this.adapter.write(`${table}:${key}`, `${value}`);
  }

  getNumber(table: string, key: string, fallback: number): number {
    const raw = this.adapter.read(`${table}:${key}`);
    return raw !== null ? Number(raw) : fallback;
  }

  putBoolean(table: string, key: string, value: boolean): void {
    this.adapter.write(`${table}:${key}`, value ? '1' : '0');
  }

  getBoolean(table: string, key: string, fallback: boolean): boolean {
    const raw = this.adapter.read(`${table}:${key}`);
    return raw !== null ? raw === '1' : fallback;
  }

  putJson(table: string, key: string, jsonText: string): void {
    this.adapter.write(`${table}:${key}`, jsonText);
  }

  getJson(table: string, key: string): string | null {
    return this.adapter.read(`${table}:${key}`);
  }

  migrateSchema(fromVersion: number, toVersion: number): boolean {
    if (toVersion < fromVersion) {
      return false;
    }
    this.schemaVersion = toVersion;
    this.putNumber('meta', 'schema_version', toVersion);
    return true;
  }

  clearAccountData(): void {
    this.adapter.clear();
  }
}
