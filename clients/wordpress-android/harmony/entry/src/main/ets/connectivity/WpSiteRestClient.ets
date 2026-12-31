import { SiteRecord } from '../persistence/model/SiteRecord';
import { WpHttpTransport } from './WpHttpTransport';
import { wpApiClientRegistry } from './WpApiClientRegistry';
import { WpApiClientKind } from './WpApiRootResolver';
import { WpComRestClient } from './WpComRestClient';
import { WpHttpMethod, WpHttpResponse } from './model/WpNetworkTypes';
import { WpApiRootResolver } from './WpApiRootResolver';

function joinUrl(root: string, relative: string): string {
  const base = root.endsWith('/') ? root.substring(0, root.length - 1) : root;
  const path = relative.startsWith('/') ? relative : `/${relative}`;
  if (relative.startsWith('http://') || relative.startsWith('https://')) {
    return relative;
  }
  return `${base}${path}`;
}

/** Site-scoped WP v2 REST (WP.com proxy path or self-hosted wp-json/wp/v2). */
export class WpSiteRestClient {
  private readonly transport: WpHttpTransport;
  private readonly wpCom: WpComRestClient;

  constructor(transport?: WpHttpTransport) {
    this.transport = transport ?? WpHttpTransport.getShared();
    this.wpCom = new WpComRestClient(this.transport);
  }

  /** Legacy path helper (`wp/v2/...` or bare segment). */
  async get(site: SiteRecord, relativePath: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    const trimmed = relativePath.replace(/^wp\/v2\//, '').replace(/^\//, '');
    return this.getV2(site, trimmed, query);
  }

  /** Legacy path helper (`wp/v2/...` or bare segment). */
  async post(site: SiteRecord, relativePath: string, body: string | Object, query?: Record<string, string>):
    Promise<WpHttpResponse> {
    const trimmed = relativePath.replace(/^wp\/v2\//, '').replace(/^\//, '');
    return this.postV2(site, trimmed, body, query);
  }

  async getV2(site: SiteRecord, relativePath: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    const client = wpApiClientRegistry.getClient(site);
    if (client.kind === WpApiClientKind.WPCOM_REST) {
      const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
      return await this.wpCom.getV2(`sites/${site.siteId}/${trimmed}`, query);
    }
    const url = joinUrl(client.apiRootUrl, `/wp/v2/${relativePath.startsWith('/') ? relativePath.substring(1) : relativePath}`);
    return await this.transport.execute({
      method: WpHttpMethod.GET,
      url,
      query,
      auth: client.resolveAuth(),
      attachLocale: false
    });
  }

  async postV2(site: SiteRecord, relativePath: string, body: string | Object, query?: Record<string, string>):
    Promise<WpHttpResponse> {
    const client = wpApiClientRegistry.getClient(site);
    if (client.kind === WpApiClientKind.WPCOM_REST) {
      const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
      return await this.wpCom.postV2(`sites/${site.siteId}/${trimmed}`, body, query);
    }
    const url = joinUrl(client.apiRootUrl, `/wp/v2/${relativePath.startsWith('/') ? relativePath.substring(1) : relativePath}`);
    return await this.transport.execute({
      method: WpHttpMethod.POST,
      url,
      query,
      body,
      auth: client.resolveAuth(),
      attachLocale: false,
      maxRetries: 0
    });
  }

  async deleteV2(site: SiteRecord, relativePath: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    const client = wpApiClientRegistry.getClient(site);
    if (client.kind === WpApiClientKind.WPCOM_REST) {
      const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
      const url = WpApiRootResolver.wpComV2AbsolutePath(`sites/${site.siteId}/${trimmed}`);
      return await this.transport.execute({
        method: WpHttpMethod.DELETE,
        url,
        query,
        auth: client.resolveAuth(),
        attachLocale: true,
        maxRetries: 0
      });
    }
    const url = joinUrl(client.apiRootUrl, `/wp/v2/${relativePath.startsWith('/') ? relativePath.substring(1) : relativePath}`);
    return await this.transport.execute({
      method: WpHttpMethod.DELETE,
      url,
      query,
      auth: client.resolveAuth(),
      attachLocale: false,
      maxRetries: 0
    });
  }

  resolveRestRoot(site: SiteRecord): string {
    const client = wpApiClientRegistry.getClient(site);
    return client.apiRootUrl;
  }
}

export const wpSiteRestClient: WpSiteRestClient = new WpSiteRestClient();