import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { QuickPressShortcutRecord } from './model/QuickPressShortcutRecord';
import { mediaPersistence } from './MediaPersistence';
import { SiteRecord } from './model/SiteRecord';
import { CommentRecord } from './model/CommentRecord';
import { ActivityLogRecord } from './model/ActivityLogRecord';
import { pluginPersistence } from './PluginPersistence';
import { scanPersistence } from './ScanPersistence';

export interface PeopleTeamRow {
  personId: string;
  userName: string;
  displayName: string;
  avatarUrl: string;
  role: string;
}

export interface NotificationSummaryRow {
  noteId: string;
  type: string;
  raw: string;
  timestamp: number;
}

export interface LocalPostSummaryRow {
  localId: number;
  localSiteId: number;
  title: string;
  status: string;
  isPage: number;
  dateLocallyChanged: string;
}

/** WordPressDB.DATABASE_NAME — WordPressDB.java:29 */
const DATABASE_NAME: string = 'wordpress';
const DATABASE_VERSION: number = 71;

const CREATE_QUICKPRESS_SHORTCUTS: string =
  'CREATE TABLE IF NOT EXISTS quickpress_shortcuts (' +
  'id INTEGER PRIMARY KEY AUTOINCREMENT, accountId TEXT, name TEXT)';

const CREATE_TBL_NOTIFICATIONS: string =
  'CREATE TABLE IF NOT EXISTS tbl_notifications (' +
  'id INTEGER PRIMARY KEY AUTOINCREMENT, note_id TEXT, type TEXT, raw_note_data TEXT, timestamp INTEGER, ' +
  'UNIQUE (note_id) ON CONFLICT REPLACE)';

const CREATE_LOCAL_POSTS: string =
  'CREATE TABLE IF NOT EXISTS local_posts (' +
  'local_id INTEGER PRIMARY KEY AUTOINCREMENT, local_site_id INTEGER, title TEXT, status TEXT, ' +
  'is_page INTEGER, date_locally_changed TEXT)';

const CREATE_PEOPLE_TEAM: string =
  'CREATE TABLE IF NOT EXISTS people_team (' +
  'person_id TEXT NOT NULL, local_blog_id INTEGER NOT NULL, user_name TEXT, display_name TEXT, ' +
  'avatar_url TEXT, role TEXT, PRIMARY KEY (person_id, local_blog_id))';

const CREATE_SITES: string =
  'CREATE TABLE IF NOT EXISTS sites (' +
  'localId INTEGER PRIMARY KEY AUTOINCREMENT, siteId INTEGER, name TEXT, url TEXT, iconUrl TEXT, ' +
  'isWpCom INTEGER, isUsingWpComRestApi INTEGER, wpApiRestUrl TEXT, apiRestUsername TEXT, apiRestPassword TEXT)';

const CREATE_COMMENTS: string =
  'CREATE TABLE IF NOT EXISTS Comments (' +
  'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
  'remoteCommentId INTEGER NOT NULL, remotePostId INTEGER NOT NULL, ' +
  'localSiteId INTEGER NOT NULL, remoteSiteId INTEGER NOT NULL, ' +
  'authorUrl TEXT, authorName TEXT, authorEmail TEXT, authorProfileImageUrl TEXT, ' +
  'authorId INTEGER NOT NULL, postTitle TEXT, status TEXT, datePublished TEXT, ' +
  'publishedTimestamp INTEGER NOT NULL, content TEXT, url TEXT, ' +
  'hasParent INTEGER NOT NULL, parentId INTEGER NOT NULL, iLike INTEGER NOT NULL)';

const CREATE_ACTIVITY_LOG: string =
  'CREATE TABLE IF NOT EXISTS activity_log (' +
  '_id INTEGER PRIMARY KEY AUTOINCREMENT, local_site_id INTEGER, remote_site_id INTEGER, ' +
  'activity_id TEXT NOT NULL, summary TEXT NOT NULL, text TEXT, formattable_json TEXT, ' +
  'name TEXT, type TEXT, gridicon TEXT, status TEXT, rewindable INTEGER, rewind_id TEXT, ' +
  'published INTEGER, discarded INTEGER, display_name TEXT, actor_type TEXT, wpcom_user_id INTEGER, ' +
  'avatar_url TEXT, role TEXT, UNIQUE(local_site_id, activity_id))';

const CREATE_DASHBOARD_CARDS: string =
  'CREATE TABLE IF NOT EXISTS dashboard_cards (' +
  'local_site_id INTEGER, type TEXT, date TEXT, json TEXT, PRIMARY KEY(local_site_id, type))';

const CREATE_THEME_MODEL: string =
  'CREATE TABLE IF NOT EXISTS ThemeModel (' +
  '_id INTEGER PRIMARY KEY AUTOINCREMENT, LOCAL_SITE_ID INTEGER, THEME_ID TEXT, NAME TEXT, DESCRIPTION TEXT, ' +
  'SLUG TEXT, VERSION TEXT, AUTHOR_NAME TEXT, AUTHOR_URL TEXT, THEME_URL TEXT, SCREENSHOT_URL TEXT, ' +
  'DEMO_URL TEXT, DOWNLOAD_URL TEXT, STYLESHEET TEXT, CURRENCY TEXT, PRICE_TEXT TEXT, FREE INTEGER, ACTIVE INTEGER, ' +
  'AUTO_UPDATE INTEGER, AUTO_UPDATE_TRANSLATION INTEGER, IS_WP_COM_THEME INTEGER, EXTERNAL_THEME INTEGER, ' +
  'MOBILE_FRIENDLY_CATEGORY TEXT)';

/**
 * Legacy wordpress SQLite tables created on first open.
 * WordPressDB.java:48-52 — site settings / notifications tables are FluxC/Room owned on Android;
 * Harmony base layer only provisions quickpress_shortcuts until feature stores land.
 */
export class WordPressRdbStore {
  private store?: relationalStore.RdbStore;

  async attach(context: common.Context): Promise<void> {
    const config: relationalStore.StoreConfig = {
      name: DATABASE_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };
    const rdb = await relationalStore.getRdbStore(context, config);
    rdb.version = DATABASE_VERSION;
    await rdb.executeSql(CREATE_QUICKPRESS_SHORTCUTS);
    await rdb.executeSql(CREATE_SITES);
    await rdb.executeSql(CREATE_COMMENTS);
    await mediaPersistence.ensureTables(rdb);
    await pluginPersistence.ensureTables(rdb);
    await rdb.executeSql(CREATE_ACTIVITY_LOG);
    await rdb.executeSql(CREATE_DASHBOARD_CARDS);
    await rdb.executeSql(CREATE_TBL_NOTIFICATIONS);
    await rdb.executeSql(CREATE_LOCAL_POSTS);
    await rdb.executeSql(CREATE_PEOPLE_TEAM);
    await scanPersistence.ensureTables(rdb);
    await rdb.executeSql(CREATE_THEME_MODEL);
    this.store = rdb;
  }

  rdb(): relationalStore.RdbStore {
    return this.ensureStore();
  }

  private ensureStore(): relationalStore.RdbStore {
    if (this.store === undefined) {
      throw new Error('WordPressRdbStore is not initialized');
    }
    return this.store;
  }

  async openStore(): Promise<relationalStore.RdbStore> {
    return this.ensureStore();
  }

  async insertQuickPressShortcut(accountId: string, name: string): Promise<number> {
    const store = this.ensureStore();
    const row: relationalStore.ValuesBucket = {
      'accountId': accountId,
      'name': name
    };
    return await store.insert('quickpress_shortcuts', row);
  }

  async listQuickPressShortcuts(): Promise<QuickPressShortcutRecord[]> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('quickpress_shortcuts');
    const resultSet = await store.query(predicates, ['id', 'accountId', 'name']);
    const items: QuickPressShortcutRecord[] = [];
    try {
      while (resultSet.goToNextRow()) {
        items.push({
          id: resultSet.getLong(resultSet.getColumnIndex('id')),
          accountId: resultSet.getString(resultSet.getColumnIndex('accountId')),
          name: resultSet.getString(resultSet.getColumnIndex('name'))
        });
      }
    } finally {
      resultSet.close();
    }
    return items;
  }

  async deleteQuickPressShortcut(id: number): Promise<void> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('quickpress_shortcuts');
    predicates.equalTo('id', id);
    await store.delete(predicates);
  }

  async replaceAllNotifications(rows: relationalStore.ValuesBucket[]): Promise<void> {
    const store = this.ensureStore();
    await store.executeSql('DELETE FROM tbl_notifications');
    for (let i = 0; i < rows.length; i++) {
      await store.insert('tbl_notifications', rows[i]);
    }
  }

  async upsertNotification(row: relationalStore.ValuesBucket): Promise<void> {
    const store = this.ensureStore();
    await store.insert('tbl_notifications', row, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
  }

  async getLatestNotifications(limit: number): Promise<NotificationSummaryRow[]> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('tbl_notifications');
    predicates.orderByDesc('timestamp');
    predicates.limitAs(limit);
    const resultSet = await store.query(predicates, ['note_id', 'type', 'raw_note_data', 'timestamp']);
    const items: NotificationSummaryRow[] = [];
    try {
      while (resultSet.goToNextRow()) {
        const row: NotificationSummaryRow = {
          noteId: resultSet.getString(resultSet.getColumnIndex('note_id')),
          type: resultSet.getString(resultSet.getColumnIndex('type')),
          raw: resultSet.getString(resultSet.getColumnIndex('raw_note_data')),
          timestamp: resultSet.getLong(resultSet.getColumnIndex('timestamp'))
        };
        items.push(row);
      }
    } finally {
      resultSet.close();
    }
    return items;
  }

  async getNotificationRaw(noteId: string): Promise<string> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('tbl_notifications');
    predicates.equalTo('note_id', noteId);
    const resultSet = await store.query(predicates, ['raw_note_data']);
    try {
      if (resultSet.goToFirstRow()) {
        return resultSet.getString(resultSet.getColumnIndex('raw_note_data'));
      }
    } finally {
      resultSet.close();
    }
    return '';
  }

  async upsertLocalPost(localId: number, localSiteId: number, title: string, status: string,
    isPage: boolean, dateLocallyChanged: string): Promise<void> {
    const store = this.ensureStore();
    const row: relationalStore.ValuesBucket = {};
    row['local_id'] = localId;
    row['local_site_id'] = localSiteId;
    row['title'] = title;
    row['status'] = status;
    row['is_page'] = isPage ? 1 : 0;
    row['date_locally_changed'] = dateLocallyChanged;
    await store.insert('local_posts', row, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
  }

  async getLocalPostById(localId: number): Promise<LocalPostSummaryRow | null> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('local_posts');
    predicates.equalTo('local_id', localId);
    const resultSet = await store.query(predicates,
      ['local_id', 'local_site_id', 'title', 'status', 'is_page', 'date_locally_changed']);
    try {
      if (resultSet.goToFirstRow()) {
        const row: LocalPostSummaryRow = {
          localId: resultSet.getLong(resultSet.getColumnIndex('local_id')),
          localSiteId: resultSet.getLong(resultSet.getColumnIndex('local_site_id')),
          title: resultSet.getString(resultSet.getColumnIndex('title')),
          status: resultSet.getString(resultSet.getColumnIndex('status')),
          isPage: resultSet.getLong(resultSet.getColumnIndex('is_page')),
          dateLocallyChanged: resultSet.getString(resultSet.getColumnIndex('date_locally_changed'))
        };
        return row;
      }
    } finally {
      resultSet.close();
    }
    return null;
  }

  async replaceTeamUsers(localBlogId: number, users: PeopleTeamRow[]): Promise<void> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('people_team');
    predicates.equalTo('local_blog_id', localBlogId);
    await store.delete(predicates);
    for (let i = 0; i < users.length; i++) {
      await store.insert('people_team', {
        'person_id': users[i].personId,
        'local_blog_id': localBlogId,
        'user_name': users[i].userName,
        'display_name': users[i].displayName,
        'avatar_url': users[i].avatarUrl,
        'role': users[i].role
      });
    }
  }

  async upsertTeamUsers(localBlogId: number, users: PeopleTeamRow[]): Promise<void> {
    const store = this.ensureStore();
    for (let i = 0; i < users.length; i++) {
      const row = users[i];
      const predicates = new relationalStore.RdbPredicates('people_team');
      predicates.equalTo('local_blog_id', localBlogId).equalTo('person_id', row.personId);
      await store.delete(predicates);
      await store.insert('people_team', {
        'person_id': row.personId,
        'local_blog_id': localBlogId,
        'user_name': row.userName,
        'display_name': row.displayName,
        'avatar_url': row.avatarUrl,
        'role': row.role
      });
    }
  }

  async listTeamUsers(localBlogId: number): Promise<PeopleTeamRow[]> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('people_team');
    predicates.equalTo('local_blog_id', localBlogId);
    const resultSet = await store.query(predicates,
      ['person_id', 'user_name', 'display_name', 'avatar_url', 'role']);
    const items: PeopleTeamRow[] = [];
    try {
      while (resultSet.goToNextRow()) {
        items.push({
          personId: resultSet.getString(resultSet.getColumnIndex('person_id')),
          userName: resultSet.getString(resultSet.getColumnIndex('user_name')),
          displayName: resultSet.getString(resultSet.getColumnIndex('display_name')),
          avatarUrl: resultSet.getString(resultSet.getColumnIndex('avatar_url')),
          role: resultSet.getString(resultSet.getColumnIndex('role'))
        });
      }
    } finally {
      resultSet.close();
    }
    items.sort((a: PeopleTeamRow, b: PeopleTeamRow) => {
      const left = `${a.displayName}${a.userName}`.toLowerCase();
      const right = `${b.displayName}${b.userName}`.toLowerCase();
      return left.localeCompare(right);
    });
    return items;
  }

  async deleteTeamUser(localBlogId: number, personId: string): Promise<void> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('people_team');
    predicates.equalTo('local_blog_id', localBlogId).equalTo('person_id', personId);
    await store.delete(predicates);
  }

  async countTeamUsers(localBlogId: number): Promise<number> {
    const rows = await this.listTeamUsers(localBlogId);
    return rows.length;
  }

  private readSiteRow(resultSet: relationalStore.ResultSet): SiteRecord {
    return {
      localId: resultSet.getLong(resultSet.getColumnIndex('localId')),
      siteId: resultSet.getLong(resultSet.getColumnIndex('siteId')),
      name: resultSet.getString(resultSet.getColumnIndex('name')),
      url: resultSet.getString(resultSet.getColumnIndex('url')),
      iconUrl: resultSet.getString(resultSet.getColumnIndex('iconUrl')),
      isWpCom: resultSet.getLong(resultSet.getColumnIndex('isWpCom')) === 1,
      isUsingWpComRestApi: resultSet.getLong(resultSet.getColumnIndex('isUsingWpComRestApi')) === 1,
      wpApiRestUrl: resultSet.getString(resultSet.getColumnIndex('wpApiRestUrl')),
      apiRestUsername: resultSet.getString(resultSet.getColumnIndex('apiRestUsername')),
      apiRestPassword: resultSet.getString(resultSet.getColumnIndex('apiRestPassword'))
    };
  }

  async listSites(): Promise<SiteRecord[]> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('sites');
    const resultSet = await store.query(predicates, ['localId', 'siteId', 'name', 'url', 'iconUrl',
      'isWpCom', 'isUsingWpComRestApi', 'wpApiRestUrl', 'apiRestUsername', 'apiRestPassword']);
    const items: SiteRecord[] = [];
    try {
      while (resultSet.goToNextRow()) {
        items.push(this.readSiteRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return items;
  }

  async getSiteByLocalId(localId: number): Promise<SiteRecord | undefined> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('sites');
    predicates.equalTo('localId', localId);
    const resultSet = await store.query(predicates, ['localId', 'siteId', 'name', 'url', 'iconUrl',
      'isWpCom', 'isUsingWpComRestApi', 'wpApiRestUrl', 'apiRestUsername', 'apiRestPassword']);
    try {
      if (resultSet.goToFirstRow()) {
        return this.readSiteRow(resultSet);
      }
      return undefined;
    } finally {
      resultSet.close();
    }
  }

  async getSiteBySiteId(siteId: number): Promise<SiteRecord | undefined> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('sites');
    predicates.equalTo('siteId', siteId);
    const resultSet = await store.query(predicates, ['localId', 'siteId', 'name', 'url', 'iconUrl',
      'isWpCom', 'isUsingWpComRestApi', 'wpApiRestUrl', 'apiRestUsername', 'apiRestPassword']);
    try {
      if (resultSet.goToFirstRow()) {
        return this.readSiteRow(resultSet);
      }
      return undefined;
    } finally {
      resultSet.close();
    }
  }

  async deleteSiteByLocalId(localId: number): Promise<void> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('sites');
    predicates.equalTo('localId', localId);
    await store.delete(predicates);
  }

  async upsertSite(site: SiteRecord): Promise<void> {
    const store = this.ensureStore();
    const values: relationalStore.ValuesBucket = {
      'localId': site.localId,
      'siteId': site.siteId,
      'name': site.name,
      'url': site.url,
      'iconUrl': site.iconUrl ?? '',
      'isWpCom': site.isWpCom ? 1 : 0,
      'isUsingWpComRestApi': site.isUsingWpComRestApi ? 1 : 0,
      'wpApiRestUrl': site.wpApiRestUrl ?? '',
      'apiRestUsername': site.apiRestUsername,
      'apiRestPassword': site.apiRestPassword
    };
    await store.insert('sites', values, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
  }

  private readCommentRow(resultSet: relationalStore.ResultSet): CommentRecord {
    return {
      id: resultSet.getLong(resultSet.getColumnIndex('id')),
      remoteCommentId: resultSet.getLong(resultSet.getColumnIndex('remoteCommentId')),
      remotePostId: resultSet.getLong(resultSet.getColumnIndex('remotePostId')),
      localSiteId: resultSet.getLong(resultSet.getColumnIndex('localSiteId')),
      remoteSiteId: resultSet.getLong(resultSet.getColumnIndex('remoteSiteId')),
      authorUrl: resultSet.getString(resultSet.getColumnIndex('authorUrl')),
      authorName: resultSet.getString(resultSet.getColumnIndex('authorName')),
      authorEmail: resultSet.getString(resultSet.getColumnIndex('authorEmail')),
      authorProfileImageUrl: resultSet.getString(resultSet.getColumnIndex('authorProfileImageUrl')),
      authorId: resultSet.getLong(resultSet.getColumnIndex('authorId')),
      postTitle: resultSet.getString(resultSet.getColumnIndex('postTitle')),
      status: resultSet.getString(resultSet.getColumnIndex('status')),
      datePublished: resultSet.getString(resultSet.getColumnIndex('datePublished')),
      publishedTimestamp: resultSet.getLong(resultSet.getColumnIndex('publishedTimestamp')),
      content: resultSet.getString(resultSet.getColumnIndex('content')),
      url: resultSet.getString(resultSet.getColumnIndex('url')),
      hasParent: resultSet.getLong(resultSet.getColumnIndex('hasParent')) === 1,
      parentId: resultSet.getLong(resultSet.getColumnIndex('parentId')),
      iLike: resultSet.getLong(resultSet.getColumnIndex('iLike')) === 1
    };
  }

  private commentValues(record: CommentRecord): relationalStore.ValuesBucket {
    return {
      'remoteCommentId': record.remoteCommentId,
      'remotePostId': record.remotePostId,
      'localSiteId': record.localSiteId,
      'remoteSiteId': record.remoteSiteId,
      'authorUrl': record.authorUrl,
      'authorName': record.authorName,
      'authorEmail': record.authorEmail,
      'authorProfileImageUrl': record.authorProfileImageUrl,
      'authorId': record.authorId,
      'postTitle': record.postTitle,
      'status': record.status,
      'datePublished': record.datePublished,
      'publishedTimestamp': record.publishedTimestamp,
      'content': record.content,
      'url': record.url,
      'hasParent': record.hasParent ? 1 : 0,
      'parentId': record.parentId,
      'iLike': record.iLike ? 1 : 0
    };
  }

  async upsertComment(record: CommentRecord): Promise<number> {
    const store = this.ensureStore();
    if (record.id > 0) {
      const predicates = new relationalStore.RdbPredicates('Comments');
      predicates.equalTo('id', record.id);
      await store.update(this.commentValues(record), predicates);
      return record.id;
    }
    const byRemote = new relationalStore.RdbPredicates('Comments');
    byRemote.equalTo('localSiteId', record.localSiteId).and().equalTo('remoteCommentId', record.remoteCommentId);
    const existing = await store.query(byRemote, ['id']);
    try {
      if (existing.goToFirstRow()) {
        const localId = existing.getLong(existing.getColumnIndex('id'));
        record.id = localId;
        await store.update(this.commentValues(record), byRemote);
        return localId;
      }
    } finally {
      existing.close();
    }
    return await store.insert('Comments', this.commentValues(record));
  }

  async deleteCommentByRemoteId(localSiteId: number, remoteCommentId: number): Promise<void> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('Comments');
    predicates.equalTo('localSiteId', localSiteId).and().equalTo('remoteCommentId', remoteCommentId);
    await store.delete(predicates);
  }

  async queryComments(localSiteId: number, statuses: string[], offset: number, limit: number): Promise<CommentRecord[]> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('Comments');
    predicates.equalTo('localSiteId', localSiteId);
    if (statuses.length > 0) {
      predicates.in('status', statuses);
    }
    predicates.orderByDesc('publishedTimestamp');
    predicates.limitAs(limit);
    predicates.offsetAs(offset);
    const resultSet = await store.query(predicates);
    const items: CommentRecord[] = [];
    try {
      while (resultSet.goToNextRow()) {
        items.push(this.readCommentRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return items;
  }

  async getCommentByRemoteId(localSiteId: number, remoteCommentId: number): Promise<CommentRecord | null> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('Comments');
    predicates.equalTo('localSiteId', localSiteId).and().equalTo('remoteCommentId', remoteCommentId);
    const resultSet = await store.query(predicates);
    try {
      if (resultSet.goToFirstRow()) {
        return this.readCommentRow(resultSet);
      }
      return null;
    } finally {
      resultSet.close();
    }
  }

  async clearCommentsForSiteAndStatuses(localSiteId: number, statuses: string[]): Promise<void> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('Comments');
    predicates.equalTo('localSiteId', localSiteId);
    if (statuses.length > 0) {
      predicates.in('status', statuses);
    }
    await store.delete(predicates);
  }

  private readActivityLogRow(resultSet: relationalStore.ResultSet): ActivityLogRecord {
    return {
      localSiteId: resultSet.getLong(resultSet.getColumnIndex('local_site_id')),
      remoteSiteId: resultSet.getLong(resultSet.getColumnIndex('remote_site_id')),
      activityId: resultSet.getString(resultSet.getColumnIndex('activity_id')),
      summary: resultSet.getString(resultSet.getColumnIndex('summary')),
      text: resultSet.getString(resultSet.getColumnIndex('text')),
      formattableJson: resultSet.getString(resultSet.getColumnIndex('formattable_json')),
      name: resultSet.getString(resultSet.getColumnIndex('name')),
      type: resultSet.getString(resultSet.getColumnIndex('type')),
      gridicon: resultSet.getString(resultSet.getColumnIndex('gridicon')),
      status: resultSet.getString(resultSet.getColumnIndex('status')),
      rewindable: resultSet.getLong(resultSet.getColumnIndex('rewindable')) === 1,
      rewindId: resultSet.getString(resultSet.getColumnIndex('rewind_id')),
      publishedMs: resultSet.getLong(resultSet.getColumnIndex('published')),
      discarded: resultSet.getLong(resultSet.getColumnIndex('discarded')) === 1,
      displayName: resultSet.getString(resultSet.getColumnIndex('display_name')),
      actorType: resultSet.getString(resultSet.getColumnIndex('actor_type')),
      wpcomUserId: resultSet.getLong(resultSet.getColumnIndex('wpcom_user_id')),
      avatarUrl: resultSet.getString(resultSet.getColumnIndex('avatar_url')),
      role: resultSet.getString(resultSet.getColumnIndex('role'))
    };
  }

  private activityValues(record: ActivityLogRecord): relationalStore.ValuesBucket {
    return {
      'local_site_id': record.localSiteId,
      'remote_site_id': record.remoteSiteId,
      'activity_id': record.activityId,
      'summary': record.summary,
      'text': record.text,
      'formattable_json': record.formattableJson,
      'name': record.name,
      'type': record.type,
      'gridicon': record.gridicon,
      'status': record.status,
      'rewindable': record.rewindable ? 1 : 0,
      'rewind_id': record.rewindId,
      'published': record.publishedMs,
      'discarded': record.discarded ? 1 : 0,
      'display_name': record.displayName,
      'actor_type': record.actorType,
      'wpcom_user_id': record.wpcomUserId,
      'avatar_url': record.avatarUrl,
      'role': record.role
    };
  }

  async upsertActivityLogs(records: ActivityLogRecord[]): Promise<void> {
    const store = this.ensureStore();
    for (const record of records) {
      const predicates = new relationalStore.RdbPredicates('activity_log');
      predicates.equalTo('local_site_id', record.localSiteId).equalTo('activity_id', record.activityId);
      const existing = await store.query(predicates, ['_id']);
      try {
        if (existing.goToFirstRow()) {
          await store.update(this.activityValues(record), predicates);
        } else {
          await store.insert('activity_log', this.activityValues(record));
        }
      } finally {
        existing.close();
      }
    }
  }

  async getActivityLogsForSite(localSiteId: number, rewindableOnly: boolean): Promise<ActivityLogRecord[]> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('activity_log');
    predicates.equalTo('local_site_id', localSiteId);
    if (rewindableOnly) {
      predicates.equalTo('rewindable', 1);
    }
    predicates.orderByDesc('published');
    const resultSet = await store.query(predicates);
    const items: ActivityLogRecord[] = [];
    try {
      while (resultSet.goToNextRow()) {
        items.push(this.readActivityLogRow(resultSet));
      }
    } finally {
      resultSet.close();
    }
    return items;
  }

  async getActivityLogById(localSiteId: number, activityId: string): Promise<ActivityLogRecord | undefined> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('activity_log');
    predicates.equalTo('local_site_id', localSiteId).equalTo('activity_id', activityId);
    const resultSet = await store.query(predicates);
    try {
      if (resultSet.goToFirstRow()) {
        return this.readActivityLogRow(resultSet);
      }
      return undefined;
    } finally {
      resultSet.close();
    }
  }

  async clearActivityLogsForSite(localSiteId: number): Promise<void> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('activity_log');
    predicates.equalTo('local_site_id', localSiteId);
    await store.delete(predicates);
  }

  async saveDashboardCardJson(localSiteId: number, type: string, date: string, json: string): Promise<void> {
    const store = this.ensureStore();
    const row: relationalStore.ValuesBucket = {
      'local_site_id': localSiteId,
      'type': type,
      'date': date,
      'json': json
    };
    const predicates = new relationalStore.RdbPredicates('dashboard_cards');
    predicates.equalTo('local_site_id', localSiteId).equalTo('type', type);
    const existing = await store.query(predicates, ['local_site_id']);
    try {
      if (existing.goToFirstRow()) {
        await store.update(row, predicates);
      } else {
        await store.insert('dashboard_cards', row);
      }
    } finally {
      existing.close();
    }
  }

  async getDashboardCardJson(localSiteId: number, type: string): Promise<string | undefined> {
    const store = this.ensureStore();
    const predicates = new relationalStore.RdbPredicates('dashboard_cards');
    predicates.equalTo('local_site_id', localSiteId).equalTo('type', type);
    const resultSet = await store.query(predicates, ['json']);
    try {
      if (resultSet.goToFirstRow()) {
        return resultSet.getString(resultSet.getColumnIndex('json'));
      }
      return undefined;
    } finally {
      resultSet.close();
    }
  }
}

export const wordPressRdbStore: WordPressRdbStore = new WordPressRdbStore();
