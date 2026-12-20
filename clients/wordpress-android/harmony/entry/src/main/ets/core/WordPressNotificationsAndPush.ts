// Ported from org.wordpress.android.{push, ui.notifications, workers, workers.notification, workers.reminder, workers.weeklyroundup}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export type NotificationFilterKind = 'all' | 'unread' | 'comment' | 'follow' | 'like';

export interface NoteItem {
  noteId: string;
  type: 'comment' | 'follow' | 'like' | 'automattcher' | 'other';
  title: string;
  body: string;
  read: boolean;
  timestampMs: number;
}

export interface BackgroundWorkerStatus {
  name: string;
  enabled: boolean;
  intervalHours: number;
  lastRunMs: number;
}

export function filterNotes(notes: NoteItem[], filter: NotificationFilterKind): NoteItem[] {
  if (filter === 'all') {
    return notes.slice();
  }
  if (filter === 'unread') {
    return notes.filter((n: NoteItem) => !n.read);
  }
  return notes.filter((n: NoteItem) => n.type === filter);
}

export function markNoteRead(notes: NoteItem[], noteId: string, read: boolean = true): NoteItem[] {
  return notes.map((n: NoteItem): NoteItem => ({
    noteId: n.noteId,
    type: n.type,
    title: n.title,
    body: n.body,
    read: n.noteId === noteId ? read : n.read,
    timestampMs: n.timestampMs,
  }));
}

export class PushAndWorkersCoordinator {
  private pushToken: string = '';
  private workers: BackgroundWorkerStatus[] = [
    { name: 'notification_cleanup', enabled: true, intervalHours: 24, lastRunMs: 0 },
    { name: 'blogging_reminder', enabled: true, intervalHours: 24, lastRunMs: 0 },
    { name: 'weekly_roundup', enabled: true, intervalHours: 168, lastRunMs: 0 },
  ];

  registerDeviceToken(token: string): boolean {
    const clean = token.trim();
    if (!clean) {
      return false;
    }
    this.pushToken = clean;
    return true;
  }

  currentToken(): string {
    return this.pushToken;
  }

  dueWorkers(nowMs: number): BackgroundWorkerStatus[] {
    return this.workers.filter((w: BackgroundWorkerStatus) => {
      if (!w.enabled) {
        return false;
      }
      return w.lastRunMs === 0 || nowMs - w.lastRunMs >= w.intervalHours * 3600 * 1000;
    });
  }

  markWorkerRan(name: string, nowMs: number = Date.now()): void {
    this.workers.forEach((w: BackgroundWorkerStatus) => {
      if (w.name === name) {
        w.lastRunMs = nowMs;
      }
    });
  }
}
