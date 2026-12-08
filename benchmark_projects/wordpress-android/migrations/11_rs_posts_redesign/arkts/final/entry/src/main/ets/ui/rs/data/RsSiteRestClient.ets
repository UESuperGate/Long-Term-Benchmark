/*
 * ArkTS port of ui/rs/data/RsSiteRestClient.kt (WordPress Android 27.7).
 */
import {
  Cancellable, DisplayMetricsProvider, MediaItem, NoopCancellable, SiteModel, UserItem, WpRequestResult,
  WpServiceProvider
} from '../../../sdk/Sdk';
import { FeaturedImageUrls, MAX_HERO_RENDER_WIDTH_PX, MediaImage } from './MediaDisplayUrl';

export type FeaturedImagesCallback = (images: Map<number, FeaturedImageUrls>) => void;
export type UserDisplayNamesCallback = (names: Map<number, string>) => void;
export type PublishedAuthorIdsCallback = (ids: number[] | null) => void;

export class RsSiteRestClient {
  private static readonly PER_PAGE: number = 100;
  private serviceProvider: WpServiceProvider;
  private displayMetricsProvider: DisplayMetricsProvider;
  private mediaImageCache: Map<string, MediaImage> = new Map<string, MediaImage>();
  private userNameCache: Map<string, string> = new Map<string, string>();

  constructor(serviceProvider: WpServiceProvider, displayMetricsProvider: DisplayMetricsProvider) {
    this.serviceProvider = serviceProvider;
    this.displayMetricsProvider = displayMetricsProvider;
  }

  clearCaches(): void {
    this.mediaImageCache.clear();
    this.userNameCache.clear();
  }

  fetchFeaturedImageUrls(
    site: SiteModel,
    mediaIds: number[],
    thumbnailDp: number,
    heroHeightDp: number,
    callback: FeaturedImagesCallback
  ): Cancellable {
    const isPhoton = site.isPhotonCapable;
    const isWpComRest = site.isUsingWpComRestApi;
    const thumbnailPx = this.displayMetricsProvider.dpToPx(thumbnailDp);
    const heroHeightPx = this.displayMetricsProvider.dpToPx(heroHeightDp);
    const heroWidthPx = this.displayMetricsProvider.getWidthPixels();

    const resolved = new Map<number, MediaImage>();
    const uncached: number[] = [];
    for (let i = 0; i < mediaIds.length; i++) {
      const id = mediaIds[i];
      const cached = this.mediaImageCache.get(this.mediaCacheKey(site, id));
      if (cached !== undefined) {
        resolved.set(id, cached);
      } else {
        uncached.push(id);
      }
    }

    const buildUrls = (): Map<number, FeaturedImageUrls> => {
      const out = new Map<number, FeaturedImageUrls>();
      resolved.forEach((img: MediaImage, id: number) => {
        out.set(id, new FeaturedImageUrls(
          img.toDisplayUrl(isPhoton, isWpComRest, thumbnailPx, thumbnailPx),
          img.toDisplayUrl(isPhoton, isWpComRest, heroWidthPx, heroHeightPx, MAX_HERO_RENDER_WIDTH_PX)
        ));
      });
      return out;
    };

    if (uncached.length === 0) {
      callback(buildUrls());
      return new NoopCancellable();
    }
    return this.serviceProvider.getService(site).media().listWithEditContext(uncached, RsSiteRestClient.PER_PAGE,
      (res: WpRequestResult<MediaItem[]>) => {
        if (res.isSuccess && res.data !== null) {
          for (let i = 0; i < res.data.length; i++) {
            const media = res.data[i];
            const img = MediaImage.fromMediaItem(media);
            this.mediaImageCache.set(this.mediaCacheKey(site, media.id), img);
            resolved.set(media.id, img);
          }
        }
        callback(buildUrls());
      });
  }

  fetchUserDisplayNames(site: SiteModel, userIds: number[], callback: UserDisplayNamesCallback): Cancellable {
    const result = new Map<number, string>();
    const uncached: number[] = [];
    for (let i = 0; i < userIds.length; i++) {
      const id = userIds[i];
      const cached = this.userNameCache.get(this.userCacheKey(site, id));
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
    return this.serviceProvider.getService(site).users().listWithViewContext(uncached, RsSiteRestClient.PER_PAGE,
      (res: WpRequestResult<UserItem[]>) => {
        if (res.isSuccess && res.data !== null) {
          for (let i = 0; i < res.data.length; i++) {
            const user = res.data[i];
            this.userNameCache.set(this.userCacheKey(site, user.id), user.name);
            result.set(user.id, user.name);
          }
        }
        callback(result);
      });
  }

  fetchPublishedAuthorIds(site: SiteModel, postType: string, callback: PublishedAuthorIdsCallback): Cancellable {
    return this.serviceProvider.getService(site).posts().listPublishedAuthorIds(postType,
      (res: WpRequestResult<number[]>) => {
        if (res.isSuccess && res.data !== null) {
          callback(res.data);
        } else {
          callback(null);
        }
      });
  }

  private mediaCacheKey(site: SiteModel, mediaId: number): string {
    return `${site.id}:${mediaId}`;
  }

  private userCacheKey(site: SiteModel, userId: number): string {
    return `${site.id}:${userId}`;
  }
}
