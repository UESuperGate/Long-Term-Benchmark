export interface StoryThumbnailParams {
  textBody?: string;
  mediaUri?: string;
  blurHash?: string;
}

export interface StoryViewerArgs {
  recipientId: string;
  isInHiddenStoryMode?: boolean;
  storyId?: number;
  thumbnail?: StoryThumbnailParams;
  recipientIds?: string[];
  isFromNotification?: boolean;
  groupReplyStartPosition?: number;
  isFromInfoContextMenuAction?: boolean;
  isFromQuote?: boolean;
  isFromMyStories?: boolean;
  isJumpToUnviewed?: boolean;
  isFromArchive?: boolean;
}

export function parseStoryViewerArgs(param: object | undefined): StoryViewerArgs | undefined {
  if (param === undefined || param === null) {
    return undefined;
  }
  const raw = param as Record<string, object | string | number | boolean | string[] | undefined>;
  const recipientId = `${raw.recipientId ?? ''}`;
  if (recipientId.length === 0) {
    return undefined;
  }
  return {
    recipientId,
    isInHiddenStoryMode: raw.isInHiddenStoryMode === true,
    storyId: typeof raw.storyId === 'number' ? raw.storyId : -1,
    recipientIds: Array.isArray(raw.recipientIds) ? raw.recipientIds.map((id) => `${id}`) : undefined,
    isFromNotification: raw.isFromNotification === true,
    isFromQuote: raw.isFromQuote === true,
    isFromMyStories: raw.isFromMyStories === true,
    isJumpToUnviewed: raw.isJumpToUnviewed === true,
    isFromArchive: raw.isFromArchive === true,
  };
}