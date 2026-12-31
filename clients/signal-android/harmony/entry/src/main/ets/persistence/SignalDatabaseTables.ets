import { relationalStore } from '@kit.ArkData';
import { PushGroupRecord } from './GroupRecord';
import { StoryAttachmentTransferState, StoryPostRecord } from '../stories/StoryViewerTypes';

export const SIGNAL_DATABASE_NAME = 'signal.db';
export const SIGNAL_SCHEMA_VERSION = 330;

export class ThreadTable {
    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async getUnreadMessageCount(): Promise<number> {
    try {
      const result = await this.store.querySql(
        'SELECT COUNT(*) AS cnt FROM thread WHERE read = 0 AND active = 1');
      if (result.goToFirstRow()) {
        const count = result.getLong(result.getColumnIndex('cnt'));
        result.close();
        return count;
      }
      result.close();
    } catch (_err) {
      // Table may not exist until migrations run on device.
    }
    return 0;
  }

  async markAllThreadsRead(): Promise<void> {
    try {
      await this.store.executeSql(
        'UPDATE thread SET read = 1, unread_count = 0, unread_self_mention_count = 0 WHERE active = 1');
    } catch (_err) {
    }
  }

  async setRead(threadId: number): Promise<void> {
    if (threadId < 0) {
      return;
    }
    try {
      const readClause = 'read = 1, unread_count = 0, unread_self_mention_count = 0';
      await this.store.executeSql(`UPDATE thread SET ${readClause} WHERE _id = ?`, [threadId]);
      await this.store.executeSql(
        'UPDATE message SET read = 1 WHERE thread_id = ? AND read = 0',
        [threadId]);
    } catch (_err) {
    }
  }

  async getUnreadStoryThreadCount(): Promise<number> {
    try {
      const result = await this.store.querySql(
        'SELECT COUNT(*) AS cnt FROM thread WHERE read = 0 AND active = 1 AND story_type IS NOT NULL');
      if (result.goToFirstRow()) {
        const count = result.getLong(result.getColumnIndex('cnt'));
        result.close();
        return count;
      }
      result.close();
    } catch (_err) {
    }
    return 0;
  }
}

export class CallTable {
    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async getUnreadMissedCallCount(): Promise<number> {
    try {
      const result = await this.store.querySql(
        'SELECT COUNT(*) AS cnt FROM calls WHERE read = 0 AND type = 2');
      if (result.goToFirstRow()) {
        const count = result.getLong(result.getColumnIndex('cnt'));
        result.close();
        return count;
      }
      result.close();
    } catch (_err) {
    }
    return 0;
  }
}

export class MessageTable {
    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async hasFailedOutgoingStory(): Promise<boolean> {
    try {
      const result = await this.store.querySql(
        'SELECT COUNT(*) AS cnt FROM message WHERE story_type IS NOT NULL AND status = 4');
      if (result.goToFirstRow()) {
        const count = result.getLong(result.getColumnIndex('cnt'));
        result.close();
        return count > 0;
      }
      result.close();
    } catch (_err) {
    }
    return false;
  }

  async insertOutgoingPlaceholder(): Promise<number> {
    const now = Date.now();
    await this.store.executeSql(
      'INSERT INTO message (date_sent, date_received, type, status) VALUES (?, ?, ?, ?)',
      [now, now, 2, 1]);
    const idResult = await this.store.querySql('SELECT last_insert_rowid() AS id');
    if (idResult.goToFirstRow()) {
      const id = idResult.getLong(idResult.getColumnIndex('id'));
      idResult.close();
      return id;
    }
    idResult.close();
    return -1;
  }

  async insertOutgoingText(threadId: number, body: string): Promise<number> {
    const now = Date.now();
    try {
      await this.store.executeSql(
        'INSERT INTO message (thread_id, body, date_sent, date_received, type, status) VALUES (?, ?, ?, ?, ?, ?)',
        [threadId, body, now, now, 2, 1]);
      const idResult = await this.store.querySql('SELECT last_insert_rowid() AS id');
      if (idResult.goToFirstRow()) {
        const id = idResult.getLong(idResult.getColumnIndex('id'));
        idResult.close();
        return id;
      }
      idResult.close();
    } catch (_err) {
    }
    return -1;
  }

  async markDeleteBySelf(messageId: number): Promise<void> {
    try {
      await this.store.executeSql('UPDATE message SET type = 4 WHERE _id = ?', [messageId]);
    } catch (_err) {
    }
  }

  async listThreadMessages(threadId: number): Promise<Array<{ id: number; body: string; incoming: boolean }>> {
    const rows: Array<{ id: number; body: string; incoming: boolean }> = [];
    try {
      const result = await this.store.querySql(
        'SELECT _id, body, type FROM message WHERE thread_id = ? ORDER BY date_received ASC',
        [threadId]);
      while (result.goToNextRow()) {
        const type = result.getLong(result.getColumnIndex('type'));
        rows.push({
          id: result.getLong(result.getColumnIndex('_id')),
          body: result.getString(result.getColumnIndex('body')) ?? '',
          incoming: type === 1,
        });
      }
      result.close();
    } catch (_err) {
    }
    return rows;
  }

  async listStarredMessages(threadId?: string): Promise<Array<{ id: string; threadId: string; text: string }>> {
    const rows: Array<{ id: string; threadId: string; text: string }> = [];
    try {
      const sql = threadId !== undefined && threadId.length > 0 ?
        'SELECT _id, thread_id, body FROM message WHERE starred = 1 AND thread_id = ? ORDER BY date_received DESC' :
        'SELECT _id, thread_id, body FROM message WHERE starred = 1 ORDER BY date_received DESC';
      const binds = threadId !== undefined && threadId.length > 0 ? [threadId] : [];
      const result = await this.store.querySql(sql, binds);
      while (result.goToNextRow()) {
        rows.push({
          id: `${result.getLong(result.getColumnIndex('_id'))}`,
          threadId: `${result.getLong(result.getColumnIndex('thread_id'))}`,
          text: result.getString(result.getColumnIndex('body')) ?? '',
        });
      }
      result.close();
    } catch (_err) {
    }
    return rows;
  }

  async setStarred(messageId: string, starred: boolean): Promise<void> {
    try {
      await this.store.executeSql('UPDATE message SET starred = ? WHERE _id = ?', [starred ? 1 : 0, messageId]);
    } catch (_err) {
    }
  }
}

export class AttachmentTable {
    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async getAttachment(attachmentId: number): Promise<Record<string, string | number> | undefined> {
    try {
      const result = await this.store.querySql(
        'SELECT * FROM attachment WHERE _id = ? LIMIT 1', [attachmentId]);
      if (result.goToFirstRow()) {
        const row: Record<string, string | number> = {};
        const count = result.columnCount;
        for (let i = 0; i < count; i++) {
          const name = result.getColumnName(i);
          row[name] = result.getString(i);
        }
        result.close();
        return row;
      }
      result.close();
    } catch (_err) {
    }
    return undefined;
  }

  async deleteAttachment(attachmentId: number): Promise<void> {
    try {
      await this.store.executeSql('DELETE FROM attachment WHERE _id = ?', [attachmentId]);
    } catch (_err) {
    }
  }
}

export interface PushRecipientRow {
  id: string;
  displayName: string;
  e164: string;
  registered: boolean;
}

export interface BlockedRecipientRow {
  id: string;
  displayName: string;
  username: string;
  blockedAtMs: number;
  isGroup: boolean;
}

export class RecipientTable {
    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async listPushRecipients(query: string): Promise<PushRecipientRow[]> {
    const rows: PushRecipientRow[] = [];
    try {
      const normalized = query.trim().toLowerCase();
      const result = await this.store.querySql(
        `SELECT _id, system_display_name, e164, registered FROM recipient
         WHERE registered = 1 ORDER BY system_display_name ASC`);
      while (result.goToNextRow()) {
        const name = result.getString(result.getColumnIndex('system_display_name')) ?? '';
        const e164 = result.getString(result.getColumnIndex('e164')) ?? '';
        if (normalized.length > 0 &&
          !name.toLowerCase().includes(normalized) &&
          !e164.includes(normalized)) {
          continue;
        }
        rows.push({
          id: `${result.getLong(result.getColumnIndex('_id'))}`,
          displayName: name.length > 0 ? name : e164,
          e164,
          registered: result.getLong(result.getColumnIndex('registered')) === 1,
        });
      }
      result.close();
    } catch (_err) {
    }
    return rows;
  }

  async getDisplayName(recipientId: string): Promise<string> {
    try {
      const result = await this.store.querySql(
        'SELECT system_display_name, e164 FROM recipient WHERE _id = ? LIMIT 1',
        [recipientId]);
      if (result.goToFirstRow()) {
        const name = result.getString(result.getColumnIndex('system_display_name'));
        const e164 = result.getString(result.getColumnIndex('e164'));
        result.close();
        if (name && name.length > 0) {
          return name;
        }
        return e164 ?? recipientId;
      }
      result.close();
    } catch (_err) {
    }
    return recipientId;
  }

  async getRecipientMuteUntil(recipientId: string): Promise<number> {
    try {
      const result = await this.store.querySql(
        'SELECT mute_until FROM recipient WHERE _id = ? LIMIT 1', [recipientId]);
      if (result.goToFirstRow()) {
        const until = result.getLong(result.getColumnIndex('mute_until'));
        result.close();
        return until;
      }
      result.close();
    } catch (_err) {
    }
    return 0;
  }

  async setRecipientMuteUntil(recipientId: string, untilMs: number): Promise<void> {
    try {
      await this.store.executeSql(
        'UPDATE recipient SET mute_until = ? WHERE _id = ?', [untilMs, recipientId]);
    } catch (_err) {
    }
  }

  async isBlocked(recipientId: string): Promise<boolean> {
    try {
      const result = await this.store.querySql(
        'SELECT blocked FROM recipient WHERE _id = ? LIMIT 1', [recipientId]);
      if (result.goToFirstRow()) {
        const blocked = result.getLong(result.getColumnIndex('blocked'));
        result.close();
        return blocked === 1;
      }
      result.close();
    } catch (_err) {
    }
    return false;
  }

  async setBlocked(recipientId: string, blocked: boolean): Promise<void> {
    try {
      await this.store.executeSql(
        'UPDATE recipient SET blocked = ? WHERE _id = ?', [blocked ? 1 : 0, recipientId]);
    } catch (_err) {
    }
  }

  async getAllServiceIdProfileKeyPairs(): Promise<Array<Record<string, string>>> {
    const pairs: Array<Record<string, string>> = [];
    try {
      const result = await this.store.querySql(
        'SELECT service_id, profile_key FROM recipient WHERE service_id IS NOT NULL');
      while (result.goToNextRow()) {
        pairs.push({
          service_id: result.getString(result.getColumnIndex('service_id')),
          profile_key: result.getString(result.getColumnIndex('profile_key')),
        });
      }
      result.close();
    } catch (_err) {
    }
    return pairs;
  }

  async getSelfProfile(): Promise<Record<string, string | number> | undefined> {
    try {
      const result = await this.store.querySql('SELECT * FROM recipient WHERE registered = 1 LIMIT 1');
      if (result.goToFirstRow()) {
        const row: Record<string, string | number> = {};
        for (let i = 0; i < result.columnCount; i++) {
          row[result.getColumnName(i)] = result.getString(i);
        }
        row['_id'] = result.getLong(result.getColumnIndex('_id'));
        result.close();
        return row;
      }
      result.close();
    } catch (_err) {
    }
    return undefined;
  }

  private mapBlockedRow(result: relationalStore.ResultSet): BlockedRecipientRow {
    return {
      id: `${result.getLong(result.getColumnIndex('_id'))}`,
      displayName: result.getString(result.getColumnIndex('system_display_name')) ?? '',
      username: result.getString(result.getColumnIndex('username')) ?? '',
      blockedAtMs: result.getLong(result.getColumnIndex('blocked_time')),
      isGroup: result.getLong(result.getColumnIndex('group_type')) !== 0,
    };
  }

  async listBlockedRecipients(): Promise<BlockedRecipientRow[]> {
    const rows: BlockedRecipientRow[] = [];
    try {
      const result = await this.store.querySql('SELECT * FROM recipient WHERE blocked = 1');
      while (result.goToNextRow()) {
        rows.push(this.mapBlockedRow(result));
      }
      result.close();
    } catch (_err) {
    }
    return rows;
  }

  async searchContactsForBlock(query: string): Promise<BlockedRecipientRow[]> {
    const normalized = query.trim().toLowerCase();
    const rows: BlockedRecipientRow[] = [];
    try {
      const result = await this.store.querySql(
        'SELECT * FROM recipient WHERE registered = 1 ORDER BY system_display_name ASC');
      while (result.goToNextRow()) {
        const name = result.getString(result.getColumnIndex('system_display_name')) ?? '';
        if (normalized.length > 0 && !name.toLowerCase().includes(normalized)) {
          continue;
        }
        rows.push(this.mapBlockedRow(result));
      }
      result.close();
    } catch (_err) {
    }
    return rows;
  }

  async blockRecipient(recipientId: string): Promise<void> {
    await this.setBlocked(recipientId, true);
  }

  async unblockRecipient(recipientId: string): Promise<void> {
    await this.setBlocked(recipientId, false);
  }
}

export interface PaymentRow {
  uuid: string;
  direction: number;
  state: number;
  amountPico: number;
  seen: boolean;
}

export class InAppPaymentTable {
    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async clearCreatedPayments(): Promise<void> {
    try {
      await this.store.executeSql('DELETE FROM in_app_payment WHERE state = ?', ['CREATED']);
    } catch (_err) {
    }
  }

  async insertCreatedPayment(paymentType: string, amountCents: number, currency: string): Promise<number> {
    await this.clearCreatedPayments();
    const now = Date.now();
    try {
      await this.store.executeSql(
        `INSERT INTO in_app_payment (type, amount, currency, state, created_at)
         VALUES (?, ?, ?, ?, ?)`,
        [paymentType, amountCents, currency, 'CREATED', now]);
      const idResult = await this.store.querySql('SELECT last_insert_rowid() AS id');
      if (idResult.goToFirstRow()) {
        const id = idResult.getLong(idResult.getColumnIndex('id'));
        idResult.close();
        return id;
      }
      idResult.close();
    } catch (_err) {
    }
    return -1;
  }

  async getDonationSubscriberId(): Promise<string | undefined> {
    try {
      const result = await this.store.querySql(
        'SELECT subscriber_id FROM in_app_payment WHERE subscriber_id IS NOT NULL LIMIT 1');
      if (result.goToFirstRow()) {
        const id = result.getString(result.getColumnIndex('subscriber_id'));
        result.close();
        return id;
      }
      result.close();
    } catch (_err) {
    }
    return undefined;
  }

  async getUnreadDonationPaymentCount(): Promise<number> {
    try {
      const result = await this.store.querySql(
        'SELECT COUNT(*) AS cnt FROM in_app_payment WHERE seen = 0');
      if (result.goToFirstRow()) {
        const count = result.getLong(result.getColumnIndex('cnt'));
        result.close();
        return count;
      }
      result.close();
    } catch (_err) {
    }
    return 0;
  }

  async listRecentPayments(limit: number): Promise<PaymentRow[]> {
    const rows: PaymentRow[] = [];
    try {
      const result = await this.store.querySql(
        'SELECT uuid, direction, state, amount_pico, seen FROM in_app_payment ORDER BY created_at DESC LIMIT ?',
        [limit]);
      while (result.goToNextRow()) {
        rows.push({
          uuid: result.getString(result.getColumnIndex('uuid')),
          direction: result.getLong(result.getColumnIndex('direction')),
          state: result.getLong(result.getColumnIndex('state')),
          amountPico: result.getLong(result.getColumnIndex('amount_pico')),
          seen: result.getLong(result.getColumnIndex('seen')) !== 0,
        });
      }
      result.close();
    } catch (_err) {
    }
    return rows;
  }

  async markAllSeen(): Promise<void> {
    try {
      await this.store.executeSql('UPDATE in_app_payment SET seen = 1 WHERE seen = 0');
    } catch (_err) {
    }
  }
}

export interface GalleryMediaRow {
  attachmentId: number;
  threadId: number;
  messageId: number;
  dateSent: number;
  contentType: string;
  displayUri: string;
  playbackUri: string;
  caption: string;
  transferComplete: boolean;
  isVideo: boolean;
  isVideoGif: boolean;
}

export class MediaTable {
    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async getViewableGalleryMediaPositionAndCount(
    threadId: number,
    attachmentId: number,
  ): Promise<{ position: number; count: number } | undefined> {
    return { position: 0, count: 0 };
  }

  async getViewableGalleryMediaForThread(
    threadId: number,
    limit: number,
    offset: number,
  ): Promise<GalleryMediaRow[]> {
    return [];
  }
}

export interface GroupRow {
  groupId: string;
  title: string;
}

export class GroupTable {
    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async listActiveGroups(): Promise<GroupRow[]> {
    const rows: GroupRow[] = [];
    try {
      const result = await this.store.querySql(
        'SELECT group_id, title FROM groups WHERE active = 1 ORDER BY title COLLATE NOCASE');
      while (result.goToNextRow()) {
        rows.push({
          groupId: result.getString(result.getColumnIndex('group_id')),
          title: result.getString(result.getColumnIndex('title')),
        });
      }
      result.close();
    } catch (_err) {
    }
    return rows;
  }

  async createGroup(title: string, memberIds: string[]): Promise<string> {
    const groupId = `group_${Date.now()}`;
    try {
      await this.store.executeSql(
        'INSERT INTO groups (group_id, title, active) VALUES (?, ?, 1)',
        [groupId, title]);
    } catch (_err) {
    }
    return groupId;
  }

  async getGroupTitle(groupId: string): Promise<string | undefined> {
    try {
      const result = await this.store.querySql(
        'SELECT title FROM groups WHERE group_id = ? LIMIT 1', [groupId]);
      if (result.goToFirstRow()) {
        const title = result.getString(result.getColumnIndex('title'));
        result.close();
        return title;
      }
      result.close();
    } catch (_err) {
    }
    return undefined;
  }

  async requireGroupExists(groupId: string): Promise<boolean> {
    try {
      const result = await this.store.querySql(
        'SELECT COUNT(*) AS cnt FROM groups WHERE group_id = ?', [groupId]);
      if (result.goToFirstRow()) {
        const count = result.getLong(result.getColumnIndex('cnt'));
        result.close();
        return count > 0;
      }
      result.close();
    } catch (_err) {
    }
    return false;
  }

  async isLegacyGroup(groupId: string): Promise<boolean> {
    try {
      const result = await this.store.querySql(
        'SELECT v1 FROM groups WHERE group_id = ? LIMIT 1', [groupId]);
      if (result.goToFirstRow()) {
        const legacy = result.getLong(result.getColumnIndex('v1'));
        result.close();
        return legacy === 1;
      }
      result.close();
    } catch (_err) {
    }
    return false;
  }

  async getPushGroupsContainingMember(recipientId: string): Promise<PushGroupRecord[]> {
    const groups: PushGroupRecord[] = [];
    try {
      const sql =
        'SELECT g.recipient_id AS group_recipient_id, g.title AS title, ' +
        'GROUP_CONCAT(gm.recipient_id) AS members ' +
        'FROM groups g INNER JOIN group_membership gm ON g.group_id = gm.group_id ' +
        'WHERE g.mms = 0 AND g.active = 1 AND (g.terminated_by IS NULL OR g.terminated_by = 0) ' +
        'AND g.group_id IN (SELECT group_id FROM group_membership WHERE recipient_id = ?) ' +
        'GROUP BY g.group_id, g.recipient_id, g.title';
      const result = await this.store.querySql(sql, [recipientId]);
      while (result.goToNextRow()) {
        const groupRecipientId = result.getString(result.getColumnIndex('group_recipient_id'));
        const title = result.getString(result.getColumnIndex('title'));
        const membersRaw = result.getString(result.getColumnIndex('members')) ?? '';
        const memberRecipientIds = membersRaw.length > 0 ? membersRaw.split(',') : [];
        groups.push({
          groupRecipientId,
          displayName: title.length > 0 ? title : groupRecipientId,
          memberRecipientIds,
        });
      }
      result.close();
    } catch (_err) {
    }
    return groups;
  }
}

export class StoryTable {
    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async listStoryRecipientIds(hiddenOnly: boolean): Promise<string[]> {
    const ids: string[] = [];
    try {
      const sql = hiddenOnly ?
        'SELECT DISTINCT recipient_id FROM message WHERE story_type IS NOT NULL AND story_hidden = 1' :
        'SELECT DISTINCT recipient_id FROM message WHERE story_type IS NOT NULL';
      const result = await this.store.querySql(sql);
      while (result.goToNextRow()) {
        ids.push(result.getString(result.getColumnIndex('recipient_id')));
      }
      result.close();
    } catch (_err) {
    }
    return ids;
  }

  async getPostsForRecipient(recipientId: string): Promise<StoryPostRecord[]> {
    const posts: StoryPostRecord[] = [];
    try {
      const result = await this.store.querySql(
        `SELECT _id, body, story_type, attachment_transfer, type, story_viewed
         FROM message WHERE recipient_id = ? AND story_type IS NOT NULL
         ORDER BY date_received ASC`,
        [recipientId]);
      while (result.goToNextRow()) {
        const storyType = result.getString(result.getColumnIndex('story_type'));
        const isVideo = storyType === 'video';
        posts.push({
          messageId: result.getLong(result.getColumnIndex('_id')),
          recipientId,
          body: result.getString(result.getColumnIndex('body')) ?? '',
          isVideo,
          durationMs: isVideo ? 15000 : 5000,
          transferState: result.getLong(result.getColumnIndex('attachment_transfer')) as StoryAttachmentTransferState,
          outgoing: result.getLong(result.getColumnIndex('type')) === 2,
          viewed: result.getLong(result.getColumnIndex('story_viewed')) === 1,
        });
      }
      result.close();
    } catch (_err) {
    }
    if (posts.length === 0) {
      posts.push({
        messageId: -1,
        recipientId,
        body: '',
        isVideo: false,
        durationMs: 5000,
        transferState: 2,
        outgoing: false,
        viewed: false,
      });
    }
    return posts;
  }

  async markStoryViewed(messageId: number): Promise<void> {
    if (messageId < 0) {
      return;
    }
    try {
      await this.store.executeSql(
        'UPDATE message SET story_viewed = 1 WHERE _id = ?', [messageId]);
    } catch (_err) {
    }
  }
}

export class StickerPackTable {
  private static ensured = false;

    readonly store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  private async ensureSchema(): Promise<void> {
    if (StickerPackTable.ensured) {
      return;
    }
    await this.store.executeSql(
      `CREATE TABLE IF NOT EXISTS sticker_pack (
        pack_id TEXT PRIMARY KEY,
        pack_key TEXT NOT NULL,
        pack_title TEXT NOT NULL,
        pack_author TEXT,
        installed INTEGER NOT NULL DEFAULT 0,
        hidden INTEGER NOT NULL DEFAULT 0,
        blessed INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL DEFAULT 0
      )`);
    StickerPackTable.ensured = true;
  }

  async observeAll(): Promise<StickerPackRow[]> {
    await this.ensureSchema();
    const rows: StickerPackRow[] = [];
    const result = await this.store.querySql(
      'SELECT * FROM sticker_pack WHERE hidden = 0 ORDER BY position ASC, pack_title COLLATE NOCASE');
    while (result.goToNextRow()) {
      rows.push(this.readRow(result));
    }
    result.close();
    return rows;
  }

  async seedDefaultsIfEmpty(): Promise<void> {
    await this.ensureSchema();
    const countResult = await this.store.querySql('SELECT COUNT(*) AS cnt FROM sticker_pack');
    let empty = true;
    if (countResult.goToFirstRow()) {
      empty = countResult.getLong(countResult.getColumnIndex('cnt')) === 0;
    }
    countResult.close();
    if (!empty) {
      return;
    }
    const defaults: Array<[string, string, string, string, number, number, number, number]> = [
      ['c061ccf6ebb07154cb6b07869f150ed9', '8f8eabc3c2e6c4b4b4b4b4b4b4b4b4b',
        'Bandit', 'Signal', 1, 0, 1, 0],
      ['e8a7d9bdfbcaacc9c35c0fadbe292be6', '9a9b9c9d9e9f9a9b9c9d9e9f9a9b9c9d',
        'Day by Day', 'Signal', 0, 0, 1, 1],
      ['shared_pack_demo', 'aabbccddeeff00112233445566778899',
        'Cowabunga', 'Friend', 0, 0, 0, 2],
    ];
    for (const row of defaults) {
      await this.store.executeSql(
        `INSERT OR IGNORE INTO sticker_pack
        (pack_id, pack_key, pack_title, pack_author, installed, hidden, blessed, position)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
        row);
    }
  }

  async setInstalled(packId: string, installed: boolean): Promise<void> {
    await this.ensureSchema();
    await this.store.executeSql(
      'UPDATE sticker_pack SET installed = ? WHERE pack_id = ?',
      [installed ? 1 : 0, packId]);
  }

  async uninstallPacks(packIds: string[]): Promise<void> {
    await this.ensureSchema();
    for (const id of packIds) {
      await this.store.executeSql(
        'UPDATE sticker_pack SET installed = 0 WHERE pack_id = ?', [id]);
    }
  }

  async hidePack(packId: string): Promise<void> {
    await this.ensureSchema();
    await this.store.executeSql(
      'UPDATE sticker_pack SET hidden = 1, installed = 0 WHERE pack_id = ?', [packId]);
  }

  async unhidePack(packId: string): Promise<void> {
    await this.ensureSchema();
    await this.store.executeSql(
      'UPDATE sticker_pack SET hidden = 0 WHERE pack_id = ?', [packId]);
  }

  async updatePositions(orderedIds: string[]): Promise<void> {
    await this.ensureSchema();
    let index = 0;
    for (const id of orderedIds) {
      await this.store.executeSql(
        'UPDATE sticker_pack SET position = ? WHERE pack_id = ?', [index, id]);
      index++;
    }
  }

  async deleteOrphanedPacks(): Promise<void> {
    await this.ensureSchema();
    await this.store.executeSql(
      'DELETE FROM sticker_pack WHERE installed = 0 AND hidden = 1 AND blessed = 0');
  }

  private readRow(result: relationalStore.ResultSet): StickerPackRow {
    return {
      packId: result.getString(result.getColumnIndex('pack_id')),
      packKey: result.getString(result.getColumnIndex('pack_key')),
      packTitle: result.getString(result.getColumnIndex('pack_title')),
      packAuthor: result.getString(result.getColumnIndex('pack_author')),
      installed: result.getLong(result.getColumnIndex('installed')) !== 0,
      hidden: result.getLong(result.getColumnIndex('hidden')) !== 0,
      blessed: result.getLong(result.getColumnIndex('blessed')) !== 0,
      position: result.getLong(result.getColumnIndex('position')),
    };
  }
}

export interface StickerPackRow {
  packId: string;
  packKey: string;
  packTitle: string;
  packAuthor: string;
  installed: boolean;
  hidden: boolean;
  blessed: boolean;
  position: number;
}