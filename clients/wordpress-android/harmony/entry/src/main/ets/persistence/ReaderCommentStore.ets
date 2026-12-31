import { relationalStore } from '@kit.ArkData';
import { readerRdbStore } from './ReaderRdbStore';
import { ReaderCommentItem } from '../comments/model/ReaderCommentListPage/ReaderCommentItem';

const TABLE: string = 'tbl_comments';

export class ReaderCommentStore {
  static async listForPost(blogId: number, postId: number): Promise<ReaderCommentItem[]> {
    const store = await readerRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates(TABLE);
    predicates.equalTo('blog_id', blogId);
    predicates.equalTo('post_id', postId);
    predicates.orderByAsc('timestamp');
    const rs = await store.query(predicates);
    const items: ReaderCommentItem[] = [];
    try {
      while (rs.goToNextRow()) {
        items.push({
          id: rs.getLong(rs.getColumnIndex('comment_id')),
          parentId: rs.getLong(rs.getColumnIndex('parent_id')),
          level: 0,
          author: rs.getString(rs.getColumnIndex('author_name')),
          authorBlogId: rs.getLong(rs.getColumnIndex('author_blog_id')),
          avatar: rs.getString(rs.getColumnIndex('author_avatar')),
          date: rs.getString(rs.getColumnIndex('published')),
          text: rs.getString(rs.getColumnIndex('text')),
          isPostAuthor: false,
          liked: rs.getLong(rs.getColumnIndex('is_liked')) !== 0,
          likes: rs.getLong(rs.getColumnIndex('num_likes')),
          pending: false
        });
      }
    } finally {
      rs.close();
    }
    return items;
  }

  static async clearForPost(blogId: number, postId: number): Promise<void> {
    const store = await readerRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates(TABLE);
    predicates.equalTo('blog_id', blogId);
    predicates.equalTo('post_id', postId);
    await store.delete(predicates);
  }

  static async upsert(blogId: number, postId: number, item: ReaderCommentItem, pageNumber: number): Promise<void> {
    const store = await readerRdbStore.openStore();
    const bucket: relationalStore.ValuesBucket = {
      'blog_id': blogId,
      'post_id': postId,
      'comment_id': item.id,
      'parent_id': item.parentId,
      'author_name': item.author,
      'author_avatar': typeof item.avatar === 'string' ? item.avatar : '',
      'author_blog_id': item.authorBlogId,
      'published': item.date,
      'timestamp': Date.now(),
      'text': item.text,
      'num_likes': item.likes,
      'is_liked': item.liked ? 1 : 0,
      'page_number': pageNumber,
      'status': 'approved'
    };
    await store.insert(TABLE, bucket, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
  }

  static async deleteComment(blogId: number, postId: number, commentId: number): Promise<void> {
    const store = await readerRdbStore.openStore();
    const predicates = new relationalStore.RdbPredicates(TABLE);
    predicates.equalTo('blog_id', blogId);
    predicates.equalTo('post_id', postId);
    predicates.equalTo('comment_id', commentId);
    await store.delete(predicates);
  }
}