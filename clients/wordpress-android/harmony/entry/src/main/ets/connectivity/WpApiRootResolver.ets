import { WPCOM_PUBLIC_API_V1_1_BASE, WPCOM_PUBLIC_API_V2_BASE, WPCOM_PUBLIC_API_V3_BASE } from './WpNetworkConstants';
import { SiteRecord } from '../persistence/model/SiteRecord';

/**
 * WpApiClientProvider routing: WP.com / proxy REST vs self-hosted application password.
 * libs/fluxc/.../WpApiClientProvider.kt:53-97, 221-222
 */
export enum WpApiClientKind {
  WPCOM_REST = 'wpcom_rest',
  SELF_HOSTED_REST = 'self_hosted_rest'
}

export class WpApiRootResolver {
  static resolveClientKind(site: SiteRecord): WpApiClientKind {
    if (site.isWpCom || site.isUsingWpComRestApi) {
      return WpApiClientKind.WPCOM_REST;
    }
    return WpApiClientKind.SELF_HOSTED_REST;
  }

  static resolveApiRootUrl(site: SiteRecord): string {
    if (site.wpApiRestUrl !== undefined && site.wpApiRestUrl.length > 0) {
      return site.wpApiRestUrl;
    }
    const baseUrl = site.url.endsWith('/') ? site.url.substring(0, site.url.length - 1) : site.url;
    return `${baseUrl}/wp-json`;
  }

  static wpComV2AbsolutePath(relativePath: string): string {
    const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return `${WPCOM_PUBLIC_API_V2_BASE}${trimmed}`;
  }

  static wpComV1AbsolutePath(relativePath: string): string {
    const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return `${WPCOM_PUBLIC_API_V1_1_BASE}${trimmed}`;
  }

  static wpComV3AbsolutePath(relativePath: string): string {
    const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return `${WPCOM_PUBLIC_API_V3_BASE}${trimmed}`;
  }
}