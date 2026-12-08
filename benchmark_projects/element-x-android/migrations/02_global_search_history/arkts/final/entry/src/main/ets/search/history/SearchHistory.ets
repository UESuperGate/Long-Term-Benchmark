/*
 * ArkTS port of features/home/impl/.../search/history/{SearchHistoryResult,SearchHistoryStore,SearchHistoryFileStore,
 * DefaultSearchHistoryFileStore,DefaultSearchHistoryStore}.kt (Element X Android v26.10.0).
 * EncryptedFile is replaced by a plain file in the session directory.
 */
import { fileIo } from '@kit.CoreFileKit';
import { MatrixClient, RoomId } from '../../matrix/MatrixApi';

export enum SearchHistoryResultType {
  Query = 'query',
  Room = 'room'
}

/**
 * A single entry in the global search history: either the term used to perform a search (when the keyboard
 * search action is triggered) or the id of a room opened from the search results.
 */
export class SearchHistoryResult {
  type: SearchHistoryResultType;
  /** The query term, or the room id. */
  value: string;

  private constructor(type: SearchHistoryResultType, value: string) {
    this.type = type;
    this.value = value;
  }

  static query(term: string): SearchHistoryResult {
    return new SearchHistoryResult(SearchHistoryResultType.Query, term);
  }

  static room(roomId: RoomId): SearchHistoryResult {
    return new SearchHistoryResult(SearchHistoryResultType.Room, roomId);
  }

  get id(): string {
    return this.value;
  }

  equals(other: SearchHistoryResult): boolean {
    return this.type === other.type && this.value === other.value;
  }
}

/** Maximum number of entries kept in the search history. */
export const MAX_SEARCH_HISTORY_SIZE: number = 25;

export type SearchHistoryListener = (history: SearchHistoryResult[]) => void;

/**
 * Stores the global search history for the current session, most recent entry first, capped to
 * [MAX_SEARCH_HISTORY_SIZE] entries.
 */
export interface SearchHistoryStore {
  history(): SearchHistoryResult[];

  addListener(listener: SearchHistoryListener): void;

  /** Add [result] at the front; an equal entry is moved to the front instead of being duplicated. */
  add(result: SearchHistoryResult): void;

  remove(result: SearchHistoryResult): void;

  clear(): void;
}

/** Low level, raw read/write of the persisted search history. */
export interface SearchHistoryFileStore {
  /** Return the persisted content, or null if nothing has been persisted yet. */
  read(): string | null;

  /** Persist [content], replacing any previously persisted content. */
  write(content: string): void;

  /** Delete any persisted content. */
  delete(): boolean;
}

const SEARCH_HISTORY_FILE_NAME: string = 'search_history';

function exists(path: string): boolean {
  try {
    return fileIo.accessSync(path);
  } catch (error) {
    return false;
  }
}

/** Persists the search history in a file inside the current session file directory. */
export class DefaultSearchHistoryFileStore implements SearchHistoryFileStore {
  private directory: string;

  constructor(matrixClient: MatrixClient) {
    this.directory = matrixClient.sessionPaths.fileDirectory;
  }

  private get path(): string {
    return `${this.directory}/${SEARCH_HISTORY_FILE_NAME}`;
  }

  read(): string | null {
    if (!exists(this.path)) {
      return null;
    }
    return fileIo.readTextSync(this.path);
  }

  write(content: string): void {
    if (!exists(this.directory)) {
      fileIo.mkdirSync(this.directory);
    }
    const file = fileIo.openSync(this.path, fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY);
    fileIo.writeSync(file.fd, content);
    fileIo.closeSync(file);
  }

  delete(): boolean {
    if (!exists(this.path)) {
      return false;
    }
    fileIo.unlinkSync(this.path);
    return true;
  }
}

interface PersistedEntry {
  type: string;
  term?: string;
  roomId?: string;
}

export class DefaultSearchHistoryStore implements SearchHistoryStore {
  private fileStore: SearchHistoryFileStore;
  private cache: SearchHistoryResult[] = [];
  private isLoaded: boolean = false;
  private listeners: SearchHistoryListener[] = [];

  constructor(fileStore: SearchHistoryFileStore) {
    this.fileStore = fileStore;
  }

  history(): SearchHistoryResult[] {
    this.ensureLoaded();
    return this.cache.slice();
  }

  addListener(listener: SearchHistoryListener): void {
    this.listeners.push(listener);
  }

  add(result: SearchHistoryResult): void {
    this.ensureLoaded();
    // Deduplicate: an equal entry is moved to the front rather than being duplicated.
    const updated: SearchHistoryResult[] = [result];
    for (const entry of this.cache) {
      if (!entry.equals(result) && !updated.some((kept: SearchHistoryResult) => kept.equals(entry))) {
        updated.push(entry);
      }
    }
    const capped = updated.slice(0, MAX_SEARCH_HISTORY_SIZE);
    this.update(capped);
    this.persist(capped);
  }

  remove(result: SearchHistoryResult): void {
    this.ensureLoaded();
    const updated = this.cache.filter((entry: SearchHistoryResult) => !entry.equals(result));
    this.update(updated);
    this.persist(updated);
  }

  clear(): void {
    this.isLoaded = true;
    this.update([]);
    try {
      this.fileStore.delete();
    } catch (error) {
      // Failed to delete search history
    }
  }

  private update(items: SearchHistoryResult[]): void {
    this.cache = items;
    for (const listener of this.listeners.slice()) {
      listener(items.slice());
    }
  }

  private ensureLoaded(): void {
    if (this.isLoaded) {
      return;
    }
    this.cache = this.readFromDisk();
    this.isLoaded = true;
  }

  private readFromDisk(): SearchHistoryResult[] {
    try {
      const content = this.fileStore.read();
      if (content === null) {
        return [];
      }
      const entries = JSON.parse(content) as PersistedEntry[];
      if (!Array.isArray(entries)) {
        throw new Error('search history is not a list');
      }
      return entries.map((entry: PersistedEntry) => {
        if (entry.type === 'query' && typeof entry.term === 'string') {
          return SearchHistoryResult.query(entry.term);
        }
        if (entry.type === 'room' && typeof entry.roomId === 'string') {
          return SearchHistoryResult.room(entry.roomId);
        }
        throw new Error(`Unknown search history entry type ${entry.type}`);
      });
    } catch (error) {
      // Failed to read search history, resetting it
      return [];
    }
  }

  private persist(items: SearchHistoryResult[]): void {
    const entries: PersistedEntry[] = items.map((item: SearchHistoryResult) => {
      const entry: PersistedEntry = item.type === SearchHistoryResultType.Query
        ? { type: 'query', term: item.value } : { type: 'room', roomId: item.value };
      return entry;
    });
    try {
      this.fileStore.write(JSON.stringify(entries));
    } catch (error) {
      // Failed to persist search history
    }
  }
}
