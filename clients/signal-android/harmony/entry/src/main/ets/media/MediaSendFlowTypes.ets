export enum MediaSendMode {
  SINGLE_RECIPIENT = 0,
  MULTI_RECIPIENT = 1,
  CHOOSE_AFTER_MEDIA = 2,
}

export enum MediaSendRoute {
  GALLERY = 0,
  CAPTURE = 1,
  EDIT = 2,
  RECIPIENTS = 3,
}

export interface MediaSendArgs {
  isCameraFirst?: boolean;
  isStory?: boolean;
  isForQuickRestore?: boolean;
  asTextStory?: boolean;
  mode?: MediaSendMode;
  maxSelection?: number;
  initialMediaCount?: number;
}