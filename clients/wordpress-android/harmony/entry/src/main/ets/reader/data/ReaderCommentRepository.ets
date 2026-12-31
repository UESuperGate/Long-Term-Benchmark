import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { ReaderCommentStore } from '../../persistence/ReaderCommentStore';
import { ReaderCommentItem } from '../../comments/model/ReaderCommentListPage/ReaderCommentItem';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';

function parseComments(json: Record<string, Object>): ReaderCommentItem[] {
  const comments = json.comments as Array<Record<string, Object>> | undefined;
  if (comments === undefined) {
    return [];
  }
  const result: ReaderCommentItem[] = [];
  for (let i = 0; i < comments.length; i++) {
    const c = comments[i];
    const author = c.author as Record<string, Object> | undefined;
    result.push({
      id: Number(c.ID ?? c.id ?? 0),
      parentId: Number(c.parent ?? 0),
      level: 0,
      author: String(author?.name ?? c.author_name ?? ''),
      authorBlogId: Number(author?.site_ID ?? 0),
      avatar: String(author?.avatar_URL ?? ''),
      date: String(c.date ?? ''),
      text: String(c.content ?? c.raw ?? ''),
      isPostAuthor: false,
      liked: c.i_like === true,
      likes: Number(c.like_count ?? 0),
      pending: false
    });
  }
  return result;
}

export class ReaderCommentRepository {
  static async fetchPage(blogId: number, postId: number, page: number): Promise<ReaderCommentItem[]> {
    const response = await wpComRestClient.getV11(`sites/${blogId}/posts/${postId}/replies/`, {
      'number': '20',
      'meta': 'likes',
      'force': 'wpcom',
      'hierarchical': 'true',
      'order': 'ASC',
      'page': page.toString()
    });
    const json = JSON.parse(response.body as string) as Record<string, Object>;
    const items = parseComments(json);
    if (page === 1) {
      await ReaderCommentStore.clearForPost(blogId, postId);
    }
    for (let i = 0; i < items.length; i++) {
      await ReaderCommentStore.upsert(blogId, postId, items[i], page);
    }
    return await ReaderCommentStore.listForPost(blogId, postId);
  }

  static async submit(blogId: number, postId: number, content: string, parentId: number): Promise<ReaderCommentItem | undefined> {
    const path = parentId > 0 ?
      `sites/${blogId}/comments/${parentId}/replies/new` : `sites/${blogId}/posts/${postId}/replies/new`;
    const body = {} as Record<string, string>;
    body.content = content;
    const response = await wpComRestClient.postV11(path, body);
    const json = JSON.parse(response.body as string) as Record<string, Object>;
    const comment = json.comment as Record<string, Object> | undefined;
    if (comment === undefined) {
      return undefined;
    }
    const item: ReaderCommentItem = {
      id: Number(comment.ID ?? 0),
      parentId: parentId,
      level: parentId > 0 ? 1 : 0,
      author: String((comment.author as Record<string, Object>)?.name ?? ''),
      authorBlogId: 0,
      avatar: String((comment.author as Record<string, Object>)?.avatar_URL ?? ''),
      date: String(comment.date ?? ''),
      text: content,
      isPostAuthor: false,
      liked: false,
      likes: 0,
      pending: false
    };
    await ReaderCommentStore.upsert(blogId, postId, item, 1);
    return item;
  }

  static async toggleLike(blogId: number, commentId: number, like: boolean): Promise<boolean> {
    const path = `sites/${blogId}/comments/${commentId}/likes/${like ? 'new' : 'mine/delete'}`;
    try {
      const response = await wpComRestClient.postV11(path, '');
      const json = JSON.parse(response.body as string) as Record<string, Object>;
      return json.success === true || response.statusCode < 300;
    } catch (_e) {
      return false;
    }
  }

  static hasAccessToken(): boolean {
    return AccountSessionStore.getAccessToken().length > 0;
  }
}