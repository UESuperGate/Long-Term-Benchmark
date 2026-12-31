import { http } from '@kit.NetworkKit';
import { appendLocaleQuery } from './WpComLocaleHelper';
import { buildAuthorizationHeader } from './WpHttpAuthHeader';
import {
  HTTP_HEADER_USER_AGENT,
  WP_REST_BACKOFF_MULT,
  WP_REST_MAX_RETRIES_GET,
  WP_REST_TIMEOUT_MS,
  WP_RS_READ_TIMEOUT_MS
} from './WpNetworkConstants';
import {
  WpHttpMethod,
  WpHttpRequestOptions,
  WpHttpResponse,
  WpNetworkError
} from './model/WpNetworkTypes';
import { WpUserAgent } from './WpUserAgent';

function buildUrl(base: string, query?: Record<string, string>): string {
  if (query === undefined || Object.keys(query).length === 0) {
    return base;
  }
  const parts: string[] = [];
  const keys = Object.keys(query);
  for (let i = 0; i < keys.length; i++) {
    const key = keys[i];
    parts.push(`${encodeURIComponent(key)}=${encodeURIComponent(query[key])}`);
  }
  const separator = base.includes('?') ? '&' : '?';
  return `${base}${separator}${parts.join('&')}`;
}

function mapHttpMethod(method: WpHttpMethod): http.RequestMethod {
  switch (method) {
    case WpHttpMethod.POST:
      return http.RequestMethod.POST;
    case WpHttpMethod.PUT:
      return http.RequestMethod.PUT;
    case WpHttpMethod.PATCH:
      return http.RequestMethod.PUT;
    case WpHttpMethod.DELETE:
      return http.RequestMethod.DELETE;
    default:
      return http.RequestMethod.GET;
  }
}

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/** Shared transport for wordpress-rs style clients (single connection pool per process). */
export class WpHttpTransport {
  private static shared: WpHttpTransport | undefined;

  static getShared(): WpHttpTransport {
    if (WpHttpTransport.shared === undefined) {
      WpHttpTransport.shared = new WpHttpTransport();
    }
    return WpHttpTransport.shared;
  }

  async execute(options: WpHttpRequestOptions): Promise<WpHttpResponse> {
    const maxRetries = options.maxRetries ?? (options.method === WpHttpMethod.GET ? WP_REST_MAX_RETRIES_GET : 0);
    let attempt = 0;
    let lastError: WpNetworkError | undefined;
    while (attempt <= maxRetries) {
      try {
        return await this.executeOnce(options);
      } catch (error) {
        lastError = error instanceof WpNetworkError ? error : new WpNetworkError(String(error));
        if (attempt >= maxRetries || lastError.isAuthFailure) {
          throw lastError;
        }
        const delay = WP_REST_TIMEOUT_MS * Math.pow(WP_REST_BACKOFF_MULT, attempt);
        await sleep(delay);
        attempt++;
      }
    }
    throw lastError ?? new WpNetworkError('Request failed');
  }

  private async executeOnce(options: WpHttpRequestOptions): Promise<WpHttpResponse> {
    let query = options.query;
    if (options.attachLocale === true) {
      query = appendLocaleQuery(options.url, query);
    }
    const url = buildUrl(options.url, query);
    const header: Record<string, string> = {};
    header[HTTP_HEADER_USER_AGENT] = WpUserAgent.getApiUserAgent();
    const authHeader = buildAuthorizationHeader(options.auth);
    const authKeys = Object.keys(authHeader);
    for (let i = 0; i < authKeys.length; i++) {
      const k = authKeys[i];
      header[k] = authHeader[k];
    }
    if (options.headers !== undefined) {
      const extraKeys = Object.keys(options.headers);
      for (let i = 0; i < extraKeys.length; i++) {
        const k = extraKeys[i];
        header[k] = options.headers[k];
      }
    }

    const client = http.createHttp();
    const connectTimeout = options.timeoutMs ?? WP_REST_TIMEOUT_MS;
    const readTimeout = WP_RS_READ_TIMEOUT_MS;
    try {
      const result = await client.request(url, {
        method: mapHttpMethod(options.method),
        header,
        extraData: options.body,
        connectTimeout,
        readTimeout,
        expectDataType: http.HttpDataType.STRING
      });
      const statusCode = result.responseCode;
      const body = typeof result.result === 'string' ? result.result : JSON.stringify(result.result);
      const responseHeaders: Record<string, string> = {};
      if (result.header !== undefined) {
        const headerKeys = Object.keys(result.header);
        for (let i = 0; i < headerKeys.length; i++) {
          const hk = headerKeys[i];
          responseHeaders[hk] = String(result.header[hk]);
        }
      }
      if (statusCode === 401 || statusCode === 403) {
        throw new WpNetworkError(`HTTP ${statusCode}`, statusCode, true);
      }
      if (statusCode < 200 || statusCode >= 300) {
        throw new WpNetworkError(`HTTP ${statusCode}`, statusCode, false);
      }
      return { statusCode, code: statusCode, body, headers: responseHeaders };
    } finally {
      client.destroy();
    }
  }
}