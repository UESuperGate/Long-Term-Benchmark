/** Shared NavPathStack param shapes for ArkTS-typed navigation. */

export interface WebViewRouteParams {
  url_to_load: string;
}

export interface UrlRouteParams {
  url: string;
}

export interface MediaLocalIdRouteParams {
  media_local_id: number;
}

export interface MediaPreviewRouteParams {
  content_uri: string;
  media_id?: number;
  local_media_id?: number;
  title?: string;
}

export interface MediaSettingsPreviewRouteParams {
  content_uri: string;
  media_id: number;
  local_media_id: number;
  id_list: string[];
  preview_type: string;
  title: string;
  video_thumb: string;
}

export interface MediaPickerResultParams {
  result_ok: boolean;
  result_ids: number[];
}

export interface MediaPickerPopResult {
  result_ok: boolean;
  result_ids?: number[];
}

export interface MediaPickerSourceParams {
  source: string;
}

export interface PostBlogRouteParams {
  postId: string;
  blogId: string;
}

export interface ReaderPostListRouteParams {
  post_list_type: string;
  blog_id: string;
}

export interface NotificationsDetailRouteParams {
  noteId: string;
  filter: string;
}

export interface ActivityIdRouteParams {
  activityId: string;
}

export interface PluginListRouteParams {
  list_type: string | number;
}

export interface PluginDetailRouteParams {
  slug: string;
  plugin_name: string;
}

export interface ReaderBlogIdRouteParams {
  blog_id: number;
}

export interface UnifiedCommentsEditRouteParams {
  blog_id: number;
  post_id: number;
  comment_id: number;
}

export interface EmptyRouteParams {
}

export interface UsernameChangerRouteParams {
  username: string;
}

export interface CategoryDetailRouteParams {
  categoryDetailId: number | null;
  siteId: number;
}

export interface ApplicationPasswordDetailRouteParams {
  uuid: string;
}

export interface UnifiedCommentsEditSiteRouteParams {
  siteId: number;
  commentId: number;
}

export interface ReaderCommentListRouteParams {
  siteId: number;
  postId: number;
  commentId: number;
}

export interface ReaderPagerIdsRouteParams {
  siteId: number;
  postId: number;
}

export interface ReaderSiteListRouteParams {
  siteId: number;
}

export interface LoginShellRouteParams {
  requested: string;
  loginFlow: string;
}

export interface ScanHistoryDetailRouteParams {
  threatId: string;
}

export interface BloggingPromptsRouteParams {
  siteId: number;
}

export interface NewDomainSearchRouteParams {
  query: string;
}

export interface StatsViewAllRouteParams {
  stat: string;
  period: string;
}

export interface UnifiedSupportRouteParams {
  origin: string;
}

export interface ShareIntentRouteParams {
  action: string;
  type: string;
  uris: string;
}

export interface PendingDraftRouteParams {
  siteId: number;
  postId: number;
}

export interface PrepublishingHomeRouteParams {
  siteId: number;
  postId: number;
}

export interface PrepublishingAddCategoryRouteParams {
  siteId: number;
  parentId: number;
}

export interface PostRsListRouteParams {
  siteId: number;
  status: string;
}

export interface TermSelectionRouteParams {
  siteId: number;
  taxonomy: string;
}

export interface SubscribersDetailRouteParams {
  subscriptionId: number;
  userId: number;
}

export interface JetpackRemoteInstallRouteParams {
  siteUrl: string;
}

export interface HelpPageRouteParams {
  origin: string;
  siteUrl: string;
}

export interface JetpackConnectionWebViewRouteParams {
  siteUrl: string;
  tracking_source: string;
  USE_GLOBAL_WPCOM_USER: boolean;
}

export interface SubscribersListNavParams {
  userId: number;
}

export interface UnifiedCommentNavParams {
  commentId: number;
  postId?: number;
  status: string;
}

export interface ThreatDetailsRouteParams {
  threatId: string;
  siteId: number;
}

export interface EditPostBloggingPromptRouteParams {
  bloggingPromptId: number;
  entryPoint: string;
}

export interface MediaPickerFeaturedRouteParams {
  postId: number;
  featuredImageMode: boolean;
}

export interface PostEditorSiteRouteParams {
  siteLocalId: number;
}

export interface UnifiedSupportDetailRouteParams {
  id: number;
  status: string;
  isBot: boolean;
}

export interface NewDomainPurchaseRouteParams {
  domainName: string;
  suggestionId: string;
}

export interface PurchaseDomainRouteParams {
  picked_product_id: number;
  picked_domain_key: string;
  picked_domain_privacy: boolean;
}

export interface CropPageRouteParams {
  inputFilePath: string;
  outputFileExtension: string;
  shouldReturnToPreviewScreen: boolean;
}

export interface CropPagePopResult {
  outputFilePath: string;
}

export interface GutenbergKitPushRouteParams {
  postId: number;
  isPage: boolean;
  openedFromPush: boolean;
}

export interface ShareIntentEditorRouteParams {
  siteId: number;
  action: string;
  mimeType: string;
  text: string;
  subject: string;
  mediaUris: string[];
  browserType: string;
}

export interface ShareChooserSiteRow {
  localId: number;
  name: string;
  domain: string;
  iconUrl: string;
}

export interface SubscribersPlanRouteParams {
  planIndex: number;
}

export function loginShellJetpackStatsParams(): LoginShellRouteParams {
  const params: LoginShellRouteParams = {
    requested: 'LoginPrologueRevampedPage',
    loginFlow: 'JETPACK_STATS'
  };
  return params;
}