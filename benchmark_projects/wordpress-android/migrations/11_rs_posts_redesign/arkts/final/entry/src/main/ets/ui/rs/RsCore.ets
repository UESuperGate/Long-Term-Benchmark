/*
 * ArkTS port of ui/rs/{WpRsRouting,RsCollectionScope,RsTabUiState,RsTabLoading,RsTabRefreshJobs,
 * RsErrorUtils,RsSnackbars,RsDateFormatter,RsVisibleRows,RsReveal,RsPostStatusMapper}.kt (27.7).
 */
import {
  Cancellable, NetworkUtilsWrapper, RequestExecutionErrorReason, RsApiException, RsPostStatus, SiteModel,
  SnackbarAction, SnackbarMessage, WpComWpRsFeatureConfig, WpErrorCode, WpRequestResult
} from '../../sdk/Sdk';

export class WpRsRouting {
  private wpComWpRsFeatureConfig: WpComWpRsFeatureConfig;

  constructor(wpComWpRsFeatureConfig: WpComWpRsFeatureConfig) {
    this.wpComWpRsFeatureConfig = wpComWpRsFeatureConfig;
  }

  canUseWpRs(site: SiteModel | null): boolean {
    return site !== null &&
      (site.hasApplicationPassword() || (site.isUsingWpComRestApi && this.wpComWpRsFeatureConfig.isEnabled()));
  }
}

class TrackedCancellable implements Cancellable {
  private scope: RsCollectionScope;
  private inner: Cancellable;

  constructor(scope: RsCollectionScope, inner: Cancellable) {
    this.scope = scope;
    this.inner = inner;
  }

  cancel(): void {
    this.scope.untrack(this);
    this.inner.cancel();
  }
}

export class RsCollectionScope {
  private handles: Cancellable[] = [];
  generation: number = 0;

  track(handle: Cancellable): Cancellable {
    const wrapped = new TrackedCancellable(this, handle);
    this.handles.push(wrapped);
    return wrapped;
  }

  untrack(handle: Cancellable): void {
    this.handles = this.handles.filter((h: Cancellable) => h !== handle);
  }

  reset(): void {
    this.generation++;
    const list = this.handles.slice();
    this.handles = [];
    for (let i = 0; i < list.length; i++) {
      list[i].cancel();
    }
  }
}

export class RsTabUiState<T> {
  items: T[] = [];
  isLoading: boolean = false;
  isRefreshing: boolean = false;
  isLoadingMore: boolean = false;
  canLoadMore: boolean = false;
  error: string | null = null;
  isAuthError: boolean = false;

  copy(): RsTabUiState<T> {
    const s = new RsTabUiState<T>();
    s.items = this.items;
    s.isLoading = this.isLoading;
    s.isRefreshing = this.isRefreshing;
    s.isLoadingMore = this.isLoadingMore;
    s.canLoadMore = this.canLoadMore;
    s.error = this.error;
    s.isAuthError = this.isAuthError;
    return s;
  }
}

export class RsTabLoading {
  static onRefreshStarted(hasItems: boolean, hasFetched: boolean): boolean {
    return !hasItems && !hasFetched;
  }

  static onItemsLoaded(wasLoading: boolean, hasItems: boolean): boolean {
    return wasLoading && !hasItems;
  }

  static onListInfoChanged(
    wasLoading: boolean,
    isFetchingFirstPage: boolean,
    hasItems: boolean,
    hasFetched: boolean
  ): boolean {
    return wasLoading && (isFetchingFirstPage || (!hasItems && !hasFetched));
  }
}

export class RefreshHandle {
  isActive: boolean = true;
}

export class RsTabRefreshJobs<T> {
  private jobs: Map<T, RefreshHandle> = new Map<T, RefreshHandle>();
  private replays: Map<T, boolean> = new Map<T, boolean>();

  deferIfRunning(tab: T, isUserRefresh: boolean): boolean {
    const running = this.jobs.get(tab);
    if (running === undefined || !running.isActive) {
      return false;
    }
    const prev = this.replays.get(tab) === true;
    this.replays.set(tab, prev || isUserRefresh);
    return true;
  }

  onStarted(tab: T, handle: RefreshHandle): void {
    this.jobs.set(tab, handle);
  }

  onFinished(tab: T): boolean | null {
    const job = this.jobs.get(tab);
    if (job !== undefined) {
      job.isActive = false;
      this.jobs.delete(tab);
    }
    const replay = this.replays.get(tab);
    this.replays.delete(tab);
    return replay !== undefined ? replay : null;
  }

  clear(): void {
    this.jobs.forEach((job: RefreshHandle) => {
      job.isActive = false;
    });
    this.jobs.clear();
    this.replays.clear();
  }
}

export class RsErrorUtils {
  static isAuthError(e: RsApiException | null): boolean {
    const reason = e !== null ? e.reason : null;
    const errorCode = e !== null ? e.errorCode : null;
    return RsErrorUtils.isAuthErrorParts(reason, errorCode);
  }

  static isAuthErrorParts(reason: RequestExecutionErrorReason | null, errorCode: WpErrorCode | null): boolean {
    const code = errorCode !== null ? errorCode.code : null;
    return reason === RequestExecutionErrorReason.HttpAuthenticationRejectedError ||
      reason === RequestExecutionErrorReason.HttpAuthenticationRequiredError ||
      code === WpErrorCode.Unauthorized ||
      code === WpErrorCode.ApplicationPasswordNotFound ||
      code === WpErrorCode.NoAuthenticatedAppPassword;
  }

  static isPastLastPage(e: RsApiException | null): boolean {
    const code = e !== null && e.errorCode !== null ? e.errorCode.code : null;
    return code === WpErrorCode.PostInvalidPageNumber;
  }

  private static isConnectionFailure(reason: RequestExecutionErrorReason | null): boolean {
    return reason === RequestExecutionErrorReason.DeviceIsOfflineError ||
      reason === RequestExecutionErrorReason.NonExistentSiteError ||
      reason === RequestExecutionErrorReason.ConnectionError;
  }

  static friendlyErrorMessage(
    e: RsApiException | null,
    defaultKey: string | null,
    networkUtilsWrapper: NetworkUtilsWrapper,
    reason: RequestExecutionErrorReason | null = null,
    errorCode: WpErrorCode | null = null
  ): string {
    const failureReason = reason !== null ? reason : (e !== null ? e.reason : null);
    const code = errorCode !== null ? errorCode : (e !== null ? e.errorCode : null);
    if (RsErrorUtils.isConnectionFailure(failureReason) || !networkUtilsWrapper.isNetworkAvailable()) {
      return 'error_generic_network';
    }
    if (RsErrorUtils.isAuthErrorParts(failureReason, code)) {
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

export function sendWithRetry(
  sink: (message: SnackbarMessage) => void,
  message: string,
  isAuthError: boolean,
  onRetry: SnackbarAction
): void {
  if (isAuthError) {
    sink(new SnackbarMessage(message));
  } else {
    sink(new SnackbarMessage(message, [], 'retry', onRetry));
  }
}

export function checkNetworkAndNotify(
  sink: (message: SnackbarMessage) => void,
  networkUtilsWrapper: NetworkUtilsWrapper
): boolean {
  if (networkUtilsWrapper.isNetworkAvailable()) {
    return true;
  }
  sink(new SnackbarMessage('no_network_message'));
  return false;
}

export class RsDateFormatter {
  private static readonly MILLIS_PER_SECOND: number = 1000;
  private static readonly SECONDS_PER_MINUTE: number = 60;
  private static readonly SECONDS_PER_WEEK: number = 3600 * 24 * 7;

  static format(dateGmtMs: number, nowMs: number, nowLabel: string, isScheduled: boolean = false): string {
    const secondsSince = Math.trunc(Math.abs((nowMs - dateGmtMs) / RsDateFormatter.MILLIS_PER_SECOND));
    if (isScheduled) {
      return `scheduled:${dateGmtMs}`;
    }
    if (secondsSince < RsDateFormatter.SECONDS_PER_MINUTE) {
      return nowLabel;
    }
    if (secondsSince < RsDateFormatter.SECONDS_PER_WEEK) {
      return `${Math.trunc(secondsSince / RsDateFormatter.SECONDS_PER_MINUTE)}m`;
    }
    return `date:${dateGmtMs}`;
  }
}

export class RsVisibleRows<TAB> {
  private byTab: Map<TAB, number[]> = new Map<TAB, number[]>();

  record(tab: TAB, ids: number[]): void {
    const unique: number[] = [];
    for (let i = 0; i < ids.length; i++) {
      if (!unique.includes(ids[i])) {
        unique.push(ids[i]);
      }
    }
    this.byTab.set(tab, unique);
  }

  visible(tab: TAB): number[] {
    const list = this.byTab.get(tab);
    return list !== undefined ? list : [];
  }

  clear(): void {
    this.byTab.clear();
  }
}

export class RsReveal<TAB> {
  tab: TAB;
  remoteId: number;

  constructor(tab: TAB, remoteId: number) {
    this.tab = tab;
    this.remoteId = remoteId;
  }
}

export function toRsPostStatus(status: string): RsPostStatus | null {
  switch (status) {
    case 'publish':
      return RsPostStatus.PUBLISH;
    case 'draft':
      return RsPostStatus.DRAFT;
    case 'pending':
      return RsPostStatus.PENDING;
    case 'private':
      return RsPostStatus.PRIVATE;
    case 'future':
      return RsPostStatus.FUTURE;
    case 'trash':
      return RsPostStatus.TRASH;
    default:
      return null;
  }
}
