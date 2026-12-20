// Ported from org.wikipedia.events.* (AppEventBus / RxBus replacement)
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

export type AppEventType =
  | 'logged_in'
  | 'logged_out'
  | 'logged_out_in_background'
  | 'article_saved_or_deleted'
  | 'change_text_size'
  | 'page_download'
  | 'reading_lists_enable_sync_status'
  | 'theme_changed';

export interface AppEventPayload {
  type: AppEventType;
  pageKey?: string;
  saved?: boolean;
  textScale?: number;
  status?: string;
  theme?: string;
  timestamp: number;
}

export type AppEventListener = (event: AppEventPayload) => void;

export interface EventSubscription {
  unsubscribe(): void;
}

export class EventBus {
  private listeners: Map<AppEventType, Set<AppEventListener>> = new Map<AppEventType, Set<AppEventListener>>();
  private history: AppEventPayload[] = [];
  private readonly maxHistory: number;

  constructor(maxHistory: number = 50) {
    this.maxHistory = maxHistory > 0 ? maxHistory : 50;
  }

  subscribe(type: AppEventType, listener: AppEventListener): EventSubscription {
    let set = this.listeners.get(type);
    if (!set) {
      set = new Set<AppEventListener>();
      this.listeners.set(type, set);
    }
    set.add(listener);
    const listenersMap = this.listeners;
    return {
      unsubscribe(): void {
        const current = listenersMap.get(type);
        if (current) {
          current.delete(listener);
        }
      },
    };
  }

  publish(event: AppEventPayload): void {
    this.history.push(event);
    if (this.history.length > this.maxHistory) {
      this.history.shift();
    }
    const set = this.listeners.get(event.type);
    if (!set) {
      return;
    }
    const snapshot: AppEventListener[] = [];
    set.forEach((listener: AppEventListener) => snapshot.push(listener));
    snapshot.forEach((listener: AppEventListener) => listener(event));
  }

  emitLoggedIn(timestamp: number = Date.now()): void {
    this.publish({ type: 'logged_in', timestamp });
  }

  emitLoggedOut(inBackground: boolean = false, timestamp: number = Date.now()): void {
    this.publish({
      type: inBackground ? 'logged_out_in_background' : 'logged_out',
      timestamp,
    });
  }

  emitArticleSavedOrDeleted(pageKey: string, saved: boolean, timestamp: number = Date.now()): void {
    this.publish({ type: 'article_saved_or_deleted', pageKey, saved, timestamp });
  }

  emitChangeTextSize(textScale: number, timestamp: number = Date.now()): void {
    this.publish({ type: 'change_text_size', textScale, timestamp });
  }

  emitPageDownload(pageKey: string, status: string, timestamp: number = Date.now()): void {
    this.publish({ type: 'page_download', pageKey, status, timestamp });
  }

  emitReadingListsSyncStatus(status: string, timestamp: number = Date.now()): void {
    this.publish({ type: 'reading_lists_enable_sync_status', status, timestamp });
  }

  emitThemeChanged(theme: string, timestamp: number = Date.now()): void {
    this.publish({ type: 'theme_changed', theme, timestamp });
  }

  recentEvents(): AppEventPayload[] {
    return this.history.slice();
  }

  listenerCount(type: AppEventType): number {
    return this.listeners.get(type)?.size ?? 0;
  }

  clear(): void {
    this.listeners.clear();
    this.history = [];
  }
}

export const appEventBus: EventBus = new EventBus();
