/*
 * ArkTS port of ui/postsrs/data/PostRsRestClient.kt (WordPress Android 27.0).
 */
import {
  Cancellable, DisplayMetricsProvider, MediaItem, NoopCancellable, SiteModel, UserItem, WpRequestResult,
  WpServiceProvider
} from '../../../sdk/Sdk';

export type MediaUrlsCallback = (urls: Map<number, string>) => void;
export type UserNamesCallback = (names: Map<number, string>) => void;

export class PostRsRestClient {
  private static readonly PER_PAGE: number = 100;
  private serviceProvider: WpServiceProvider;
  private displayMetricsProvider: DisplayMetricsProvider;
  private mediaUrlCache: Map<number, string> = new Map<number, string>();
  private userNameCache: Map<number, string> = new Map<number, string>();

  constructor(serviceProvider: WpServiceProvider, displayMetricsProvider: DisplayMetricsProvider) {
    this.serviceProvider = serviceProvider;
    this.displayMetricsProvider = displayMetricsProvider;
  }

  clearCaches(): void {
    this.mediaUrlCache.clear();
    this.userNameCache.clear();
  }

  fetchMediaUrls(site: SiteModel, mediaIds: number[], widthDp: number, callback: MediaUrlsCallback): Cancellable {
    const widthPx = widthDp > 0 ? this.displayMetricsProvider.dpToPx(widthDp) : 0;
    const result = new Map<number, string>();
    const uncached: number[] = [];
    for (let i = 0; i < mediaIds.length; i++) {
      const id = mediaIds[i];
      const cached = this.mediaUrlCache.get(id);
      if (cached !== undefined) {
        result.set(id, this.toPhotonUrl(site, cached, widthPx));
      } else {
        uncached.push(id);
      }
    }
    if (uncached.length === 0) {
      callback(result);
      return new NoopCancellable();
    }
    return this.serviceProvider.getService(site).media().listWithEditContext(uncached, PostRsRestClient.PER_PAGE,
      (res: WpRequestResult<MediaItem[]>) => {
        if (res.isSuccess && res.data !== null) {
          for (let i = 0; i < res.data.length; i++) {
            const media = res.data[i];
            this.mediaUrlCache.set(media.id, media.sourceUrl);
            result.set(media.id, this.toPhotonUrl(site, media.sourceUrl, widthPx));
          }
        }
        callback(result);
      });
  }

  fetchUserDisplayNames(site: SiteModel, userIds: number[], callback: UserNamesCallback): Cancellable {
    const result = new Map<number, string>();
    const uncached: number[] = [];
    for (let i = 0; i < userIds.length; i++) {
      const id = userIds[i];
      const cached = this.userNameCache.get(id);
      if (cached !== undefined) {
        result.set(id, cached);
      } else {
        uncached.push(id);
      }
    }
    if (uncached.length === 0) {
      callback(result);
      return new NoopCancellable();
    }
    return this.serviceProvider.getService(site).users().listWithViewContext(uncached, PostRsRestClient.PER_PAGE,
      (res: WpRequestResult<UserItem[]>) => {
        if (res.isSuccess && res.data !== null) {
          for (let i = 0; i < res.data.length; i++) {
            const user = res.data[i];
            this.userNameCache.set(user.id, user.name);
            result.set(user.id, user.name);
          }
        }
        callback(result);
      });
  }

  private toPhotonUrl(site: SiteModel, sourceUrl: string, widthPx: number): string {
    if (!site.isPhotonCapable || widthPx <= 0) {
      return sourceUrl;
    }
    const sep = sourceUrl.includes('?') ? '&' : '?';
    return `${sourceUrl}${sep}w=${widthPx}`;
  }
}
