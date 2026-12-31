export enum StoryAttachmentTransferState {
  PENDING = 0,
  STARTED = 1,
  DONE = 2,
  FAILED = 3,
}

export interface StoryPostRecord {
  messageId: number;
  recipientId: string;
  body: string;
  isVideo: boolean;
  durationMs: number;
  transferState: StoryAttachmentTransferState;
  outgoing: boolean;
  viewed: boolean;
}

export interface StoryRecipientLane {
  recipientId: string;
  displayName: string;
  posts: StoryPostRecord[];
}

export enum StoryReplyState {
  SELF = 'SELF',
  GROUP = 'GROUP',
  DIRECT = 'DIRECT',
  OUTGOING = 'OUTGOING',
  NONE = 'NONE',
}