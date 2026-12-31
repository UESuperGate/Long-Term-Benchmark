import { relationalStore } from '@kit.ArkData';
import { readerRdbStore } from './ReaderRdbStore';
import { ReaderDiscoverPost } from '../reader/viewmodel/ReaderDiscoverTabsPageViewModel';

const TABLE: string = 'tbl_posts';

export interface ReaderPostRecord {
  pseudoId: string;
  tagName: string;
  tagType: number;
  postId: number;
  blogId: number;
  feedId: number;
  title: string;
  excerpt: string;
  blogName: string;
  featuredImage: string;
  datePublished: string;
  numLikes: number;
  numReplies: number;
  isLiked: boolean;
  isFollowed: boolean;
  pageHandle: string;
}

export class ReaderPostStore {
  static async setFollowStatusForBlog(blogId: number, followed: boolean): Promise<void> {
    const store = await readerRdbStore.openStore();
    const values: relationalStore.ValuesBucket = { 'is_followed': followed ? 1 : 0 };
    const predicates = new relationalStore.RdbPredicates(TABLE);
    predicates.equalTo('blog_id', blogId);
    await store.update(values, predicates);
  }

  static async replacePostsForTag(tagName: string, tagType: number, posts: ReaderPostRecord[]): Promise<void> {
    const store = await readerRdbStore.openStore();
    const deletePred = new relationalStore.RdbPredicates(TABLE);
    deletePred.equalTo('tag_name', tagName);
    deletePred.equalTo('tag_type', tagType);
    await store.delete(deletePred);
    for (let i = 0; i < posts.length; i++) {
      await ReaderPostStore.insert(store, posts[i]);
    }
  }

  static async appendPosts(posts: ReaderPostRecord[]): Promise<void> {
    const store = await readerRdbStore.openStore();
    for (let i = 0; i < posts.length; i++) {
      await ReaderPostStore.insert(store, posts[i]);
    }
  }

  static async listByTag(tagName: string, tagType: number, limit: number = 200): Promise<ReaderPostRecord[]> {
    const store = await readerRdbStore.openStore();
    const sql: string =
      'SELECT pseudo_id, tag_name, tag_type, post_id, blog_id, feed_id, title, excerpt, blog_name, featured_image, ' +
      'date_published, num_likes, num_replies, is_liked, is_followed, page_handle FROM tbl_posts ' +
      'WHERE tag_name=? AND tag_type=? ORDER BY date_tagged DESC, date_published DESC LIMIT ?';
    const rs = await store.querySql(sql, [tagName, tagType.toString(), limit.toString()]);
    return ReaderPostStore.readAll(rs);
  }

  static async getPost(blogId: number, postId: number): Promise<ReaderPostRecord | undefined> {
    const store = await readerRdbStore.openStore();
    const sql: string =
      'SELECT pseudo_id, tag_name, tag_type, post_id, blog_id, feed_id, title, excerpt, blog_name, featured_image, ' +
      'date_published, num_likes, num_replies, is_liked, is_followed, page_handle, text, url, is_bookmarked ' +
      'FROM tbl_posts WHERE blog_id=? AND post_id=? LIMIT 1';
    const rs = await store.querySql(sql, [blogId.toString(), postId.toString()]);
    try {
      if (rs.goToNextRow()) {
        return ReaderPostStore.readOne(rs);
      }
    } finally {
      rs.close();
    }
    return undefined;
  }

  static toDiscoverPost(record: ReaderPostRecord): ReaderDiscoverPost {
    return {
      id: record.postId.toString(),
      blogId: record.blogId.toString(),
      blogName: record.blogName,
      published: record.datePublished,
      title: record.title,
      excerpt: record.excerpt,
      image: record.featuredImage,
      likeCount: record.numLikes.toString(),
      commentCount: record.numReplies.toString(),
      liked: record.isLiked,
      following: record.isFollowed
    };
  }

  private static async insert(store: relationalStore.RdbStore, post: ReaderPostRecord): Promise<void> {
    const bucket: relationalStore.ValuesBucket = {
      'pseudo_id': post.pseudoId,
      'tag_name': post.tagName,
      'tag_type': post.tagType,
      'post_id': post.postId,
      'blog_id': post.blogId,
      'feed_id': post.feedId,
      'title': post.title,
      'excerpt': post.excerpt,
      'blog_name': post.blogName,
      'featured_image': post.featuredImage,
      'date_published': post.datePublished,
      'date_tagged': post.datePublished,
      'num_likes': post.numLikes,
      'num_replies': post.numReplies,
      'is_liked': post.isLiked ? 1 : 0,
      'is_followed': post.isFollowed ? 1 : 0,
      'page_handle': post.pageHandle
    };
    await store.insert(TABLE, bucket, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
  }

  private static readOne(rs: relationalStore.ResultSet): ReaderPostRecord {
    return {
      pseudoId: rs.getString(rs.getColumnIndex('pseudo_id')),
      tagName: rs.getString(rs.getColumnIndex('tag_name')),
      tagType: rs.getLong(rs.getColumnIndex('tag_type')),
      postId: rs.getLong(rs.getColumnIndex('post_id')),
      blogId: rs.getLong(rs.getColumnIndex('blog_id')),
      feedId: rs.getLong(rs.getColumnIndex('feed_id')),
      title: rs.getString(rs.getColumnIndex('title')),
      excerpt: rs.getString(rs.getColumnIndex('excerpt')),
      blogName: rs.getString(rs.getColumnIndex('blog_name')),
      featuredImage: rs.getString(rs.getColumnIndex('featured_image')),
      datePublished: rs.getString(rs.getColumnIndex('date_published')),
      numLikes: rs.getLong(rs.getColumnIndex('num_likes')),
      numReplies: rs.getLong(rs.getColumnIndex('num_replies')),
      isLiked: rs.getLong(rs.getColumnIndex('is_liked')) !== 0,
      isFollowed: rs.getLong(rs.getColumnIndex('is_followed')) !== 0,
      pageHandle: rs.getString(rs.getColumnIndex('page_handle'))
    };
  }

  private static readAll(rs: relationalStore.ResultSet): ReaderPostRecord[] {
    const items: ReaderPostRecord[] = [];
    try {
      while (rs.goToNextRow()) {
        items.push(ReaderPostStore.readOne(rs));
      }
    } finally {
      rs.close();
    }
    return items;
  }
}