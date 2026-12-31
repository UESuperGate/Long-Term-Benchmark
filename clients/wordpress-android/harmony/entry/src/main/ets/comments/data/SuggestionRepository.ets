import { wpComRestV11Client } from '../../connectivity/WpComRestV11Client';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { WpApiRootResolver, WpApiClientKind } from '../../connectivity/WpApiRootResolver';

export interface UserSuggestion {
  userLogin: string;
  displayName: string;
  imageUrl: string;
}

export class SuggestionRepository {
  private lastFetchMs: Map<string, number> = new Map();
  private inFlight: Set<string> = new Set();
  private suggestionsBySite: Map<number, UserSuggestion[]> = new Map();

  private cacheKey(siteId: number, kind: string): string {
    return `${siteId}:${kind}`;
  }

  async ensureLoaded(site: SiteRecord): Promise<UserSuggestion[]> {
    if (WpApiRootResolver.resolveClientKind(site) !== WpApiClientKind.WPCOM_REST) {
      return [];
    }
    const existing = this.suggestionsBySite.get(site.siteId);
    if (existing !== undefined && existing.length > 0) {
      return existing;
    }
    const key = this.cacheKey(site.siteId, 'users');
    const now = Date.now();
    const last = this.lastFetchMs.get(key) ?? 0;
    if (now - last < 60000 || this.inFlight.has(key)) {
      return existing ?? [];
    }
    this.inFlight.add(key);
    try {
      const suggestQuery = {} as Record<string, string>;
      suggestQuery.site_id = String(site.siteId);
      const users = await wpComRestV11Client.get('users/suggest', suggestQuery);
      const parsed = JSON.parse(users.body) as Record<string, Object>;
      const suggestions = parsed['suggestions'] as Object[] | undefined;
      const mapped: UserSuggestion[] = [];
      if (suggestions !== undefined) {
        for (let i = 0; i < suggestions.length; i++) {
          const row = suggestions[i] as Record<string, Object>;
          mapped.push({
            userLogin: String(row['user_login'] ?? ''),
            displayName: String(row['display_name'] ?? ''),
            imageUrl: String(row['image_URL'] ?? '')
          });
        }
      }
      await wpComRestV11Client.get(`sites/${site.siteId}/tags`, {});
      this.suggestionsBySite.set(site.siteId, mapped);
      this.lastFetchMs.set(key, now);
      return mapped;
    } catch (_e) {
      return [];
    } finally {
      this.inFlight.delete(key);
    }
  }

  matchPrefix(site: SiteRecord, prefix: string): UserSuggestion[] {
    const all = this.suggestionsBySite.get(site.siteId) ?? [];
    const needle = prefix.toLowerCase();
    return all.filter((s: UserSuggestion) => s.userLogin.toLowerCase().startsWith(needle));
  }
}

export const suggestionRepository: SuggestionRepository = new SuggestionRepository();