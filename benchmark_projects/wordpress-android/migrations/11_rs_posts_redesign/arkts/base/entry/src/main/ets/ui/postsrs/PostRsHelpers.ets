/*
 * ArkTS port of ui/postsrs/{PostRsListEvent,PostRsDateFormatter,PostRsErrorUtils,PostRsToFluxCMapper,PostRsFluxCBridge}.kt (27.0).
 */
import {
  AnyPostWithEditContext, Cancellable, NetworkUtilsWrapper, NoopCancellable, PostEndpointType, PostModel,
  PostSqlUtils, PostStore, RequestExecutionErrorReason, RsApiException, RsPostStatus, SiteModel, WpErrorCode,
  WpRequestResult, WpServiceProvider
} from '../../sdk/Sdk';

export class PostRsListEvent {
  kind: string;
  site: SiteModel | null;
  post: PostModel | null;
  postId: number;
  blogId: number;
  url: string;
  title: string;
  messageKey: string;

  constructor(
    kind: string,
    site: SiteModel | null = null,
    post: PostModel | null = null,
    postId: number = 0,
    blogId: number = 0,
    url: string = '',
    title: string = '',
    messageKey: string = ''
  ) {
    this.kind = kind;
    this.site = site;
    this.post = post;
    this.postId = postId;
    this.blogId = blogId;
    this.url = url;
    this.title = title;
    this.messageKey = messageKey;
  }
}

export class PostRsDateFormatter {
  static readonly SECONDS_PER_WEEK: number = 3600 * 24 * 7;

  static format(dateGmtMs: number, status: RsPostStatus | null, nowMs: number): string {
    const isScheduled = status !== null && status.value === RsPostStatus.FUTURE.value;
    const secondsSince = Math.trunc((nowMs - dateGmtMs) / 1000);
    const useRelative = !isScheduled && Math.abs(secondsSince) < PostRsDateFormatter.SECONDS_PER_WEEK;
    if (useRelative) {
      const minutes = Math.trunc(Math.abs(secondsSince) / 60);
      return `${minutes}m`;
    }
    if (isScheduled) {
      return `scheduled:${dateGmtMs}`;
    }
    return `date:${dateGmtMs}`;
  }
}

export class PostRsErrorUtils {
  static isAuthError(e: RsApiException | null): boolean {
    if (e === null) {
      return false;
    }
    const reason = e.reason;
    const code = e.errorCode !== null ? e.errorCode.code : null;
    return reason === RequestExecutionErrorReason.HttpAuthenticationRejectedError ||
      reason === RequestExecutionErrorReason.HttpAuthenticationRequiredError ||
      code === WpErrorCode.Unauthorized ||
      code === WpErrorCode.ApplicationPasswordNotFound ||
      code === WpErrorCode.NoAuthenticatedAppPassword;
  }

  static friendlyErrorMessage(
    e: RsApiException | null,
    defaultKey: string | null,
    networkUtilsWrapper: NetworkUtilsWrapper
  ): string {
    const reason = e !== null ? e.reason : null;
    if (reason === RequestExecutionErrorReason.DeviceIsOfflineError || !networkUtilsWrapper.isNetworkAvailable()) {
      return 'error_generic_network';
    }
    if (PostRsErrorUtils.isAuthError(e)) {
      return 'post_rs_error_auth';
    }
    if (defaultKey !== null) {
      return defaultKey;
    }
    return 'request_failed_message';
  }
}

export function toRsException<T>(res: WpRequestResult<T>): RsApiException {
  return new RsApiException(res.reason, res.errorCode, res.statusCode, res.errorMessage);
}

export class PostRsToFluxCMapper {
  static map(post: AnyPostWithEditContext, site: SiteModel): PostModel {
    const model = new PostModel();
    model.localSiteId = site.id;
    model.remotePostId = post.id;
    model.title = post.titleRaw !== null && post.titleRaw.trim().length > 0
      ? post.titleRaw
      : (post.titleRendered !== null ? post.titleRendered : '');
    model.content = post.excerptRaw !== null && post.excerptRaw.trim().length > 0
      ? post.excerptRaw
      : (post.excerptRendered !== null ? post.excerptRendered : '');
    model.status = post.status.value;
    model.isPage = false;
    model.remoteLastModified = post.modifiedGmt;
    return model;
  }
}

export type BridgeCallback = (post: PostModel | null, error: RsApiException | null) => void;

export class PostRsFluxCBridge {
  private serviceProvider: WpServiceProvider;
  private postStore: PostStore;
  private postSqlUtils: PostSqlUtils;

  constructor(serviceProvider: WpServiceProvider, postStore: PostStore, postSqlUtils: PostSqlUtils) {
    this.serviceProvider = serviceProvider;
    this.postStore = postStore;
    this.postSqlUtils = postSqlUtils;
  }

  fetchAndBridge(remotePostId: number, site: SiteModel, lastModified: string | null, callback: BridgeCallback): Cancellable {
    const cached = this.postStore.getPostByRemotePostId(remotePostId, site);
    if (cached !== null) {
      const fresh = lastModified === null || lastModified === cached.remoteLastModified;
      if (!cached.isPage && (fresh || cached.isLocallyChanged)) {
        callback(cached, null);
        return new NoopCancellable();
      }
    }
    return this.serviceProvider.getService(site).posts().retrieveWithEditContext(PostEndpointType.POSTS, remotePostId,
      (res: WpRequestResult<AnyPostWithEditContext>) => {
        if (res.isSuccess && res.data !== null) {
          const model = PostRsToFluxCMapper.map(res.data, site);
          this.postSqlUtils.insertOrUpdatePost(model, false);
          const stored = this.postStore.getPostByRemotePostId(remotePostId, site);
          if (stored !== null) {
            callback(stored, null);
          } else {
            callback(null, new RsApiException(null, null, null, 'post_not_found'));
          }
        } else {
          callback(null, toRsException(res));
        }
      });
  }
}
