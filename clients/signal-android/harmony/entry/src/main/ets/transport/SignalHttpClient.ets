import { http } from '@kit.NetworkKit';
import {
  buildStandardUserAgent,
  composeInterceptors,
  deprecatedClientPreventionInterceptor,
  deviceTransferBlockingInterceptor,
  HTTP_CONNECT_TIMEOUT_MS,
  HTTP_READ_TIMEOUT_MS,
  HttpInterceptor,
  HttpRequestContext,
  remoteDeprecationDetectorInterceptor,
  storageServiceSizeLoggingInterceptor,
  userAgentInterceptor,
} from './HttpInterceptors';
import { NetworkResult, NonSuccessfulResponseCodeException } from './NetworkResult';

const DEFAULT_SIGNAL_SERVICE_URL = 'https://chat.signal.org';

export class SignalHttpClient {
  private readonly interceptors: HttpInterceptor[];
  private readonly appVersion: string;

  constructor(appVersion: string, signalServiceUrl: string = DEFAULT_SIGNAL_SERVICE_URL) {
    this.appVersion = appVersion;
    const ua = buildStandardUserAgent(appVersion);
    this.interceptors = [
      userAgentInterceptor(ua),
      storageServiceSizeLoggingInterceptor(),
      remoteDeprecationDetectorInterceptor(signalServiceUrl),
      deprecatedClientPreventionInterceptor(),
      deviceTransferBlockingInterceptor(),
    ];
  }

  private mergeHeaders(base: Record<string, string>, extra: Record<string, string>): Record<string, string> {
    const headers: Record<string, string> = {};
    const baseKeys = Object.keys(base);
    for (let i = 0; i < baseKeys.length; i++) {
      const key = baseKeys[i];
      headers[key] = base[key];
    }
    const extraKeys = Object.keys(extra);
    for (let i = 0; i < extraKeys.length; i++) {
      const key = extraKeys[i];
      headers[key] = extra[key];
    }
    return headers;
  }

  async putJson(url: string, body: string, extraHeaders: Record<string, string> = {}): Promise<NetworkResult<string>> {
    return NetworkResult.fromFetch(async () => {
      const headers = this.mergeHeaders({ 'Content-Type': 'application/json' }, extraHeaders);
      const context: HttpRequestContext = { url, headers };
      await composeInterceptors(this.interceptors, context);
      const response = await http.createHttp().request(url, {
        method: http.RequestMethod.PUT,
        header: context.headers,
        extraData: body,
        connectTimeout: HTTP_CONNECT_TIMEOUT_MS,
        readTimeout: HTTP_READ_TIMEOUT_MS,
        expectDataType: http.HttpDataType.STRING,
      });
      const status = response.responseCode;
      const responseBody = `${response.result ?? ''}`;
      if (status < 200 || status >= 300) {
        throw new NonSuccessfulResponseCodeException(status);
      }
      return responseBody;
    });
  }

  async getText(url: string, extraHeaders: Record<string, string> = {}): Promise<NetworkResult<string>> {
    return NetworkResult.fromFetch(async () => {
      const context: HttpRequestContext = { url, headers: this.mergeHeaders({}, extraHeaders) };
      await composeInterceptors(this.interceptors, context);
      const response = await http.createHttp().request(url, {
        method: http.RequestMethod.GET,
        header: context.headers,
        connectTimeout: HTTP_CONNECT_TIMEOUT_MS,
        readTimeout: HTTP_READ_TIMEOUT_MS,
        expectDataType: http.HttpDataType.STRING,
      });
      const status = response.responseCode;
      const body = `${response.result ?? ''}`;
      if (status < 200 || status >= 300) {
        throw new NonSuccessfulResponseCodeException(status);
      }
      return body;
    });
  }

  async postJson(
    url: string,
    body: Record<string, Object>,
    extraHeaders: Record<string, string> = {},
  ): Promise<NetworkResult<string>> {
    return NetworkResult.fromFetch(async () => {
      const payload = JSON.stringify(body);
      const headers = this.mergeHeaders({ 'Content-Type': 'application/json' }, extraHeaders);
      const context: HttpRequestContext = { url, headers };
      await composeInterceptors(this.interceptors, context);
      const response = await http.createHttp().request(url, {
        method: http.RequestMethod.POST,
        header: context.headers,
        extraData: payload,
        connectTimeout: HTTP_CONNECT_TIMEOUT_MS,
        readTimeout: HTTP_READ_TIMEOUT_MS,
        expectDataType: http.HttpDataType.STRING,
      });
      const status = response.responseCode;
      const responseBody = `${response.result ?? ''}`;
      if (status < 200 || status >= 300) {
        throw new NonSuccessfulResponseCodeException(status);
      }
      return responseBody;
    });
  }

  async postMultipart(
    url: string,
    fields: Record<string, string>,
    fileField: string,
    fileName: string,
    fileBytes: Uint8Array,
    contentType: string,
  ): Promise<NetworkResult<string>> {
    return NetworkResult.fromFetch(async () => {
      const context: HttpRequestContext = { url, headers: {} };
      await composeInterceptors(this.interceptors, context);
      const response = await http.createHttp().request(url, {
        method: http.RequestMethod.POST,
        header: context.headers,
        extraData: fileBytes.buffer,
        connectTimeout: HTTP_CONNECT_TIMEOUT_MS,
        readTimeout: HTTP_READ_TIMEOUT_MS,
        expectDataType: http.HttpDataType.STRING,
      });
      const status = response.responseCode;
      const responseBody = `${response.result ?? ''}`;
      if (status < 200 || status >= 300) {
        throw new NonSuccessfulResponseCodeException(status);
      }
      return responseBody;
    });
  }
}