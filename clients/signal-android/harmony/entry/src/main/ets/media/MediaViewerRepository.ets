import { AppDependencies } from '../account/AppDependencies';
import { MessageSender } from '../messaging/MessageSender';
import { SignalDatabase } from '../persistence/SignalDatabase';
import type { GalleryMediaRow } from '../persistence/SignalDatabaseTables';
import { SignalStore } from '../preferences/SignalStore';
import { AttachmentSaver } from './AttachmentSaver';
import { AttachmentDownloadScheduler } from './AttachmentDownloadScheduler';
import { MediaPreviewArgs, MediaViewerItem, parseAttachmentIdFromUri } from './MediaViewerTypes';

const PAGE_SIZE = 25;

export class MediaViewerRepository {
  static parseArgs(args: MediaPreviewArgs | undefined): MediaPreviewArgs | undefined {
    if (args === undefined) {
      return undefined;
    }
    const attachmentId = args.initialAttachmentId ?? parseAttachmentIdFromUri(args.initialMediaUri);
    if (attachmentId === undefined) {
      return undefined;
    }
    return { ...args, initialAttachmentId: attachmentId };
  }

  static mapRow(row: GalleryMediaRow, title: string, subtitle: string): MediaViewerItem {
    return {
      attachmentId: row.attachmentId,
      threadId: row.threadId,
      messageId: row.messageId,
      displayUri: row.displayUri,
      playbackUri: row.playbackUri.length > 0 ? row.playbackUri : row.displayUri,
      contentType: row.contentType,
      caption: row.caption,
      formattedDate: MediaViewerRepository.formatDate(row.dateSent),
      title,
      subtitle,
      isVideo: row.isVideo,
      isVideoGif: row.isVideoGif,
      needsTransfer: !row.transferComplete,
    };
  }

  static formatDate(ms: number): string {
    if (ms <= 0) {
      return '';
    }
    const date = new Date(ms);
    return `${date.toLocaleDateString()} ${date.toLocaleTimeString()}`;
  }

  static async loadInitialGallery(args: MediaPreviewArgs): Promise<{
    items: MediaViewerItem[];
    initialIndex: number;
    total: number;
  } | 'unavailable'> {
    const db = SignalDatabase.get();
    const anchorId = args.initialAttachmentId ?? parseAttachmentIdFromUri(args.initialMediaUri);
    if (anchorId === undefined) {
      return 'unavailable';
    }
    const position = await db.media.getViewableGalleryMediaPositionAndCount(args.threadId, anchorId);
    let total = position?.count ?? 0;
    let initialIndex = position?.position ?? 0;
    if (position === undefined) {
      const first = await db.attachments.getAttachment(anchorId);
      if (first === undefined) {
        return 'unavailable';
      }
      const singleItem = MediaViewerRepository.mapRow({
        attachmentId: anchorId,
        threadId: args.threadId,
        messageId: args.messageId,
        dateSent: Date.now(),
        contentType: `${first.content_type ?? 'image/jpeg'}`,
        displayUri: `${first.data_uri ?? args.initialMediaUri}`,
        playbackUri: `${first.data_uri ?? args.initialMediaUri}`,
        caption: `${first.caption ?? ''}`,
        transferComplete: true,
        isVideo: `${first.content_type ?? ''}`.startsWith('video/'),
        isVideoGif: false,
      }, '', '');
      return { items: [singleItem], initialIndex: 0, total: 1 };
    }
    const pageStart = Math.max(0, initialIndex - 1);
    const rows = await db.media.getViewableGalleryMediaForThread(args.threadId, PAGE_SIZE, pageStart);
    const items = rows.map((row) => MediaViewerRepository.mapRow(row, '', ''));
    if (args.leftIsRecent === false) {
      items.reverse();
      initialIndex = total - 1 - initialIndex;
    }
    return { items, initialIndex: initialIndex - pageStart, total };
  }

  static async loadPage(threadId: number, offset: number, leftIsRecent: boolean): Promise<MediaViewerItem[]> {
    const rows = await SignalDatabase.get().media.getViewableGalleryMediaForThread(threadId, PAGE_SIZE, offset);
    const items = rows.map((row) => MediaViewerRepository.mapRow(row, '', ''));
    return leftIsRecent ? items : items.reverse();
  }

  static registerAttachmentObserver(onInvalidate: () => void): () => void {
    const observer = AppDependencies.getDatabaseObserver();
    let timer: number | undefined = undefined;
    const debounced = (): void => {
      if (timer !== undefined) {
        clearTimeout(timer);
      }
      timer = setTimeout(() => {
        onInvalidate();
      }, 250) as number;
    };
    observer.addAttachmentListener(debounced);
    return () => observer.removeAttachmentListener(debounced);
  }

  static async queueDownloadForItem(item: MediaViewerItem): Promise<void> {
    if (item.needsTransfer) {
      await AttachmentDownloadScheduler.downloadIfNeeded(item.attachmentId);
    }
  }

  static shouldShowOffloadedSaveDialog(): boolean {
    return SignalStore.get().backup.optimizeStorage;
  }

  static async saveCurrent(item: MediaViewerItem, conversationLabel: string): Promise<'ok' | 'offloaded' | 'cancelled'> {
    if (MediaViewerRepository.shouldShowOffloadedSaveDialog() && item.displayUri.length === 0) {
      return 'offloaded';
    }
    return new Promise((resolve) => {
      void AttachmentSaver.saveToDevice({ attachmentId: item.attachmentId, conversationLabel }, (accepted) => {
        resolve(accepted ? 'ok' : 'cancelled');
      });
    });
  }

  static async deleteForMe(attachmentId: number): Promise<void> {
    await SignalDatabase.get().attachments.deleteAttachment(attachmentId);
  }

  static async deleteForEveryone(messageId: number): Promise<void> {
    await MessageSender.sendRemoteDelete(messageId);
  }
}