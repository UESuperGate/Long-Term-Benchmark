import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpApiClientKind, WpApiRootResolver } from '../../connectivity/WpApiRootResolver';
import { wpApiClientRegistry } from '../../connectivity/WpApiClientRegistry';
import { WPCOM_PUBLIC_API_V1_1_BASE } from '../../connectivity/WpNetworkConstants';
import { appendLocaleQuery } from '../../connectivity/WpComLocaleHelper';
import { WpHttpMethod, WpNetworkError } from '../../connectivity/model/WpNetworkTypes';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import {
  mapWpComMediaObject,
  mapWpV2MediaObject,
  parseWpComMediaList,
  parseWpV2MediaList
} from './MediaResponseParser';
import { MediaRecord } from '../../persistence/model/MediaRecord';

export interface MediaListResult {
  items: MediaRecord[];
  canLoadMore: boolean;
  error?: string;
  softEmpty: boolean;
}

export interface MediaMutationResult {
  media?: MediaRecord;
  error?: string;
}

export interface StockMediaSearchResult {
  items: Record<string, Object>[];
  canLoadMore: boolean;
  nextPage: string;
  error?: string;
}

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

export class WpMediaNetworkClient {
  private readonly transport: WpHttpTransport;

  constructor(transport?: WpHttpTransport) {
    this.transport = transport ?? WpHttpTransport.getShared();
  }

  private wpComMediaUrl(siteId: number, mediaId?: number, deleteOp: boolean = false): string {
    const base = `${WPCOM_PUBLIC_API_V1_1_BASE}sites/${siteId}/media`;
    if (mediaId === undefined) {
      return `${base}/`;
    }
    if (deleteOp) {
      return `${base}/${mediaId}/delete/`;
    }
    return `${base}/${mediaId}/`;
  }

  async fetchMediaList(site: SiteRecord, number: number, offset: number, mimeType?: string,
    search?: string): Promise<MediaListResult> {
    const client = wpApiClientRegistry.getClient(site);
    try {
      if (client.kind === WpApiClientKind.WPCOM_REST) {
        const query: Record<string, string> = { 'number': String(number) };
        if (offset > 0) {
          query['offset'] = String(offset);
        }
        if (mimeType !== undefined && mimeType.length > 0) {
          query['mime_type'] = mimeType;
        }
        if (search !== undefined && search.length > 0) {
          query['search'] = search;
        }
        const url = this.wpComMediaUrl(site.siteId);
        const localizedQuery = appendLocaleQuery(url, query);
        const response = await this.transport.execute({
          method: WpHttpMethod.GET,
          url,
          query: localizedQuery,
          auth: client.resolveAuth(),
          attachLocale: false
        });
        const items = parseWpComMediaList(response.body, site.localId);
        return { items, canLoadMore: items.length === number, softEmpty: false };
      }

      const apiRoot = WpApiRootResolver.resolveApiRootUrl(site);
      const query: Record<string, string> = {
        'context': 'edit',
        'per_page': String(number),
        'offset': String(offset)
      };
      if (mimeType !== undefined && mimeType.length > 0) {
        query['mime_type'] = mimeType;
      }
      if (search !== undefined && search.length > 0) {
        query['search'] = search;
      }
      const url = `${apiRoot}/wp/v2/media`;
      try {
        const response = await this.transport.execute({
          method: WpHttpMethod.GET,
          url,
          query,
          auth: client.resolveAuth()
        });
        const items = parseWpV2MediaList(response.body, site.localId);
        return { items, canLoadMore: items.length === number, softEmpty: false };
      } catch (error) {
        if (error instanceof WpNetworkError) {
          return { items: [], canLoadMore: false, softEmpty: true };
        }
        throw new Error(String(error));
      }
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      return { items: [], canLoadMore: false, error: message, softEmpty: false };
    }
  }

  async updateMedia(site: SiteRecord, media: MediaRecord): Promise<MediaMutationResult> {
    const client = wpApiClientRegistry.getClient(site);
    try {
      if (client.kind === WpApiClientKind.WPCOM_REST) {
        const body: Record<string, string | number> = {};
        if (media.title.length > 0) {
          body['title'] = media.title;
        }
        if (media.description.length > 0) {
          body['description'] = media.description;
        }
        if (media.caption.length > 0) {
          body['caption'] = media.caption;
        }
        if (media.alt.length > 0) {
          body['alt'] = media.alt;
        }
        if (media.postId > 0) {
          body['parent_id'] = media.postId;
        }
        const url = this.wpComMediaUrl(site.siteId, media.mediaId, false);
        const response = await this.transport.execute({
          method: WpHttpMethod.POST,
          url,
          body: JSON.stringify(body),
          auth: client.resolveAuth(),
          attachLocale: true,
          maxRetries: 0
        });
        const json = JSON.parse(response.body) as Record<string, Object>;
        return { media: mapWpComMediaObject(json, site.localId) };
      }
      const apiRoot = WpApiRootResolver.resolveApiRootUrl(site);
      const body: Record<string, string> = {
        'title': media.title,
        'caption': media.caption,
        'description': media.description,
        'alt_text': media.alt
      };
      const url = `${apiRoot}/wp/v2/media/${media.mediaId}`;
      const response = await this.transport.execute({
        method: WpHttpMethod.POST,
        url,
        body: JSON.stringify(body),
        auth: client.resolveAuth(),
        maxRetries: 0
      });
      const parsed = JSON.parse(response.body) as Record<string, Object>;
      const list = Array.isArray(parsed) ? parseWpV2MediaList(response.body, site.localId) :
        [mapWpV2MediaObject(parsed, site.localId)];
      return { media: list[0] };
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      return { media, error: message };
    }
  }

  async deleteMedia(site: SiteRecord, media: MediaRecord): Promise<MediaMutationResult> {
    const client = wpApiClientRegistry.getClient(site);
    try {
      if (client.kind === WpApiClientKind.WPCOM_REST) {
        const url = this.wpComMediaUrl(site.siteId, media.mediaId, true);
        await this.transport.execute({
          method: WpHttpMethod.POST,
          url,
          auth: client.resolveAuth(),
          attachLocale: true,
          maxRetries: 0
        });
        return { media };
      }
      const apiRoot = WpApiRootResolver.resolveApiRootUrl(site);
      const url = `${apiRoot}/wp/v2/media/${media.mediaId}`;
      const forceQuery = stringQuery();
      forceQuery.force = 'true';
      await this.transport.execute({
        method: WpHttpMethod.DELETE,
        url,
        query: forceQuery,
        auth: client.resolveAuth(),
        maxRetries: 0
      });
      return { media };
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      return { media, error: message };
    }
  }

  async searchStockMedia(search: string, pageHandle: string, number: number): Promise<StockMediaSearchResult> {
    try {
      const url = `${WPCOM_PUBLIC_API_V1_1_BASE}meta/external-media/pexels/`;
      const query = stringQuery();
      query.number = String(number);
      query.page_handle = pageHandle;
      query.source = 'pexels';
      query.search = encodeURIComponent(search);
      const response = await this.transport.execute({
        method: WpHttpMethod.GET,
        url,
        query: appendLocaleQuery(url, query),
        auth: wpApiClientRegistry.getClient({
          localId: 0,
          siteId: 0,
          name: '',
          url: '',
          isWpCom: true,
          isUsingWpComRestApi: true,
          apiRestUsername: '',
          apiRestPassword: ''
        }).resolveAuth(),
        attachLocale: false
      });
      const json = JSON.parse(response.body) as Record<string, Object>;
      const media = Array.isArray(json['media']) ? json['media'] as Object[] : [];
      const next = String(json['next_page'] ?? json['nextPage'] ?? '');
      const canLoadMore = Boolean(json['found'] ?? media.length === number);
      const success: StockMediaSearchResult = {
        items: media as Record<string, Object>[],
        canLoadMore,
        nextPage: next
      };
      return success;
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      const failed: StockMediaSearchResult = { items: [], canLoadMore: false, nextPage: '', error: message };
      return failed;
    }
  }
}

export const wpMediaNetworkClient: WpMediaNetworkClient = new WpMediaNetworkClient();