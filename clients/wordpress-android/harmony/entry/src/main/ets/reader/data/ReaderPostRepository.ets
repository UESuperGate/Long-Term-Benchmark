import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpHttpMethod } from '../../connectivity/model/WpNetworkTypes';
import { WPCOM_PUBLIC_API_V1_2_BASE, WPCOM_PUBLIC_API_V2_BASE } from '../../connectivity/WpNetworkConstants';
import { WpComAuthProvider } from '../../connectivity/WpComAuthProvider';
import { appendLocaleQuery } from '../../connectivity/WpComLocaleHelper';
import { ReaderPostRecord, ReaderPostStore } from '../../persistence/ReaderPostStore';
import { wpComRestClient } from '../../connectivity/WpComRestClient';

export type DiscoverFeedKind = 'freshly_pressed' | 'recommended' | 'latest';

const TAG_NAMES: Record<DiscoverFeedKind, string> = {
  'freshly_pressed': 'freshly-pressed',
  'recommended': 'discover-recommended',
  'latest': 'discover-latest'
};

const TAG_TYPES: Record<DiscoverFeedKind, number> = {
  'freshly_pressed': 8,
  'recommended': 8,
  'latest': 8
};

function pseudoId(blogId: number, postId: number): string {
  return `${blogId}-${postId}`;
}

function readerCommentCount(p: Record<string, Object>): number {
  const discussion = p['discussion'] as Record<string, Object> | undefined;
  if (discussion !== undefined) {
    return Number(discussion['comment_count'] ?? 0);
  }
  return Number(p['comment_count'] ?? 0);
}

function parsePostsArray(json: Record<string, Object>, tagName: string, tagType: number): ReaderPostRecord[] {
  const posts = json.posts as Array<Record<string, Object>> | undefined;
  if (posts === undefined) {
    return [];
  }
  const result: ReaderPostRecord[] = [];
  for (let i = 0; i < posts.length; i++) {
    const p = posts[i];
    const site = p.site as Record<string, Object> | undefined;
    const blogId = Number(p.site_ID ?? p.site_id ?? (site ? site.ID : 0));
    const postId = Number(p.ID ?? p.id ?? 0);
    result.push({
      pseudoId: pseudoId(blogId, postId),
      tagName: tagName,
      tagType: tagType,
      postId: postId,
      blogId: blogId,
      feedId: Number(p.feed_ID ?? 0),
      title: String(p.title ?? ''),
      excerpt: String(p.excerpt ?? ''),
      blogName: String(site?.name ?? p.site_name ?? ''),
      featuredImage: String(p.featured_image ?? ''),
      datePublished: String(p.date ?? p.date_gmt ?? ''),
      numLikes: Number(p.like_count ?? 0),
      numReplies: readerCommentCount(p),
      isLiked: p.liked === true,
      isFollowed: site?.is_following === true || p.site_is_following === true,
      pageHandle: String(json.page_handle ?? '')
    });
  }
  return result;
}

export interface ReaderSiteSearchRow {
  id: string;
  name: string;
  url: string;
  description: string;
}

export class ReaderPostRepository {
  private static pageHandles: Map<string, string> = new Map<string, string>();
  private static refreshCount: Map<string, number> = new Map<string, number>();

  static async fetchDiscoverFeed(kind: DiscoverFeedKind, before?: string): Promise<ReaderPostRecord[]> {
    const tagName = TAG_NAMES[kind];
    const tagType = TAG_TYPES[kind];
    let records: ReaderPostRecord[] = [];
    try {
      if (kind === 'freshly_pressed') {
        const baseUrl = `${WPCOM_PUBLIC_API_V1_2_BASE}freshly-pressed`;
        const query: Record<string, string> = {};
        query.number = '7';
        query.order = 'DESC';
        query.meta = 'site,likes';
        if (before !== undefined && before.length > 0) {
          query.before = before;
        }
        const localizedQuery = appendLocaleQuery(baseUrl, query);
        const transport = WpHttpTransport.getShared();
        const response = await transport.execute({
          method: WpHttpMethod.GET,
          url: baseUrl,
          query: localizedQuery,
          auth: WpComAuthProvider.resolveAuth(),
          attachLocale: false
        });
        const json = JSON.parse(response.body as string) as Record<string, Object>;
        records = parsePostsArray(json, tagName, tagType);
      } else if (kind === 'recommended') {
        const refresh = (ReaderPostRepository.refreshCount.get(tagName) ?? 0) + 1;
        ReaderPostRepository.refreshCount.set(tagName, refresh);
        const query: Record<string, string> = { 'tags': '', '_locale': 'user' };
        if (before === undefined) {
          query.refresh = refresh.toString();
          ReaderPostRepository.pageHandles.delete(tagName);
        } else {
          const handle = ReaderPostRepository.pageHandles.get(tagName);
          if (handle === undefined || handle.length === 0) {
            return await ReaderPostStore.listByTag(tagName, tagType);
          }
          query.page_handle = handle;
        }
        const response = await wpComRestClient.getV2('read/streams/discover', query);
        const json = JSON.parse(response.body as string) as Record<string, Object>;
        if (json.page_handle !== undefined) {
          ReaderPostRepository.pageHandles.set(tagName, String(json.page_handle));
        }
        records = parsePostsArray(json, tagName, tagType);
      } else {
        const query: Record<string, string> = {
          'tags': '', 'orderBy': 'date', 'number': '7', '_locale': 'user'
        };
        if (before !== undefined && before.length > 0) {
          query.before = before;
        }
        const response = await wpComRestClient.getV2('read/tags/posts', query);
        const json = JSON.parse(response.body as string) as Record<string, Object>;
        records = parsePostsArray(json, tagName, tagType);
      }
      if (records.length > 0) {
        if (before === undefined) {
          await ReaderPostStore.replacePostsForTag(tagName, tagType, records);
        } else {
          await ReaderPostStore.appendPosts(records);
        }
      }
      return records;
    } catch (_e) {
      return await ReaderPostStore.listByTag(tagName, tagType);
    }
  }

  static async searchPosts(query: string, offset: number = 0): Promise<ReaderPostRecord[]> {
    const response = await wpComRestClient.getV11('read/search', {
      'query': query,
      'offset': offset.toString(),
      'meta': 'site,likes'
    });
    const json = JSON.parse(response.body as string) as Record<string, Object>;
    return parsePostsArray(json, `search-${query}`, 2);
  }

  static async searchSites(query: string, offset: number = 0): Promise<ReaderSiteSearchRow[]> {
    const sitesQuery = {} as Record<string, string>;
    sitesQuery.query = query;
    sitesQuery.offset = offset.toString();
    const response = await wpComRestClient.getV11('read/sites', sitesQuery);
    const json = JSON.parse(response.body as string) as Record<string, Object>;
    const sites = json.sites as Array<Record<string, Object>> | undefined;
    if (sites === undefined) {
      return [];
    }
    const result: ReaderSiteSearchRow[] = [];
    for (let i = 0; i < sites.length; i++) {
      const s = sites[i];
      const row: ReaderSiteSearchRow = {
        id: String(s.ID ?? ''),
        name: String(s.name ?? s.title ?? ''),
        url: String(s.URL ?? s.url ?? ''),
        description: String(s.description ?? '')
      };
      result.push(row);
    }
    return result;
  }

  static async likePost(blogId: number, postId: number, like: boolean): Promise<boolean> {
    const path = `sites/${blogId}/posts/${postId}/likes/${like ? 'new' : 'mine/delete'}`;
    try {
      const response = await wpComRestClient.postV11(path, '');
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_e) {
      return false;
    }
  }
}