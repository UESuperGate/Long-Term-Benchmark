/*
 * ArkTS port of ui/rs/{RsToFluxCMapper,RsFluxCBridge,RsPostChangeListener}.kt (WordPress Android 27.7).
 */
import {
  AnyPostWithEditContext, Cancellable, CauseOfOnPostChanged, Dispatcher, MainScheduler, NoopCancellable,
  OnPostChanged, OnPostUploaded, PostChangeSubscriber, PostEndpointType, PostModel, PostSqlUtils, PostStore,
  RequestExecutionErrorReason, RsApiException, SiteModel, WpErrorCode, WpRequestResult, WpServiceProvider
} from '../../sdk/Sdk';

export class RsToFluxCMapper {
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

export type RsBridgeCallback = (post: PostModel | null, error: RsApiException | null) => void;

export class RsFluxCBridge {
  private serviceProvider: WpServiceProvider;
  private postStore: PostStore;
  private postSqlUtils: PostSqlUtils;

  constructor(serviceProvider: WpServiceProvider, postStore: PostStore, postSqlUtils: PostSqlUtils) {
    this.serviceProvider = serviceProvider;
    this.postStore = postStore;
    this.postSqlUtils = postSqlUtils;
  }

  fetchAndBridgePost(remoteId: number, site: SiteModel, lastModified: string | null, callback: RsBridgeCallback): Cancellable {
    return this.bridge(remoteId, site, lastModified, false, callback);
  }

  private bridge(remoteId: number, site: SiteModel, lastModified: string | null, isPage: boolean, callback: RsBridgeCallback): Cancellable {
    const kind = isPage ? 'page' : 'post';
    const cached = this.postStore.getPostByRemotePostId(remoteId, site);
    if (cached !== null) {
      const fresh = lastModified === null || lastModified === cached.remoteLastModified;
      if (cached.isPage === isPage && (fresh || cached.isLocallyChanged)) {
        callback(cached, null);
        return new NoopCancellable();
      }
    }
    return this.serviceProvider.getService(site).posts().retrieveWithEditContext(
      isPage ? PostEndpointType.PAGES : PostEndpointType.POSTS,
      remoteId,
      (res: WpRequestResult<AnyPostWithEditContext>) => {
        if (res.isSuccess && res.data !== null) {
          const model = RsToFluxCMapper.map(res.data, site);
          model.isPage = isPage;
          this.postSqlUtils.insertOrUpdatePost(model, false);
          const stored = this.postStore.getPostByRemotePostId(remoteId, site);
          if (stored !== null) {
            callback(stored, null);
          } else {
            callback(null, new RsApiException(null, null, null, `${kind} not found in FluxC`));
          }
        } else {
          const reason: RequestExecutionErrorReason | null = res.reason;
          const code: WpErrorCode | null = res.errorCode;
          callback(null, new RsApiException(reason, code, res.statusCode, res.errorMessage));
        }
      }
    );
  }
}

export class RsUploadedPost {
  remotePostId: number;
  status: string;

  constructor(remotePostId: number, status: string) {
    this.remotePostId = remotePostId;
    this.status = status;
  }
}

export type OnChangeCallback = () => void;
export type OnUploadCallback = (upload: RsUploadedPost) => void;

export class RsPostChangeListener implements PostChangeSubscriber {
  private static readonly CHANGE_DEBOUNCE_MS: number = 500;
  private dispatcher: Dispatcher;
  private postStore: PostStore;
  private mainScheduler: MainScheduler;
  private localSiteId: number | null = null;
  private isPages: boolean = false;
  private isStarted: boolean = false;
  private changeTimer: Cancellable | null = null;

  onChange: OnChangeCallback | null = null;
  onUpload: OnUploadCallback | null = null;

  constructor(dispatcher: Dispatcher, postStore: PostStore, mainScheduler: MainScheduler) {
    this.dispatcher = dispatcher;
    this.postStore = postStore;
    this.mainScheduler = mainScheduler;
  }

  start(site: SiteModel, isPages: boolean): void {
    if (this.isStarted) {
      return;
    }
    this.localSiteId = site.id;
    this.isPages = isPages;
    this.isStarted = true;
    this.dispatcher.register(this);
  }

  stop(): void {
    if (!this.isStarted) {
      return;
    }
    this.isStarted = false;
    this.localSiteId = null;
    if (this.changeTimer !== null) {
      this.changeTimer.cancel();
      this.changeTimer = null;
    }
    this.dispatcher.unregister(this);
  }

  onPostUploaded(event: OnPostUploaded): void {
    const post = event.post;
    if (post === null || event.isError || post.localSiteId !== this.localSiteId || post.isPage !== this.isPages) {
      return;
    }
    this.notifyChanged();
    if (post.remotePostId !== 0 && this.onUpload !== null) {
      this.onUpload(new RsUploadedPost(post.remotePostId, post.status));
    }
  }

  onPostChanged(event: OnPostChanged): void {
    if (event.isError) {
      return;
    }
    const cause = event.causeOfChange;
    if (cause.kind === CauseOfOnPostChanged.KIND_UPDATE) {
      if (!cause.isLocalUpdate) {
        this.notifyIfOurs(cause.localPostId);
      }
    } else if (cause.kind === CauseOfOnPostChanged.KIND_DELETE || cause.kind === CauseOfOnPostChanged.KIND_RESTORE) {
      this.notifyIfOurs(cause.localPostId);
    }
  }

  private notifyIfOurs(localPostId: number): void {
    const post = this.postStore.getPostByLocalPostId(localPostId);
    if (post !== null && (post.localSiteId !== this.localSiteId || post.isPage !== this.isPages)) {
      return;
    }
    this.notifyChanged();
  }

  private notifyChanged(): void {
    if (this.localSiteId === null) {
      return;
    }
    if (this.changeTimer !== null) {
      this.changeTimer.cancel();
    }
    this.changeTimer = this.mainScheduler.postDelayed(RsPostChangeListener.CHANGE_DEBOUNCE_MS, () => {
      this.changeTimer = null;
      if (this.localSiteId !== null && this.onChange !== null) {
        this.onChange();
      }
    });
  }
}
