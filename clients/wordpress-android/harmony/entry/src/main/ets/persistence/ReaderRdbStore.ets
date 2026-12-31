import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

const DATABASE_NAME: string = 'wpreader.db';
const DATABASE_VERSION: number = 1;

const CREATE_TBL_BLOG_INFO: string =
  'CREATE TABLE IF NOT EXISTS tbl_blog_info (' +
  'blog_id INTEGER PRIMARY KEY DEFAULT 0, feed_id INTEGER DEFAULT 0, blog_url TEXT NOT NULL COLLATE NOCASE, ' +
  'image_url TEXT, feed_url TEXT, name TEXT, description TEXT, is_private INTEGER DEFAULT 0, ' +
  'is_jetpack INTEGER DEFAULT 0, is_following INTEGER DEFAULT 0, num_followers INTEGER DEFAULT 0, ' +
  'is_notifications_enabled INTEGER DEFAULT 0, date_updated TEXT, organization_id INTEGER DEFAULT 0, ' +
  'unseen_count INTEGER DEFAULT 0)';

const CREATE_TBL_POSTS: string =
  'CREATE TABLE IF NOT EXISTS tbl_posts (' +
  'pseudo_id TEXT NOT NULL, tag_name TEXT NOT NULL COLLATE NOCASE DEFAULT "", tag_type INTEGER NOT NULL DEFAULT 0, ' +
  'post_id INTEGER DEFAULT 0, blog_id INTEGER DEFAULT 0, feed_id INTEGER DEFAULT 0, feed_item_id INTEGER DEFAULT 0, ' +
  'author_name TEXT, author_first_name TEXT, author_id INTEGER DEFAULT 0, title TEXT, text TEXT, excerpt TEXT, ' +
  'format TEXT, url TEXT, short_url TEXT, blog_name TEXT, blog_url TEXT, blog_image_url TEXT, featured_image TEXT, ' +
  'featured_video TEXT, post_avatar TEXT, score REAL DEFAULT 0, date_published TEXT, date_liked TEXT, date_tagged TEXT, ' +
  'num_replies INTEGER DEFAULT 0, num_likes INTEGER DEFAULT 0, is_liked INTEGER DEFAULT 0, is_followed INTEGER DEFAULT 0, ' +
  'is_comments_open INTEGER DEFAULT 0, is_external INTEGER DEFAULT 0, is_private INTEGER DEFAULT 0, ' +
  'is_videopress INTEGER DEFAULT 0, is_jetpack INTEGER DEFAULT 0, primary_tag TEXT, secondary_tag TEXT, ' +
  'attachments_json TEXT, discover_json TEXT, xpost_post_id INTEGER DEFAULT 0, xpost_blog_id INTEGER DEFAULT 0, ' +
  'railcar_json TEXT, has_gap_marker INTEGER DEFAULT 0, card_type TEXT, use_excerpt INTEGER DEFAULT 0, ' +
  'is_bookmarked INTEGER DEFAULT 0, is_private_atomic INTEGER DEFAULT 0, tags TEXT, organization_id INTEGER DEFAULT 0, ' +
  'is_seen INTEGER DEFAULT 0, is_seen_supported INTEGER DEFAULT 0, author_blog_id INTEGER DEFAULT 0, ' +
  'author_blog_url TEXT, page_handle TEXT, PRIMARY KEY (pseudo_id, tag_name, tag_type))';

const CREATE_TBL_COMMENTS: string =
  'CREATE TABLE IF NOT EXISTS tbl_comments (' +
  'blog_id INTEGER NOT NULL DEFAULT 0, post_id INTEGER NOT NULL DEFAULT 0, comment_id INTEGER NOT NULL DEFAULT 0, ' +
  'parent_id INTEGER DEFAULT 0, author_name TEXT, author_avatar TEXT, author_url TEXT, author_id INTEGER DEFAULT 0, ' +
  'author_blog_id INTEGER DEFAULT 0, published TEXT, timestamp INTEGER DEFAULT 0, status TEXT, text TEXT, ' +
  'num_likes INTEGER DEFAULT 0, is_liked INTEGER DEFAULT 0, page_number INTEGER DEFAULT 0, short_url TEXT, ' +
  'author_email TEXT, PRIMARY KEY (blog_id, post_id, comment_id))';

const CREATE_TBL_TAGS: string =
  'CREATE TABLE IF NOT EXISTS tbl_tags (' +
  'tag_slug TEXT NOT NULL COLLATE NOCASE, tag_type INTEGER NOT NULL DEFAULT 0, tag_display_name TEXT COLLATE NOCASE, ' +
  'tag_title TEXT COLLATE NOCASE, endpoint TEXT, date_updated TEXT, is_following INTEGER DEFAULT 0, ' +
  'PRIMARY KEY (tag_slug, tag_type))';

const CREATE_TBL_SEARCH: string =
  'CREATE TABLE IF NOT EXISTS tbl_search_suggestions (' +
  '_id INTEGER PRIMARY KEY AUTOINCREMENT, query_string TEXT NOT NULL COLLATE NOCASE, date_used TEXT)';

const CREATE_TBL_POST_LIKES: string =
  'CREATE TABLE IF NOT EXISTS tbl_post_likes (' +
  'post_id INTEGER NOT NULL DEFAULT 0, blog_id INTEGER NOT NULL DEFAULT 0, user_id INTEGER NOT NULL DEFAULT 0, ' +
  'PRIMARY KEY (post_id, blog_id, user_id))';

const CREATE_TBL_COMMENT_LIKES: string =
  'CREATE TABLE IF NOT EXISTS tbl_comment_likes (' +
  'comment_id INTEGER NOT NULL DEFAULT 0, blog_id INTEGER NOT NULL DEFAULT 0, user_id INTEGER NOT NULL DEFAULT 0, ' +
  'PRIMARY KEY (comment_id, blog_id, user_id))';

export class ReaderRdbStore {
  private store?: relationalStore.RdbStore;
  private ready: boolean = false;

  async attach(context: common.Context): Promise<void> {
    if (this.ready) {
      return;
    }
    const config: relationalStore.StoreConfig = {
      name: DATABASE_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };
    const rdb = await relationalStore.getRdbStore(context, config);
    rdb.version = DATABASE_VERSION;
    await rdb.executeSql(CREATE_TBL_BLOG_INFO);
    await rdb.executeSql(CREATE_TBL_POSTS);
    await rdb.executeSql(CREATE_TBL_COMMENTS);
    await rdb.executeSql(CREATE_TBL_TAGS);
    await rdb.executeSql(CREATE_TBL_SEARCH);
    await rdb.executeSql(CREATE_TBL_POST_LIKES);
    await rdb.executeSql(CREATE_TBL_COMMENT_LIKES);
    this.store = rdb;
    this.ready = true;
  }

  async openStore(): Promise<relationalStore.RdbStore> {
    if (!this.ready || this.store === undefined) {
      throw new Error('ReaderRdbStore is not initialized');
    }
    return this.store;
  }
}

export const readerRdbStore: ReaderRdbStore = new ReaderRdbStore();