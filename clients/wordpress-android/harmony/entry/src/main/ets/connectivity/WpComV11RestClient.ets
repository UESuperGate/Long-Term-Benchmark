import { WpHttpTransport } from './WpHttpTransport';
import { WpComAuthProvider } from './WpComAuthProvider';
import { WPCOM_PUBLIC_API_V1_BASE, WPCOM_PUBLIC_API_V1_1_BASE } from './WpNetworkConstants';
import { WpHttpMethod, WpHttpResponse } from './model/WpNetworkTypes';

/** WordPress.com public REST v1 / v1.1 (Jetpack tunnel, remote install). */
export class WpComV11RestClient {
  private readonly transport: WpHttpTransport;

  constructor(transport?: WpHttpTransport) {
    this.transport = transport ?? WpHttpTransport.getShared();
  }

  v11Path(relativePath: string): string {
    const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return `${WPCOM_PUBLIC_API_V1_1_BASE}${trimmed}`;
  }

  v1Path(relativePath: string): string {
    const trimmed = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return `${WPCOM_PUBLIC_API_V1_BASE}${trimmed}`;
  }

  async getV11(path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    return await this.transport.execute({
      method: WpHttpMethod.GET,
      url: this.v11Path(path),
      query,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    });
  }

  async postV11(path: string, body: string | Object, query?: Record<string, string>): Promise<WpHttpResponse> {
    return await this.transport.execute({
      method: WpHttpMethod.POST,
      url: this.v11Path(path),
      query,
      body,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true,
      maxRetries: 0
    });
  }

  async postV1(path: string, body: string | Object, query?: Record<string, string>): Promise<WpHttpResponse> {
    return await this.transport.execute({
      method: WpHttpMethod.POST,
      url: this.v1Path(path),
      query,
      body,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true,
      maxRetries: 0
    });
  }
}

export const wpComV11RestClient: WpComV11RestClient = new WpComV11RestClient();