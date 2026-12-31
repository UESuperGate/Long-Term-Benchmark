import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { notificationsRepository } from '../model/NotificationsRepository';

export interface NotificationRow {
  id: string; type: string; unread: boolean; subject: string; detail: string; avatar: string;
  canLike: boolean; liked: boolean;
}

function copyNotificationRow(note: NotificationRow, unread: boolean, liked?: boolean): NotificationRow {
  const row: NotificationRow = {
    id: note.id,
    type: note.type,
    unread: unread,
    subject: note.subject,
    detail: note.detail,
    avatar: note.avatar,
    canLike: note.canLike,
    liked: liked !== undefined ? liked : note.liked
  };
  return row;
}

@ObservedV2
export class NotificationsListPageViewModel {
  @Trace tab: number = 0;
  @Trace warningDismissed: boolean = false;
  @Trace newNotesDismissed: boolean = false;
  @Trace notes: NotificationRow[] = [];
  @Trace loading: boolean = false;
  @Trace refreshing: boolean = false;
  @Trace newNotes: boolean = false;
  @Trace hasAccessToken: boolean = false;

  filter(): string { return ['ALL', 'UNREAD', 'COMMENT', 'FOLLOW', 'LIKE'][this.tab] ?? 'ALL'; }
  visible(notes: NotificationRow[]): NotificationRow[] {
    const filter = this.filter();
    if (filter === 'ALL') {
      return notes;
    }
    if (filter === 'UNREAD') {
      return notes.filter((note: NotificationRow) => note.unread);
    }
    return notes.filter((note: NotificationRow) => note.type.toUpperCase() === filter);
  }

  async onAppear(): Promise<void> {
    this.hasAccessToken = AccountSessionStore.isSignedIn();
    this.tab = await notificationsRepository.loadSelectedTab();
    this.warningDismissed = await notificationsRepository.isPermissionWarningDismissed();
    await this.loadCache();
    if (this.hasAccessToken) {
      void this.refresh(false);
    }
  }

  async onTabChanged(index: number): Promise<void> {
    this.tab = index;
    await notificationsRepository.saveSelectedTab(index);
  }

  async loadCache(): Promise<void> {
    this.loading = true;
    this.notes = await notificationsRepository.loadCachedRows();
    this.loading = false;
  }

  async refresh(userPull: boolean): Promise<void> {
    if (!this.hasAccessToken) {
      return;
    }
    this.refreshing = userPull;
    const before = this.notes.length;
    this.notes = await notificationsRepository.refreshFromRemote();
    if (this.notes.length > before) {
      this.newNotes = true;
      this.newNotesDismissed = false;
    }
    this.refreshing = false;
  }

  async markVisibleRead(): Promise<void> {
    const ids = this.visible(this.notes).map((item: NotificationRow) => item.id);
    const ok = await notificationsRepository.markNotesRead(ids);
    if (ok) {
      this.notes = this.notes.map((note: NotificationRow) => {
        if (ids.includes(note.id)) {
          return copyNotificationRow(note, false);
        }
        return note;
      });
    }
  }

  async toggleLike(noteId: string, liked: boolean): Promise<void> {
    this.notes = this.notes.map((note: NotificationRow) =>
      note.id === noteId ? copyNotificationRow(note, note.unread, liked) : note);
    const ok = await notificationsRepository.setNoteLiked(noteId, liked);
    if (!ok) {
      this.notes = this.notes.map((note: NotificationRow) =>
        note.id === noteId ? copyNotificationRow(note, note.unread, !liked) : note);
    }
  }

  async dismissPermissionWarning(): Promise<void> {
    this.warningDismissed = true;
    await notificationsRepository.setPermissionWarningDismissed(true);
  }
}