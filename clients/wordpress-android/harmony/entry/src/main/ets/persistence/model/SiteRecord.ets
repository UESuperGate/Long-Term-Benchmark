/**
 * Subset of FluxC SiteModel fields used across REST clients.
 * libs/fluxc/.../WpApiClientProvider.kt
 */
export interface SiteRecord {
  localId: number;
  siteId: number;
  name: string;
  url: string;
  iconUrl?: string;
  isWpCom: boolean;
  isUsingWpComRestApi: boolean;
  wpApiRestUrl?: string;
  apiRestUsername: string;
  apiRestPassword: string;
}