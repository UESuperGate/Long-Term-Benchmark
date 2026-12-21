import http from '@ohos.net.http';

export interface HttpGatewayResult {
  ok: boolean;
  statusCode: number;
  body: string;
}

export class TelegramHttpTransport {
  readonly baseUrl: string;

  constructor(baseUrl: string = 'https://api.telegram.local/mtproto') {
    this.baseUrl = baseUrl;
  }

  async postRpc(method: string, payloadJson: string): Promise<HttpGatewayResult> {
    const req = http.createHttp();
    try {
      const res = await req.request(`${this.baseUrl}/${method}`, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json' },
        extraData: payloadJson,
        connectTimeout: 5000,
        readTimeout: 5000,
      });
      return {
        ok: res.responseCode >= 200 && res.responseCode < 300,
        statusCode: res.responseCode,
        body: typeof res.result === 'string' ? res.result : '',
      };
    } catch (_err) {
      return { ok: false, statusCode: 503, body: '' };
    } finally {
      req.destroy();
    }
  }
}
