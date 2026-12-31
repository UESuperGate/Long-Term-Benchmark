// PrepublishingHomeItemUiState.kt, PrepublishingHomeViewModel.kt, FeaturedImageHelper.kt

export type PublishPost = boolean;

export enum PrepublishingNavScreen {
  PUBLISH = 'PrepublishingPublishSettingsPage',
  TAGS = 'PrepublishingTagsPage',
  CATEGORIES = 'PrepublishingCategoriesPage',
  SOCIAL = 'PrepublishingSocialPage'
}

export enum FeaturedImageVisualState {
  IMAGE_EMPTY = 0,
  REMOTE_IMAGE_LOADING = 1,
  REMOTE_IMAGE_SET = 2,
  IMAGE_UPLOAD_IN_PROGRESS = 3,
  IMAGE_UPLOAD_FAILED = 4
}

export enum PrimaryFooterButtonKind {
  PUBLISH = 0,
  SCHEDULE = 1,
  UPDATE = 2,
  SUBMIT_FOR_REVIEW = 3,
  SAVE = 4
}

export enum PrepublishingHomeRowKind {
  HEADER = 0,
  HOME_ACTION = 1,
  FEATURED_IMAGE = 2,
  SOCIAL = 3
}

export enum JetpackSocialCardKind {
  HIDDEN = 0,
  LOADING = 1,
  LOADED = 2,
  NO_CONNECTIONS = 3
}

export interface PrepublishingHomePageParams {
  siteId?: number;
  siteName?: string;
  siteIconUrl?: string;
  postId?: number;
  isPage?: boolean;
  isPrivatePost?: boolean;
  tagsText?: string;
  categoriesText?: string;
  publishDateLabel?: string;
  featuredImageState?: FeaturedImageVisualState;
  featuredImageUri?: string;
  featuredImageEditingSupported?: boolean;
  footerButtonKind?: PrimaryFooterButtonKind;
  jetpackSocialKind?: JetpackSocialCardKind;
}

export interface PrepublishingHomeHeaderModel {
  rowKind: PrepublishingHomeRowKind;
  rowId: string;
  siteName: string;
  siteIconUrl: string;
}

export interface PrepublishingHomeActionModel {
  rowKind: PrepublishingHomeRowKind;
  rowId: string;
  actionTitle: Resource;
  actionResult: ResourceStr;
  actionTypeEnabledColor: boolean;
  actionResultEnabledColor: boolean;
  clickable: boolean;
  navScreen: PrepublishingNavScreen;
}

export interface PrepublishingFeaturedImageModel {
  rowKind: PrepublishingHomeRowKind;
  rowId: string;
  visualState: FeaturedImageVisualState;
  mediaUri: string;
}

export interface PrepublishingSocialLoadedModel {
  title: string;
  description: string;
  isLowOnShares: boolean;
  iconCount: number;
}

export interface PrepublishingSocialModel {
  rowKind: PrepublishingHomeRowKind;
  rowId: string;
  cardKind: JetpackSocialCardKind;
  loaded?: PrepublishingSocialLoadedModel;
  showBottomDivider: boolean;
}

export type PrepublishingHomeListRow =
  PrepublishingHomeHeaderModel |
  PrepublishingHomeActionModel |
  PrepublishingFeaturedImageModel |
  PrepublishingSocialModel;

export interface PrepublishingFooterButtonModel {
  label: Resource;
  publishPost: PublishPost;
}