import { SiteRecord } from '../../persistence/model/SiteRecord';
import { CommentRecord } from '../../persistence/model/CommentRecord';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { wpComRestV11Client } from '../../connectivity/WpComRestV11Client';
import { wpSiteRestClient } from '../../connectivity/WpSiteRestClient';
import { WpApiClientKind, WpApiRootResolver } from '../../connectivity/WpApiRootResolver';
import { wpApiClientRegistry } from '../../connectivity/WpApiClientRegistry';
import { WpNetworkError } from '../../connectivity/model/WpNetworkTypes';
import { CommentFilter, cacheStatusesForFilter, pageSizeForFilter, wpComV11StatusForFilter, wpV2StatusForFilter } from '../model/CommentFilter';

export interface CommentsPageResult {
  comments: CommentRecord[];
  hasMore: boolean;
  errorMessage?: string;
}

interface UnifiedCommentsQuery {
  offset: string;
  number: string;
  force: string;
  status?: string;
}

interface RsCommentsQuery {
  context: string;
  per_page: string;
  page: string;
  orderby: string;
  order: string;
  status?: string;
  search?: string;
}

interface CommentContextQuery {
  context: string;
}

interface CommentStatusBody {
  status: string;
  date: string;
  content: string;
}

interface CommentStatusOnlyBody {
  status: string;
}

interface CommentReplyBody {
  content: string;
}

interface CommentReplyV2Body {
  post: string;
  parent: string;
  content: string;
}

interface CommentForceQuery {
  force: string;
}

interface EmptyJsonBody {
}

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

function commentsPage(comments: CommentRecord[], hasMore: boolean, errorMessage?: string): CommentsPageResult {
  const page: CommentsPageResult = {
    comments: comments,
    hasMore: hasMore,
    errorMessage: errorMessage
  };
  return page;
}

function gravatarUrl(email: string): string {
  if (email.length === 0) {
    return '';
  }
  return `https://www.gravatar.com/avatar/?d=mm&s=96`;
}

function parseTimestamp(iso: string): number {
  const t = Date.parse(iso);
  return Number.isNaN(t) ? 0 : t;
}

function normalizeStatus(raw: string): string {
  const lower = raw.toLowerCase();
  if (lower === 'approve') {
    return 'approved';
  }
  if (lower === 'hold') {
    return 'unapproved';
  }
  return lower;
}

function mapV11Comment(site: SiteRecord, obj: Record<string, Object>): CommentRecord {
  const author = obj['author'] as Record<string, Object> | undefined;
  const authorName = author !== undefined ? String(author['name'] ?? '') : String(obj['author_name'] ?? '');
  const authorEmail = author !== undefined ? String(author['email'] ?? '') : String(obj['author_email'] ?? '');
  const avatar = author !== undefined ? String(author['avatar_URL'] ?? '') : '';
  const status = normalizeStatus(String(obj['status'] ?? ''));
  const id = Number(obj['ID'] ?? obj['id'] ?? 0);
  const postId = Number(obj['post_ID'] ?? obj['post'] ?? 0);
  const parent = Number(obj['parent'] ?? 0);
  const date = String(obj['date'] ?? '');
  const content = String(obj['content'] ?? obj['raw'] ?? '');
  const url = String(obj['URL'] ?? obj['link'] ?? '');
  const postTitle = String(obj['post_title'] ?? '');
  const iLike = Boolean(obj['i_like'] ?? false);
  const record: CommentRecord = {
    id: 0,
    remoteCommentId: id,
    remotePostId: postId,
    localSiteId: site.localId,
    remoteSiteId: site.siteId,
    authorUrl: String(obj['author_url'] ?? ''),
    authorName: authorName,
    authorEmail: authorEmail,
    authorProfileImageUrl: avatar.length > 0 ? avatar : gravatarUrl(authorEmail),
    authorId: Number(obj['author_ID'] ?? 0),
    postTitle: postTitle,
    status: status,
    datePublished: date,
    publishedTimestamp: parseTimestamp(date),
    content: content,
    url: url,
    hasParent: parent > 0,
    parentId: parent,
    iLike: iLike
  };
  return record;
}

function mapV2Comment(site: SiteRecord, obj: Record<string, Object>): CommentRecord {
  const titleObj = obj['post_title'] as Record<string, Object> | undefined;
  const postTitle = titleObj !== undefined ? String(titleObj['rendered'] ?? '') : '';
  const contentObj = obj['content'] as Record<string, Object> | undefined;
  const content = contentObj !== undefined ? String(contentObj['rendered'] ?? contentObj['raw'] ?? '') : '';
  const authorName = String(obj['author_name'] ?? '');
  const authorEmail = String(obj['author_email'] ?? '');
  const avatar = String(obj['author_avatar_urls'] ?? '');
  const status = normalizeStatus(String(obj['status'] ?? ''));
  const date = String(obj['date_gmt'] ?? obj['date'] ?? '');
  const id = Number(obj['id'] ?? 0);
  const postId = Number(obj['post'] ?? 0);
  const parent = Number(obj['parent'] ?? 0);
  const url = String(obj['link'] ?? '');
  const record: CommentRecord = {
    id: 0,
    remoteCommentId: id,
    remotePostId: postId,
    localSiteId: site.localId,
    remoteSiteId: site.siteId,
    authorUrl: String(obj['author_url'] ?? ''),
    authorName: authorName,
    authorEmail: authorEmail,
    authorProfileImageUrl: avatar.length > 0 ? avatar : gravatarUrl(authorEmail),
    authorId: Number(obj['author'] ?? 0),
    postTitle: postTitle,
    status: status,
    datePublished: date,
    publishedTimestamp: parseTimestamp(date),
    content: content,
    url: url,
    hasParent: parent > 0,
    parentId: parent,
    iLike: false
  };
  return record;
}

function decodeWpError(body: string): string {
  try {
    const obj = JSON.parse(body) as Record<string, Object>;
    const message = obj['message'];
    if (message !== undefined) {
      return String(message);
    }
    const code = obj['code'];
    if (code !== undefined) {
      return String(code);
    }
  } catch (_e) {
    // ignore
  }
  return body.length > 0 && body.length < 200 ? body : '';
}

export class CommentsRepository {
  private postTitleCache: Map<string, string> = new Map();

  private titleCacheKey(localSiteId: number, postId: number): string {
    return `${localSiteId}:${postId}`;
  }

  unrepliedFilter(comments: CommentRecord[], currentUserId: number): CommentRecord[] {
    const repliedParents = new Set<number>();
    for (let i = 0; i < comments.length; i++) {
      const c = comments[i];
      if (c.parentId > 0 && c.authorId === currentUserId) {
        repliedParents.add(c.parentId);
      }
    }
    const result: CommentRecord[] = [];
    for (let i = 0; i < comments.length; i++) {
      const c = comments[i];
      if (c.parentId !== 0) {
        continue;
      }
      if (c.authorId === currentUserId) {
        continue;
      }
      if (repliedParents.has(c.remoteCommentId)) {
        continue;
      }
      result.push(c);
    }
    return result;
  }

  async readCachedPage(site: SiteRecord, filter: CommentFilter, offset: number, limit: number): Promise<CommentRecord[]> {
    const statuses = cacheStatusesForFilter(filter);
    let rows = await wordPressRdbStore.queryComments(site.localId, statuses, offset, limit);
    if (filter === CommentFilter.UNREPLIED) {
      rows = this.unrepliedFilter(rows, 0);
    }
    return rows;
  }

  async fetchUnifiedListPage(site: SiteRecord, filter: CommentFilter, offset: number): Promise<CommentsPageResult> {
    const number = pageSizeForFilter(filter);
    const clientKind = WpApiRootResolver.resolveClientKind(site);
    try {
      let mapped: CommentRecord[] = [];
      if (clientKind === WpApiClientKind.WPCOM_REST) {
        const query = stringQuery();
        query.offset = String(offset);
        query.number = String(number);
        query.force = 'wpcom';
        const status = wpComV11StatusForFilter(filter);
        if (status !== undefined) {
          query.status = status;
        }
        const response = await wpComRestV11Client.get(`sites/${site.siteId}/comments/`, query);
        const root = JSON.parse(response.body) as Record<string, Object>;
        const arr = root['comments'] as Object[] | undefined;
        if (arr !== undefined) {
          for (let i = 0; i < arr.length; i++) {
            mapped.push(mapV11Comment(site, arr[i] as Record<string, Object>));
          }
        }
      } else {
        return commentsPage(await this.readCachedPage(site, filter, offset, number), false,
          'XML-RPC list path not available for this site type');
      }
      for (let i = 0; i < mapped.length; i++) {
        await wordPressRdbStore.upsertComment(mapped[i]);
      }
      if (offset === 0 && mapped.length === 0) {
        await wordPressRdbStore.clearCommentsForSiteAndStatuses(site.localId, cacheStatusesForFilter(filter));
      }
      let display = mapped;
      if (filter === CommentFilter.UNREPLIED) {
        display = this.unrepliedFilter(mapped, 0);
      }
      return commentsPage(display, mapped.length >= number);
    } catch (error) {
      const cached = await this.readCachedPage(site, filter, offset, number);
      const message = error instanceof WpNetworkError ? decodeWpError(error.message) : String(error);
      return commentsPage(cached, false, message.length > 0 ? message : undefined);
    }
  }

  async fetchRsListPage(site: SiteRecord, filter: CommentFilter, offset: number, search?: string): Promise<CommentsPageResult> {
    const perPage = pageSizeForFilter(filter);
    const page = Math.floor(offset / perPage) + 1;
    const query = stringQuery();
    query.context = 'view';
    query.per_page = String(perPage);
    query.page = String(page);
    query.orderby = 'date_gmt';
    query.order = 'desc';
    const status = wpV2StatusForFilter(filter);
    if (status !== undefined && status !== 'all') {
      query.status = status;
    }
    if (search !== undefined && search.trim().length >= 3) {
      query.search = search.trim();
    }
    try {
      const response = await wpSiteRestClient.getV2(site, 'comments', query);
      const arr = JSON.parse(response.body) as Object[];
      const mapped: CommentRecord[] = [];
      for (let i = 0; i < arr.length; i++) {
        mapped.push(mapV2Comment(site, arr[i] as Record<string, Object>));
      }
      for (let i = 0; i < mapped.length; i++) {
        await wordPressRdbStore.upsertComment(mapped[i]);
      }
      let display = mapped;
      if (filter === CommentFilter.UNREPLIED) {
        display = this.unrepliedFilter(mapped, 0);
      }
      const hasMore = mapped.length >= perPage;
      return commentsPage(display, filter === CommentFilter.UNREPLIED ? false : hasMore);
    } catch (error) {
      const cached = await this.readCachedPage(site, filter, offset, perPage);
      const message = error instanceof WpNetworkError ? error.message : String(error);
      return commentsPage(cached, false, message);
    }
  }

  async fetchCommentDetailV2(site: SiteRecord, commentId: number): Promise<CommentRecord | null> {
    try {
      const viewQuery = stringQuery();
      viewQuery.context = 'view';
      const response = await wpSiteRestClient.getV2(site, `comments/${commentId}`, viewQuery);
      const mapped = mapV2Comment(site, JSON.parse(response.body) as Record<string, Object>);
      await wordPressRdbStore.upsertComment(mapped);
      return mapped;
    } catch (_error) {
      return await wordPressRdbStore.getCommentByRemoteId(site.localId, commentId);
    }
  }

  async fetchCommentEditContext(site: SiteRecord, commentId: number): Promise<CommentRecord | null> {
    try {
      const editQuery = stringQuery();
      editQuery.context = 'edit';
      const response = await wpSiteRestClient.getV2(site, `comments/${commentId}`, editQuery);
      const obj = JSON.parse(response.body) as Record<string, Object>;
      const contentObj = obj['content'] as Record<string, Object> | undefined;
      const raw = contentObj !== undefined ? String(contentObj['raw'] ?? '') : '';
      const mapped = mapV2Comment(site, obj);
      mapped.content = raw.length > 0 ? raw : mapped.content;
      return mapped;
    } catch (_error) {
      return await wordPressRdbStore.getCommentByRemoteId(site.localId, commentId);
    }
  }

  async updateCommentFields(site: SiteRecord, commentId: number, fields: Record<string, string>): Promise<CommentRecord> {
    const response = await wpSiteRestClient.postV2(site, `comments/${commentId}`, fields);
    const mapped = mapV2Comment(site, JSON.parse(response.body) as Record<string, Object>);
    const contentObj = JSON.parse(response.body)['content'] as Record<string, Object> | undefined;
    if (contentObj !== undefined) {
      mapped.content = String(contentObj['raw'] ?? mapped.content);
    }
    await wordPressRdbStore.upsertComment(mapped);
    return mapped;
  }

  async updateStatusV11(site: SiteRecord, comment: CommentRecord, status: string, content?: string): Promise<CommentRecord> {
    const body: CommentStatusBody = {
      status: status,
      date: comment.datePublished,
      content: content !== undefined ? content : comment.content
    };
    const path = `sites/${site.siteId}/comments/${comment.remoteCommentId}/`;
    const response = await wpComRestV11Client.post(path, body);
    const mapped = mapV11Comment(site, JSON.parse(response.body) as Record<string, Object>);
    await wordPressRdbStore.upsertComment(mapped);
    return mapped;
  }

  async updateStatusV2(site: SiteRecord, commentId: number, status: string): Promise<CommentRecord> {
    const statusBody: CommentStatusOnlyBody = { status: status };
    const response = await wpSiteRestClient.postV2(site, `comments/${commentId}`, statusBody);
    const mapped = mapV2Comment(site, JSON.parse(response.body) as Record<string, Object>);
    await wordPressRdbStore.upsertComment(mapped);
    return mapped;
  }

  async deletePermanentV11(site: SiteRecord, commentId: number): Promise<void> {
    const emptyBody: EmptyJsonBody = {};
    await wpComRestV11Client.post(`sites/${site.siteId}/comments/${commentId}/delete/`, emptyBody);
    await wordPressRdbStore.deleteCommentByRemoteId(site.localId, commentId);
  }

  async deletePermanentV2(site: SiteRecord, commentId: number): Promise<void> {
    const forceQuery = stringQuery();
    forceQuery.force = 'true';
    await wpSiteRestClient.deleteV2(site, `comments/${commentId}`, forceQuery);
    await wordPressRdbStore.deleteCommentByRemoteId(site.localId, commentId);
  }

  async replyV11(site: SiteRecord, parent: CommentRecord, content: string): Promise<CommentRecord> {
    const replyBody: CommentReplyBody = { content: content };
    const response = await wpComRestV11Client.post(
      `sites/${site.siteId}/comments/${parent.remoteCommentId}/replies/new/`,
      replyBody
    );
    const mapped = mapV11Comment(site, JSON.parse(response.body) as Record<string, Object>);
    await wordPressRdbStore.upsertComment(mapped);
    return mapped;
  }

  async replyV2(site: SiteRecord, parent: CommentRecord, content: string): Promise<CommentRecord> {
    const replyV2Body: CommentReplyV2Body = {
      post: String(parent.remotePostId),
      parent: String(parent.remoteCommentId),
      content: content
    };
    const response = await wpSiteRestClient.postV2(site, 'comments', replyV2Body);
    const mapped = mapV2Comment(site, JSON.parse(response.body) as Record<string, Object>);
    await wordPressRdbStore.upsertComment(mapped);
    return mapped;
  }

  async toggleLikeV11(site: SiteRecord, comment: CommentRecord, like: boolean): Promise<CommentRecord> {
    const suffix = like ? 'likes/new/' : 'likes/mine/delete/';
    const path = `sites/${site.siteId}/comments/${comment.remoteCommentId}/${suffix}`;
    const emptyBody: EmptyJsonBody = {};
    const response = await wpComRestV11Client.post(path, emptyBody);
    const mapped = mapV11Comment(site, JSON.parse(response.body) as Record<string, Object>);
    await wordPressRdbStore.upsertComment(mapped);
    return mapped;
  }

  canUseWpComLikes(site: SiteRecord): boolean {
    return WpApiRootResolver.resolveClientKind(site) === WpApiClientKind.WPCOM_REST;
  }

  canModerate(site: SiteRecord): boolean {
    const client = wpApiClientRegistry.getClient(site);
    return client.kind === WpApiClientKind.WPCOM_REST || site.apiRestPassword.length > 0;
  }

  async getCommentCached(site: SiteRecord, remoteCommentId: number): Promise<CommentRecord | null> {
    return await wordPressRdbStore.getCommentByRemoteId(site.localId, remoteCommentId);
  }
}

export const commentsRepository: CommentsRepository = new CommentsRepository();