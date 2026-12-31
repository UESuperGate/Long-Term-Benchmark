import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { notificationsRepository } from './NotificationsRepository';
import { NotificationsNoteParser } from './NotificationsNoteParser';
import { NotificationDetailItem } from '../viewmodel/NotificationsDetailPageViewModel';
import { EngagedLikedItem, EngagedPerson } from '../components/NotificationsDetailPage/EngagedPeopleContent';
import { NotificationSummaryRow } from '../../persistence/WordPressRdbStore';

interface CommentReplyContentBody {
  content: string;
}

interface CommentModerateStatusBody {
  status: string;
}

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

export class NotificationsDetailRepository {
  async loadItems(filter: string, selectedNoteId: string): Promise<NotificationDetailItem[]> {
    const records = await wordPressRdbStore.getLatestNotifications(200);
    const items: NotificationDetailItem[] = [];
    for (let i = 0; i < records.length; i++) {
      const summary: NotificationSummaryRow = records[i];
      const noteId = summary.noteId;
      const raw = summary.raw;
      const row = NotificationsNoteParser.parseRow(noteId, raw);
      if (row === null) {
        continue;
      }
      if (!NotificationsDetailRepository.matchesFilter(filter, row)) {
        continue;
      }
      items.push(NotificationsDetailRepository.toDetailItem(noteId, raw, row));
    }
    return items;
  }

  private static matchesFilter(filter: string, row: import('../viewmodel/NotificationsListPageViewModel').NotificationRow): boolean {
    if (filter === 'ALL' || filter.length === 0) {
      return true;
    }
    if (filter === 'UNREAD') {
      return row.unread;
    }
    return row.type.toUpperCase() === filter;
  }

  private static toDetailItem(noteId: string, raw: string, row: import('../viewmodel/NotificationsListPageViewModel').NotificationRow): NotificationDetailItem {
    const root = JSON.parse(raw) as Record<string, Object>;
    const type = row.type.toLowerCase();
    const meta = root['meta'] as Record<string, Object> | undefined;
    const ids = meta?.['ids'] as Record<string, Object> | undefined;
    if (type === 'comment' || type === 'comment_like') {
      return {
        id: noteId,
        title: row.subject,
        kind: 'comment',
        author: String((meta?.['author'] as Record<string, Object> | undefined)?.['name'] ?? row.subject),
        postTitle: String(ids?.['post_title'] ?? ''),
        date: new Date(NotificationsNoteParser.noteTimestamp(raw) * 1000).toLocaleString(),
        status: row.unread ? 'unread' : 'read',
        content: row.detail,
        avatar: row.avatar,
        commentSiteId: Number(ids?.['site'] ?? 0),
        commentId: Number(ids?.['comment'] ?? 0)
      } as NotificationDetailItem;
    }
    if (type === 'like') {
      return {
        id: noteId,
        title: row.subject,
        kind: 'engagement',
        author: '',
        postTitle: '',
        date: '',
        status: '',
        content: row.detail,
        avatar: row.avatar,
        engagedHeader: NotificationsDetailRepository.buildEngagedHeader(ids, row),
        engagedPeople: [],
        engagedLoading: true,
        engagedHasMore: false
      };
    }
    return {
      id: noteId,
      title: row.subject,
      kind: 'blocks',
      author: '',
      postTitle: '',
      date: '',
      status: '',
      content: row.detail,
      avatar: row.avatar,
      blocksHtml: row.detail
    } as NotificationDetailItem;
  }

  private static buildEngagedHeader(ids: Record<string, Object> | undefined,
    row: import('../viewmodel/NotificationsListPageViewModel').NotificationRow): EngagedLikedItem {
    return {
      author: row.subject,
      snippet: row.detail,
      avatarUrl: row.avatar,
      siteId: Number(ids?.['site'] ?? 0),
      siteUrl: String(ids?.['site_url'] ?? ''),
      itemId: Number(ids?.['post'] ?? 0),
      commentPostId: Number(ids?.['post'] ?? 0),
      authorSiteId: Number(ids?.['author_site'] ?? 0),
      authorSiteUrl: String(ids?.['author_site_url'] ?? '')
    };
  }

  async refreshSingleNote(noteId: string): Promise<boolean> {
    const rows = await notificationsRepository.refreshFromRemote();
    return rows.find((row) => row.id === noteId) !== undefined;
  }

  async markReadAndSeen(noteId: string): Promise<void> {
    const raw = await wordPressRdbStore.getNotificationRaw(noteId);
    await notificationsRepository.markNoteRead(noteId);
    if (raw.length > 0) {
      await notificationsRepository.markSeen(NotificationsNoteParser.noteTimestamp(raw));
    }
  }

  async loadEngagement(noteId: string, page: number = 1): Promise<EngagedPerson[]> {
    const raw = await wordPressRdbStore.getNotificationRaw(noteId);
    if (raw.length === 0) {
      return [];
    }
    const root = JSON.parse(raw) as Record<string, Object>;
    const meta = root['meta'] as Record<string, Object> | undefined;
    const ids = meta?.['ids'] as Record<string, Object> | undefined;
    const siteId = String(ids?.['site'] ?? '');
    const postId = String(ids?.['post'] ?? '');
    if (siteId.length === 0 || postId.length === 0) {
      return [];
    }
    const likesQuery = stringQuery();
    likesQuery.number = '20';
    likesQuery.page = String(page);
    const response = await wpComRestClient.getV11(`sites/${siteId}/posts/${postId}/likes/`, likesQuery);
    const payload = JSON.parse(response.body) as Record<string, Object>;
    const likes = payload['likes'] as Array<Record<string, Object>> | undefined;
    if (likes === undefined) {
      return [];
    }
    const people: EngagedPerson[] = [];
    for (let i = 0; i < likes.length; i++) {
      const like = likes[i];
      const person: EngagedPerson = {
        id: String(like['ID'] ?? like['id'] ?? i),
        name: String(like['display_name'] ?? like['name'] ?? ''),
        login: String(like['login'] ?? ''),
        avatarUrl: String(like['avatar_URL'] ?? ''),
        bio: String(like['bio'] ?? ''),
        siteId: Number(like['site_ID'] ?? 0),
        siteTitle: String(like['site_name'] ?? ''),
        siteUrl: String(like['URL'] ?? ''),
        blavatarUrl: String(like['site_icon'] ?? '')
      };
      people.push(person);
    }
    return people;
  }

  async replyToComment(siteId: number, commentId: number, content: string): Promise<boolean> {
    try {
      const body: CommentReplyContentBody = { content };
      await wpComRestClient.postV11(`sites/${siteId}/comments/${commentId}/replies/new/`, body);
      return true;
    } catch (_error) {
      return false;
    }
  }

  async moderateComment(siteId: number, commentId: number, status: string): Promise<boolean> {
    try {
      const body: CommentModerateStatusBody = { status };
      await wpComRestClient.postV11(`sites/${siteId}/comments/${commentId}/`, body);
      return true;
    } catch (_error) {
      return false;
    }
  }

  async likeComment(siteId: number, commentId: number, liked: boolean): Promise<boolean> {
    try {
      const path = liked ?
        `sites/${siteId}/comments/${commentId}/likes/new/` :
        `sites/${siteId}/comments/${commentId}/likes/mine/delete/`;
      await wpComRestClient.postV11(path, '');
      return true;
    } catch (_error) {
      return false;
    }
  }
}

export const notificationsDetailRepository: NotificationsDetailRepository = new NotificationsDetailRepository();