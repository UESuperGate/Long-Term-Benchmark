import { KeyValueDatabase } from '../persistence/KeyValueDatabase';

export enum KeyValueType {
  STRING = 0,
  INTEGER = 1,
  LONG = 2,
  BOOLEAN = 3,
  FLOAT = 4,
  BLOB = 5,
}

interface KeyValueEntry {
  type: KeyValueType;
  value: string;
}

/**
 * Encrypted key-value store backed by signal-key-value.db (see KeyValueDatabase).
 */
export class KeyValueStore {
  private readonly cache: Map<string, KeyValueEntry> = new Map();
  private initialized: boolean = false;

    readonly storage: KeyValueDatabase;

  constructor(storage: KeyValueDatabase) {
    this.storage = storage;
  }

  async ensureReady(): Promise<void> {
    if (this.initialized) {
      return;
    }
    const rows = await this.storage.loadAll();
    this.cache.clear();
    for (const row of rows) {
      this.cache.set(row.key, { type: row.type, value: row.value });
    }
    this.initialized = true;
  }

  getString(key: string, defaultValue: string = ''): string {
    const entry = this.cache.get(key);
    if (!entry || entry.type !== KeyValueType.STRING) {
      return defaultValue;
    }
    return entry.value;
  }

  getBoolean(key: string, defaultValue: boolean = false): boolean {
    const entry = this.cache.get(key);
    if (!entry || entry.type !== KeyValueType.BOOLEAN) {
      return defaultValue;
    }
    return entry.value === '1';
  }

  getInteger(key: string, defaultValue: number = 0): number {
    const entry = this.cache.get(key);
    if (!entry || entry.type !== KeyValueType.INTEGER) {
      return defaultValue;
    }
    const parsed = Number.parseInt(entry.value, 10);
    return Number.isNaN(parsed) ? defaultValue : parsed;
  }

  getLong(key: string, defaultValue: number = 0): number {
    const entry = this.cache.get(key);
    if (!entry || entry.type !== KeyValueType.LONG) {
      return defaultValue;
    }
    const parsed = Number.parseInt(entry.value, 10);
    return Number.isNaN(parsed) ? defaultValue : parsed;
  }

  putString(key: string, value: string): void {
    this.cache.set(key, { type: KeyValueType.STRING, value });
    void this.storage.put(key, value, KeyValueType.STRING);
  }

  putBoolean(key: string, value: boolean): void {
    this.cache.set(key, { type: KeyValueType.BOOLEAN, value: value ? '1' : '0' });
    void this.storage.put(key, value ? '1' : '0', KeyValueType.BOOLEAN);
  }

  putInteger(key: string, value: number): void {
    const encoded = `${value}`;
    this.cache.set(key, { type: KeyValueType.INTEGER, value: encoded });
    void this.storage.put(key, encoded, KeyValueType.INTEGER);
  }

  putLong(key: string, value: number): void {
    const encoded = `${value}`;
    this.cache.set(key, { type: KeyValueType.LONG, value: encoded });
    void this.storage.put(key, encoded, KeyValueType.LONG);
  }

  containsKey(key: string): boolean {
    return this.cache.has(key);
  }

  remove(key: string): void {
    this.cache.delete(key);
    void this.storage.remove(key);
  }

  async waitForPendingWrites(): Promise<void> {
    await this.storage.flush();
  }
}