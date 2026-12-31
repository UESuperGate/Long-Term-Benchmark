import { WpHttpTransport } from './WpHttpTransport';
import { WpComAuthProvider } from './WpComAuthProvider';
import { WPCOM_PUBLIC_API_V1_2_BASE } from './WpNetworkConstants';
import { WpHttpMethod, WpHttpResponse } from './model/WpNetworkTypes';

/** WordPress.com public REST v1.2 — site plugins install/configure. PluginRestClient.java */
export class WpComV12RestClient {
  private readonly transport: WpHttpTransport;

  constructor(transport?: WpHttpTransport) {
    this.transport = transport ?? WpHttpTransport.getShared();
  }

  private v12Path(relativePath: string): string {
    const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return `${WPCOM_PUBLIC_API_V1_2_BASE}${trimmed}`;
  }

  async get(path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    return await this.transport.execute({
      method: WpHttpMethod.GET,
      url: this.v12Path(path),
      query,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    });
  }

  async post(path: string, body?: string | Object, query?: Record<string, string>): Promise<WpHttpResponse> {
    return await this.transport.execute({
      method: WpHttpMethod.POST,
      url: this.v12Path(path),
      query,
      body: body ?? '',
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true,
      maxRetries: 0
    });
  }
}

export const wpComV12RestClient: WpComV12RestClient = new WpComV12RestClient();

export function encodeWpComPluginName(pluginName: string): string {
  return encodeURIComponent(pluginName);
}