import { WpHttpTransport } from './WpHttpTransport';
import { WpComAuthProvider } from './WpComAuthProvider';
import { WpHttpMethod, WpHttpResponse } from './model/WpNetworkTypes';

const WPCOM_V11_BASE: string = 'https://public-api.wordpress.com/rest/v1.1/';

export class WpComRestV11Client {
  private readonly transport: WpHttpTransport;

  constructor(transport?: WpHttpTransport) {
    this.transport = transport ?? WpHttpTransport.getShared();
  }

  private absolute(path: string): string {
    const trimmed = path.startsWith('/') ? path.substring(1) : path;
    return `${WPCOM_V11_BASE}${trimmed}`;
  }

  async get(path: string, query?: Record<string, string>): Promise<WpHttpResponse> {
    return await this.transport.execute({
      method: WpHttpMethod.GET,
      url: this.absolute(path),
      query,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true
    });
  }

  async post(path: string, body: string | Object, query?: Record<string, string>): Promise<WpHttpResponse> {
    return await this.transport.execute({
      method: WpHttpMethod.POST,
      url: this.absolute(path),
      query,
      body,
      auth: WpComAuthProvider.resolveAuth(),
      attachLocale: true,
      maxRetries: 0
    });
  }
}

export const wpComRestV11Client: WpComRestV11Client = new WpComRestV11Client();