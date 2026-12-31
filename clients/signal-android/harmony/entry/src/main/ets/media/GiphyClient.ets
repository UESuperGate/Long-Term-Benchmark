import { AppDependencies } from '../account/AppDependencies';
import { Success } from '../transport/NetworkResult';

/** BuildConfig.GIPHY_API_KEY — app/build.gradle.kts:300 */
const GIPHY_API_KEY = '3o6ZsYH6U6Eri53TXy';
const GIPHY_PAGE_SIZE = 20;

export interface GiphyItem {
  id: string;
  previewUrl: string;
  mp4Url: string;
  width: number;
  height: number;
}

export class GiphyClient {
  static async fetchTrending(offset: number): Promise<GiphyItem[]> {
    const url =
      `https://api.giphy.com:443/v1/gifs/trending?api_key=${GIPHY_API_KEY}&offset=${offset}&limit=${GIPHY_PAGE_SIZE}`;
    return GiphyClient.fetchPage(url);
  }

  static async search(query: string, offset: number): Promise<GiphyItem[]> {
    const trimmed = query.trim();
  const q = encodeURIComponent(trimmed);
    const url =
      `https://api.giphy.com:443/v1/gifs/search?api_key=${GIPHY_API_KEY}&offset=${offset}&limit=${GIPHY_PAGE_SIZE}&q=${q}`;
    return GiphyClient.fetchPage(url);
  }

  private static async fetchPage(url: string): Promise<GiphyItem[]> {
    const http = AppDependencies.getSignalServiceNetworkAccess().getHttpClient();
    const result = await http.getText(url);
    if (!result.isSuccess()) {
      return [];
    }
    const body = (result as Success<string>).result;
    try {
      const parsed = JSON.parse(body) as {
        data?: Array<{
          id: string;
          images?: Record<string, { url?: string; mp4?: string; width?: string; height?: string; size?: string }>;
        }>;
      };
      const items: GiphyItem[] = [];
      for (const entry of parsed.data ?? []) {
        const images = entry.images ?? {};
        const fixed = images.fixed_width ?? images.downsized ?? images.original;
        if (fixed === undefined || fixed.url === undefined) {
          continue;
        }
        const mp4 = images.preview_mp4?.mp4 ?? fixed.mp4 ?? '';
        if (mp4.length === 0) {
          continue;
        }
        items.push({
          id: entry.id,
          previewUrl: fixed.url,
          mp4Url: mp4,
          width: Number.parseInt(fixed.width ?? '0', 10),
          height: Number.parseInt(fixed.height ?? '0', 10),
        });
      }
      return items;
    } catch (_err) {
      return [];
    }
  }
}