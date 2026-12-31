export enum PostResolutionType {
  SYNC_CONFLICT = 'SYNC_CONFLICT',
  AUTOSAVE_REVISION_CONFLICT = 'AUTOSAVE_REVISION_CONFLICT'
}

export enum ContentItemType {
  LOCAL_DEVICE = 'LOCAL_DEVICE',
  OTHER_DEVICE = 'OTHER_DEVICE'
}

export enum PostResolutionConfirmationType {
  CONFIRM_LOCAL = 'CONFIRM_LOCAL',
  CONFIRM_OTHER = 'CONFIRM_OTHER'
}

export class PostResolutionPostInput {
  isPage: boolean = false;
  dateLocallyChanged: string = '';
  lastModified: string = '';
  remoteLastModified: string = '';
  autoSaveModified: string = '';
}

export class PostResolutionConfirmationPayload {
  resolutionType: PostResolutionType = PostResolutionType.SYNC_CONFLICT;
  confirmationType: PostResolutionConfirmationType = PostResolutionConfirmationType.CONFIRM_LOCAL;

  constructor(resolutionType: PostResolutionType, confirmationType: PostResolutionConfirmationType) {
    this.resolutionType = resolutionType;
    this.confirmationType = confirmationType;
  }
}

export class PostResolutionContentItemModel {
  id: ContentItemType = ContentItemType.LOCAL_DEVICE;
  iconRes: Resource = $r('app.media.ic_pages_white_24dp');
  headerRes: Resource = $r('app.string.dialog_post_conflict_current_device');
  dateLine: string = '';
  isSelected: boolean = false;

  constructor(
    id: ContentItemType,
    headerRes: Resource,
    dateLine: string,
    isSelected: boolean
  ) {
    this.id = id;
    this.headerRes = headerRes;
    this.dateLine = dateLine;
    this.isSelected = isSelected;
  }

  copyWithSelected(isSelected: boolean): PostResolutionContentItemModel {
    const next = new PostResolutionContentItemModel(this.id, this.headerRes, this.dateLine, isSelected);
    return next;
  }
}

export class PostResolutionOverlayUiState {
  titleRes: Resource = $r('app.string.dialog_post_conflict_title');
  bodyRes: Resource = $r('app.string.dialog_post_conflict_body');
  actionEnabled: boolean = false;
  content: PostResolutionContentItemModel[] = [];
  selectedContentItem: PostResolutionContentItemModel | null = null;

  constructor(
    titleRes: Resource,
    bodyRes: Resource,
    content: PostResolutionContentItemModel[],
    actionEnabled: boolean = false
  ) {
    this.titleRes = titleRes;
    this.bodyRes = bodyRes;
    this.content = content;
    this.actionEnabled = actionEnabled;
  }
}

export function contentItemTypeToConfirmation(type: ContentItemType): PostResolutionConfirmationType {
  if (type === ContentItemType.LOCAL_DEVICE) {
    return PostResolutionConfirmationType.CONFIRM_LOCAL;
  }
  return PostResolutionConfirmationType.CONFIRM_OTHER;
}

export function formatPostResolutionDateTime(isoMillisString: string): string {
  if (isoMillisString.length === 0) {
    return '';
  }
  const parsed = Date.parse(isoMillisString);
  if (Number.isNaN(parsed)) {
    return isoMillisString;
  }
  const date = new Date(parsed);
  const formatter = new Intl.DateTimeFormat(undefined, {
    weekday: 'short',
    year: 'numeric',
    month: 'short',
    day: 'numeric',
    hour: 'numeric',
    minute: '2-digit'
  });
  return formatter.format(date);
}

export function pickLocalModifiedIso(post: PostResolutionPostInput): string {
  if (post.dateLocallyChanged.length > 0) {
    return post.dateLocallyChanged;
  }
  return post.lastModified;
}