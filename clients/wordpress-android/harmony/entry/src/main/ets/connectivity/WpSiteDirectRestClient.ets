import { SiteRecord } from '../persistence/model/SiteRecord';
import { WpApiRootResolver } from './WpApiRootResolver';
import { WpHttpTransport } from './WpHttpTransport';
import {
  WpAuthenticationKind,
  WpBasicCredentials,
  WpHttpMethod,
  WpHttpRequestOptions,
  WpHttpResponse,
  WpRequestAuth
} from './model/WpNetworkTypes';

/**
 * Direct site REST with application-password Basic auth.
 * ApplicationPasswordsViewModel.kt:176-183 — bypasses WP.com proxy.
 */
export class WpSiteDirectRestClient {
  private readonly transport: WpHttpTransport;

  constructor(transport?: WpHttpTransport) {
    this.transport = transport ?? WpHttpTransport.getShared();
  }

  private resolveAuth(site: SiteRecord): WpRequestAuth {
    const basic: WpBasicCredentials = {
      username: site.apiRestUsername,
      password: site.apiRestPassword
    };
    const auth: WpRequestAuth = { kind: WpAuthenticationKind.BASIC, basic };
    return auth;
  }

  private apiRoot(site: SiteRecord): string {
    return WpApiRootResolver.resolveApiRootUrl(site);
  }

  async get(site: SiteRecord, path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    const trimmed = path.startsWith('/') ? path : `/${path}`;
    const options: WpHttpRequestOptions = {
      method: WpHttpMethod.GET,
      url: `${this.apiRoot(site)}${trimmed}`,
      query,
      auth: this.resolveAuth(site)
    };
    return await this.transport.execute(options);
  }

  async post(site: SiteRecord, path: string, body: string | Object, query?: Record<string, string>): Promise<WpHttpResponse> {
    const trimmed = path.startsWith('/') ? path : `/${path}`;
    const postOptions: WpHttpRequestOptions = {
      method: WpHttpMethod.POST,
      url: `${this.apiRoot(site)}${trimmed}`,
      query,
      body,
      auth: this.resolveAuth(site),
      maxRetries: 0
    };
    return await this.transport.execute(postOptions);
  }

  async put(site: SiteRecord, path: string, body: string | Object, query?: Record<string, string>): Promise<WpHttpResponse> {
    const trimmed = path.startsWith('/') ? path : `/${path}`;
    const putOptions: WpHttpRequestOptions = {
      method: WpHttpMethod.PUT,
      url: `${this.apiRoot(site)}${trimmed}`,
      query,
      body,
      auth: this.resolveAuth(site),
      maxRetries: 0
    };
    return await this.transport.execute(putOptions);
  }

  async delete(site: SiteRecord, path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    const trimmed = path.startsWith('/') ? path : `/${path}`;
    const deleteOptions: WpHttpRequestOptions = {
      method: WpHttpMethod.DELETE,
      url: `${this.apiRoot(site)}${trimmed}`,
      query,
      auth: this.resolveAuth(site)
    };
    return await this.transport.execute(deleteOptions);
  }
}

export const wpSiteDirectRestClient: WpSiteDirectRestClient = new WpSiteDirectRestClient();