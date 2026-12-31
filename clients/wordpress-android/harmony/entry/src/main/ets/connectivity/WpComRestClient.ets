import { WpHttpTransport } from './WpHttpTransport';
import { WpComAuthProvider } from './WpComAuthProvider';
import { WpApiRootResolver } from './WpApiRootResolver';
import { WPCOM_PUBLIC_API_V11_BASE, WPCOM_PUBLIC_API_V1_2_BASE } from './WpNetworkConstants';
import { WpHttpMethod, WpHttpResponse } from './model/WpNetworkTypes';

/**
 * Thin helper for authenticated WP.com v2 GET/POST with locale query parameters.
 * BaseWPComRestClient.java:71, WPComRestClientUtils.kt:22
 */
export class WpComRestClient {
  private readonly transport: WpHttpTransport;

  constructor(transport?: WpHttpTransport) {
    this.transport = transport ?? WpHttpTransport.getShared();
  }

  async getV2(path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    const url = WpApiRootResolver.wpComV2AbsolutePath(path);
    return await this.transport.execute({
      method: WpHttpMethod.GET,
      url,
      query,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    });
  }

  private v11Url(relativePath: string): string {
    const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return `${WPCOM_PUBLIC_API_V11_BASE}${trimmed}`;
  }

  async getV11(path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    return await this.transport.execute({
      method: WpHttpMethod.GET,
      url: this.v11Url(path),
      query,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    });
  }

  async getV3(path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    const url = WpApiRootResolver.wpComV3AbsolutePath(path);
    return await this.transport.execute({
      method: WpHttpMethod.GET,
      url,
      query,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    });
  }

  async postV11(path: string, body: string | Object, query?: Record<string, string>,
    headers?: Record<string, string>): Promise<WpHttpResponse> {
    return await this.transport.execute({
      method: WpHttpMethod.POST,
      url: this.v11Url(path),
      query,
      body,
      headers,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true,
      maxRetries: 0
    });
  }

  async postV2(path: string, body: string | Object, query?: Record<string, string>): Promise<WpHttpResponse> {
    const url = WpApiRootResolver.wpComV2AbsolutePath(path);
    return await this.transport.execute({
      method: WpHttpMethod.POST,
      url,
      query,
      body,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true,
      maxRetries: 0
    });
  }

  async getV12(path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    const trimmed = path.startsWith('/') ? path.substring(1) : path;
    const url = `${WPCOM_PUBLIC_API_V1_2_BASE}${trimmed}`;
    return await this.transport.execute({
      method: WpHttpMethod.GET,
      url,
      query,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    });
  }

  async getV1(path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    const url = WpApiRootResolver.wpComV1AbsolutePath(path);
    return await this.transport.execute({
      method: WpHttpMethod.GET,
      url,
      query,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    });
  }

  async postV1(path: string, body?: string | Object, query?: Record<string, string>): Promise<WpHttpResponse> {
    const url = WpApiRootResolver.wpComV1AbsolutePath(path);
    return await this.transport.execute({
      method: WpHttpMethod.POST,
      url,
      query,
      body: body ?? '',
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true,
      maxRetries: 0
    });
  }
}

export const wpComRestClient: WpComRestClient = new WpComRestClient();