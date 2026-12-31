import { NotificationRow } from '../viewmodel/NotificationsListPageViewModel';

export class NotificationsNoteParser {
  static prepareRawForStorage(noteId: string, noteSrc: string): string {
    if (noteSrc.includes('"type":"rewind_download_ready"')) {
      return noteSrc.replace(/"type"\s*:\s*"stat"/gi, '"type":"rewind_download_ready"');
    }
    return noteSrc;
  }

  static parseRow(noteId: string, rawJson: string): NotificationRow | null {
    try {
      const root = JSON.parse(rawJson) as Record<string, Object>;
      const type = String(root['type'] ?? '');
      const unread = root['unread'] === 1 || root['unread'] === true;
      const subject = NotificationsNoteParser.extractText(root['subject']);
      const detail = NotificationsNoteParser.extractText(root['body']);
      const avatar = NotificationsNoteParser.extractAvatar(root);
      const meta = root['meta'] as Record<string, Object> | undefined;
      const canLike = type.toLowerCase() === 'like' || type.toLowerCase() === 'comment_like';
      const liked = meta !== undefined && (meta['ids'] as Record<string, Object> | undefined)?.['liked'] === true;
      return {
        id: noteId.length > 0 ? noteId : String(root['id'] ?? ''),
        type,
        unread,
        subject,
        detail,
        avatar,
        canLike,
        liked: liked === true
      };
    } catch (_error) {
      return null;
    }
  }

  private static extractText(value: Object | undefined): string {
    if (value === undefined) {
      return '';
    }
    if (typeof value === 'string') {
      return value;
    }
    const block = value as Record<string, Object>;
    if (block['text'] !== undefined) {
      return String(block['text']);
    }
    if (block['html'] !== undefined) {
      return NotificationsNoteParser.stripHtml(String(block['html']));
    }
    return '';
  }

  private static extractAvatar(root: Record<string, Object>): string {
    const meta = root['meta'] as Record<string, Object> | undefined;
    if (meta === undefined) {
      return '';
    }
    const ids = meta['ids'] as Record<string, Object> | undefined;
    if (ids !== undefined && ids['icon'] !== undefined) {
      return String(ids['icon']);
    }
  const author = meta['author'] as Record<string, Object> | undefined;
    if (author !== undefined && author['avatar_URL'] !== undefined) {
      return String(author['avatar_URL']);
    }
    return '';
  }

  private static stripHtml(source: string): string {
    return source.replace(/<[^>]+>/g, '').trim();
  }

  static setUnreadInRaw(rawJson: string, unread: boolean): string {
    try {
      const root = JSON.parse(rawJson) as Record<string, Object>;
      root['unread'] = unread ? 1 : 0;
      return JSON.stringify(root);
    } catch (_error) {
      return rawJson;
    }
  }

  static setLikedInRaw(rawJson: string, liked: boolean): string {
    try {
      const root = JSON.parse(rawJson) as Record<string, Object>;
      let meta = root['meta'] as Record<string, Object> | undefined;
      if (meta === undefined) {
        meta = {};
        root['meta'] = meta;
      }
      let ids = meta['ids'] as Record<string, Object> | undefined;
      if (ids === undefined) {
        ids = {};
        meta['ids'] = ids;
      }
      ids['liked'] = liked;
      return JSON.stringify(root);
    } catch (_error) {
      return rawJson;
    }
  }

  static noteTimestamp(rawJson: string): number {
    try {
      const root = JSON.parse(rawJson) as Record<string, Object>;
      const ts = root['timestamp'];
      if (typeof ts === 'number') {
        return ts;
      }
      return parseInt(String(ts ?? '0'), 10);
    } catch (_error) {
      return 0;
    }
  }

  static noteType(rawJson: string): string {
    try {
      const root = JSON.parse(rawJson) as Record<string, Object>;
      return String(root['type'] ?? '');
    } catch (_error) {
      return '';
    }
  }
}