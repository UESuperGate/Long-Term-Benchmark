export interface MediaPreviewArgs {
  threadId: number;
  messageId: number;
  initialMediaUri: string;
  initialAttachmentId?: number;
  showThread: boolean;
  allMediaInRail: boolean;
  isDraft: boolean;
  leftIsRecent: boolean;
  skipSharedElement: boolean;
}

export interface MediaViewerItem {
  attachmentId: number;
  threadId: number;
  messageId: number;
  displayUri: string;
  playbackUri: string;
  contentType: string;
  caption: string;
  formattedDate: string;
  title: string;
  subtitle: string;
  isVideo: boolean;
  isVideoGif: boolean;
  needsTransfer: boolean;
}

export function parseAttachmentIdFromUri(uri: string): number | undefined {
  const match = uri.match(/(?:attachment|part)\/(\d+)/i);
  if (match !== null && match.length > 1) {
    const parsed = Number.parseInt(match[1], 10);
    if (!Number.isNaN(parsed)) {
      return parsed;
    }
  }
  const trailing = uri.match(/(\d+)\s*$/);
  if (trailing !== null && trailing.length > 1) {
    const parsed = Number.parseInt(trailing[1], 10);
    if (!Number.isNaN(parsed)) {
      return parsed;
    }
  }
  return undefined;
}