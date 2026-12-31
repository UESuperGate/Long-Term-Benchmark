import { relationalStore } from '@kit.ArkData';
import { readerRdbStore } from './ReaderRdbStore';
import { ReaderBlogRow, blogFromRow, ReaderBlog } from '../reader/model/ReaderBlogPage/ReaderBlog';

const TABLE: string = 'tbl_blog_info';

export class ReaderBlogInfoStore {
  static async listFollowed(): Promise<ReaderBlog[]> {
    const store = await readerRdbStore.openStore();
    const sql: string =
      'SELECT blog_id, feed_id, blog_url, feed_url, image_url, name, description, is_private, is_jetpack, ' +
      'is_following, num_followers, is_notifications_enabled FROM tbl_blog_info WHERE is_following!=0 ' +
      'ORDER BY name COLLATE NOCASE, blog_url';
    const resultSet = await store.querySql(sql, []);
    const blogs: ReaderBlog[] = [];
    try {
      while (resultSet.goToNextRow()) {
        blogs.push(blogFromRow(ReaderBlogInfoStore.readRow(resultSet)));
      }
    } finally {
      resultSet.close();
    }
    return blogs;
  }

  static async setFollowedBlogId(blogId: number, followed: boolean): Promise<void> {
    const store = await readerRdbStore.openStore();
    const values: relationalStore.ValuesBucket = { 'is_following': followed ? 1 : 0 };
    const predicates = new relationalStore.RdbPredicates(TABLE);
    predicates.equalTo('blog_id', blogId);
    await store.update(values, predicates);
  }

  static async setFollowedFeedId(feedId: number, followed: boolean): Promise<void> {
    const store = await readerRdbStore.openStore();
    const values: relationalStore.ValuesBucket = { 'is_following': followed ? 1 : 0 };
    const predicates = new relationalStore.RdbPredicates(TABLE);
    predicates.equalTo('feed_id', feedId);
    await store.update(values, predicates);
  }

  static async upsertBlog(row: ReaderBlogRow): Promise<void> {
    const store = await readerRdbStore.openStore();
    const bucket: relationalStore.ValuesBucket = {
      'blog_id': row.blog_id,
      'feed_id': row.feed_id,
      'blog_url': row.blog_url,
      'feed_url': row.feed_url,
      'image_url': row.image_url,
      'name': row.name,
      'description': row.description,
      'is_private': row.is_private ? 1 : 0,
      'is_jetpack': row.is_jetpack ? 1 : 0,
      'is_following': row.is_following ? 1 : 0,
      'num_followers': row.num_followers,
      'is_notifications_enabled': row.is_notifications_enabled ? 1 : 0
    };
    await store.insert(TABLE, bucket, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
  }

  private static readRow(resultSet: relationalStore.ResultSet): ReaderBlogRow {
    return {
      blog_id: resultSet.getLong(resultSet.getColumnIndex('blog_id')),
      feed_id: resultSet.getLong(resultSet.getColumnIndex('feed_id')),
      blog_url: resultSet.getString(resultSet.getColumnIndex('blog_url')),
      feed_url: resultSet.getString(resultSet.getColumnIndex('feed_url')),
      image_url: resultSet.getString(resultSet.getColumnIndex('image_url')),
      name: resultSet.getString(resultSet.getColumnIndex('name')),
      description: resultSet.getString(resultSet.getColumnIndex('description')),
      is_private: resultSet.getLong(resultSet.getColumnIndex('is_private')) !== 0,
      is_jetpack: resultSet.getLong(resultSet.getColumnIndex('is_jetpack')) !== 0,
      is_following: resultSet.getLong(resultSet.getColumnIndex('is_following')) !== 0,
      num_followers: resultSet.getLong(resultSet.getColumnIndex('num_followers')),
      is_notifications_enabled: resultSet.getLong(resultSet.getColumnIndex('is_notifications_enabled')) !== 0
    };
  }
}