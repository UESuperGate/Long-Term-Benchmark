/** ApiRootUrlCache.kt — in-process host-keyed REST root cache */
export class ApiRootUrlCache {
  private static roots: Map<string, string> = new Map();

  private static hostnameFromUrl(siteUrl: string): string | undefined {
    const withScheme = siteUrl.includes('://') ? siteUrl : `https://${siteUrl}`;
    const match = withScheme.match(/^https?:\/\/([^/?#]+)/i);
    if (match === null || match[1] === undefined) {
      return undefined;
    }
    return match[1];
  }

  private static normalizeHost(siteUrl: string): string {
    try {
      const host = ApiRootUrlCache.hostnameFromUrl(siteUrl);
      if (host === undefined) {
        return siteUrl.toLowerCase();
      }
      let normalized = host.toLowerCase();
      if (normalized.startsWith('www.')) {
        normalized = normalized.substring(4);
      }
      return normalized;
    } catch (_e) {
      return siteUrl.toLowerCase();
    }
  }

  static put(siteUrl: string, apiRoot: string): void {
    if (apiRoot.length === 0) {
      return;
    }
    ApiRootUrlCache.roots.set(ApiRootUrlCache.normalizeHost(siteUrl), apiRoot);
  }

  static get(siteUrl: string): string {
    return ApiRootUrlCache.roots.get(ApiRootUrlCache.normalizeHost(siteUrl)) ?? '';
  }
}