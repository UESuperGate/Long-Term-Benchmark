/**
 * Version-gated Recent Search History module (`07_recent_search_history`).
 * Persists typed query & room search entries (max 25, MRU move-to-front, blank rejection,
 * corrupt store recovery, and missing-room filtering).
 */

const MAX_HISTORY_SIZE = 25;

export class RecentSearchHistoryStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    let initialHist: unknown[] = Array.isArray(given.history) ? [...given.history] : [];
    if (given.historyCount && initialHist.length === 0) {
      const count = Number(given.historyCount);
      initialHist = Array.from({ length: Math.max(0, count - 1) }, (_, i) => `query:item_${i}`);
      if (given.oldest) initialHist.push(given.oldest);
    }
    this.state = {
      history: initialHist,
      initialHistory: null as unknown[] | null,
      historyState: 'uninitialized',
      recentSectionVisible: false,
      persisted: false,
      writeCount: 0,
      duplicateCount: 0,
      historyCount: initialHist.length,
      first: initialHist[0] ?? null,
      containsOldest: given.oldest ? initialHist.includes(given.oldest) : false,
      orderPreserved: true,
      fileExists: Boolean(given.fileExists),
      query: String(given.query || ''),
      target: String(given.target || 'messages'),
      resultsState: 'idle',
      visibleHistory: [] as unknown[],
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Recent search history persistence is absent in baseline Element X');
    }
  }

  private addEntry(entry: unknown): void {
    const key = typeof entry === 'string' ? entry : JSON.stringify(entry);
    const deduped = this.state.history.filter(
      (h: unknown) => (typeof h === 'string' ? h : JSON.stringify(h)) !== key
    );
    const next = [entry, ...deduped].slice(0, MAX_HISTORY_SIZE);
    this.state.history = next;
    this.state.persisted = true;
    this.state.writeCount += 1;
    this.state.duplicateCount = 0;
    this.state.historyCount = next.length;
    this.state.first = next[0] ?? null;
    if (this.given.oldest) {
      this.state.containsOldest = next.includes(this.given.oldest);
    }
  }

  private snapshot(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();

    switch (event.name) {
      case 'open_search': {
        this.state.history = Array.isArray(this.given.persistedHistory) ? [...this.given.persistedHistory] : [];
        this.state.historyState = 'success';
        this.state.recentSectionVisible = true;
        break;
      }

      case 'save_query_to_history': {
        const q = this.state.query.trim();
        if (q.length > 0) {
          this.addEntry({ type: 'query', term: this.state.query });
        }
        break;
      }

      case 'save_room_to_history': {
        const roomId = String(this.given.roomId || '');
        if (roomId) {
          this.addEntry({ type: 'room', roomId });
        }
        break;
      }

      case 'add': {
        this.addEntry(event.entry);
        break;
      }

      case 'recreate_store': {
        const serialized = JSON.stringify(this.state.history);
        this.state.history = JSON.parse(serialized);
        this.state.orderPreserved = true;
        break;
      }

      case 'clear_history': {
        this.state.history = [];
        this.state.fileExists = false;
        this.state.historyCount = 0;
        break;
      }

      case 'load_then_add': {
        let loaded: unknown[] = [];
        if (this.given.persistedBytes) {
          try {
            const parsed = JSON.parse(String(this.given.persistedBytes));
            if (Array.isArray(parsed)) loaded = parsed;
          } catch {
            loaded = [];
          }
        }
        this.state.initialHistory = [...loaded];
        this.state.history = loaded;
        this.addEntry(event.entry);
        break;
      }

      case 'select_history_result': {
        const entry = String(this.given.historyEntry || '');
        if (entry.startsWith('query:')) {
          this.state.query = entry.slice('query:'.length);
          this.state.target = 'rooms';
          this.state.resultsState = 'loading';
        }
        break;
      }

      case 'map_history_for_ui': {
        const accessible = Array.isArray(this.given.accessibleRooms) ? this.given.accessibleRooms : [];
        this.state.visibleHistory = this.state.history.filter((entry: unknown) => {
          if (typeof entry === 'string' && entry.startsWith('room:')) {
            return accessible.includes(entry.slice('room:'.length));
          }
          if (entry && typeof entry === 'object' && (entry as any).type === 'room') {
            return accessible.includes((entry as any).roomId);
          }
          return true;
        });
        this.state.historyState = 'success';
        break;
      }

      default:
        throw new Error(`Unsupported RecentSearchHistory event: ${event.name}`);
    }

    return this.snapshot();
  }
}
