import { relationalStore } from '@kit.ArkData';
import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { appPreferencesStore } from '../../persistence/AppPreferencesStore';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { NotificationRow } from '../viewmodel/NotificationsListPageViewModel';
import { NotificationsNoteParser } from './NotificationsNoteParser';

const PREF_LIST_TAB: string = 'notifications_list_selected_tab';
const PREF_PERMISSION_DISMISSED: string = 'NOTIFICATIONS_PERMISSION_WARNING_DISMISSED';
const NOTES_LIMIT: number = 200;

interface NotificationReadSnapshot {
  id: string;
  raw: string;
}

export class NotificationsRepository {
  async loadCachedRows(): Promise<NotificationRow[]> {
    const records = await wordPressRdbStore.getLatestNotifications(NOTES_LIMIT);
    const rows: NotificationRow[] = [];
    for (let i = 0; i < records.length; i++) {
      const record = records[i];
      const raw = record.raw;
      const noteId = record.noteId;
      const row = NotificationsNoteParser.parseRow(noteId, raw);
      if (row !== null) {
        rows.push(row);
      }
    }
    return rows;
  }

  async refreshFromRemote(): Promise<NotificationRow[]> {
    if (!AccountSessionStore.isSignedIn()) {
      return await this.loadCachedRows();
    }
    const response = await wpComRestClient.getV11('notifications', {
      'number': '200',
      'num_note_items': '20',
      'fields': 'id,type,unread,body,subject,timestamp,meta'
    });
    const payload = JSON.parse(response.body) as Record<string, Object>;
    const notes = payload['notes'] as Array<Record<string, Object>> | undefined;
    const buckets: relationalStore.ValuesBucket[] = [];
    if (notes !== undefined) {
      for (let i = 0; i < notes.length; i++) {
        const note = notes[i];
        const noteId = String(note['id'] ?? '');
        let raw = JSON.stringify(note);
        raw = NotificationsNoteParser.prepareRawForStorage(noteId, raw);
        const bucket: relationalStore.ValuesBucket = {};
        bucket['note_id'] = noteId;
        bucket['type'] = String(note['type'] ?? '');
        bucket['raw_note_data'] = raw;
        bucket['timestamp'] = NotificationsNoteParser.noteTimestamp(raw);
        buckets.push(bucket);
      }
    }
    await wordPressRdbStore.replaceAllNotifications(buckets);
    return await this.loadCachedRows();
  }

  async markNotesRead(ids: string[]): Promise<boolean> {
    if (ids.length === 0) {
      return true;
    }
    const snapshots: NotificationReadSnapshot[] = [];
    for (let i = 0; i < ids.length; i++) {
      const id = ids[i];
      const raw = await wordPressRdbStore.getNotificationRaw(id);
      if (raw.length > 0) {
        const snapshot: NotificationReadSnapshot = { id: id, raw: raw };
        snapshots.push(snapshot);
        const bucket: relationalStore.ValuesBucket = {};
        bucket['note_id'] = id;
        bucket['type'] = NotificationsNoteParser.noteType(raw);
        bucket['raw_note_data'] = NotificationsNoteParser.setUnreadInRaw(raw, false);
        bucket['timestamp'] = NotificationsNoteParser.noteTimestamp(raw);
        await wordPressRdbStore.upsertNotification(bucket);
      }
    }
    const query: Record<string, string> = {};
    for (let i = 0; i < ids.length; i++) {
      query[`counts[${ids[i]}]`] = '9999';
    }
    try {
      await wpComRestClient.postV11('notifications/read/', '', query);
      return true;
    } catch (_error) {
      for (let i = 0; i < snapshots.length; i++) {
        const snap = snapshots[i];
        await wordPressRdbStore.upsertNotification({
          'note_id': snap.id,
          'type': NotificationsNoteParser.noteType(snap.raw),
          'raw_note_data': snap.raw,
          'timestamp': NotificationsNoteParser.noteTimestamp(snap.raw)
        });
      }
      return false;
    }
  }

  async markNoteRead(noteId: string): Promise<void> {
    await this.markNotesRead([noteId]);
  }

  async markSeen(timestamp: number): Promise<void> {
    try {
      await wpComRestClient.postV11('notifications/seen', `time=${timestamp}`, undefined,
        { 'Content-Type': 'application/x-www-form-urlencoded' });
    } catch (_error) {
      console.error('NotificationsRepository.markSeen failed');
    }
  }

  async setNoteLiked(noteId: string, liked: boolean): Promise<boolean> {
    const raw = await wordPressRdbStore.getNotificationRaw(noteId);
    if (raw.length === 0) {
      return false;
    }
    const optimistic = NotificationsNoteParser.setLikedInRaw(raw, liked);
    await wordPressRdbStore.upsertNotification({
      'note_id': noteId,
      'type': NotificationsNoteParser.noteType(raw),
      'raw_note_data': optimistic,
      'timestamp': NotificationsNoteParser.noteTimestamp(raw)
    });
    try {
      const root = JSON.parse(raw) as Record<string, Object>;
      const meta = root['meta'] as Record<string, Object> | undefined;
      const ids = meta?.['ids'] as Record<string, Object> | undefined;
      const siteId = String(ids?.['site'] ?? ids?.['blog_id'] ?? '');
      const itemId = String(ids?.['post'] ?? ids?.['comment'] ?? '');
      if (siteId.length === 0 || itemId.length === 0) {
        return true;
      }
      const path = liked ?
        `sites/${siteId}/posts/${itemId}/likes/new/` :
        `sites/${siteId}/posts/${itemId}/likes/mine/delete/`;
      await wpComRestClient.postV11(path, '');
      return true;
    } catch (_error) {
      await wordPressRdbStore.upsertNotification({
        'note_id': noteId,
        'type': NotificationsNoteParser.noteType(raw),
        'raw_note_data': raw,
        'timestamp': NotificationsNoteParser.noteTimestamp(raw)
      });
      return false;
    }
  }

  async saveSelectedTab(tabIndex: number): Promise<void> {
    await appPreferencesStore.setNumber(PREF_LIST_TAB, tabIndex);
  }

  async loadSelectedTab(): Promise<number> {
    return await appPreferencesStore.getNumber(PREF_LIST_TAB, 0);
  }

  async isPermissionWarningDismissed(): Promise<boolean> {
    return await appPreferencesStore.getBoolean(PREF_PERMISSION_DISMISSED, false);
  }

  async setPermissionWarningDismissed(value: boolean): Promise<void> {
    await appPreferencesStore.setBoolean(PREF_PERMISSION_DISMISSED, value);
  }

  async resetPermissionWarningDismissed(): Promise<void> {
    await appPreferencesStore.setBoolean(PREF_PERMISSION_DISMISSED, false);
  }
}

export const notificationsRepository: NotificationsRepository = new NotificationsRepository();