// Ported from org.wordpress.android.fluxc.network.* + libs/networking
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export type NetworkErrorKind =
  | 'AUTHENTICATION_ERROR'
  | 'AUTHORIZATION_REQUIRED'
  | 'NOT_FOUND'
  | 'RATE_LIMITED'
  | 'SERVER_ERROR'
  | 'NO_NETWORK'
  | 'XMLRPC_ERROR'
  | 'GENERIC_ERROR';

export interface ClassifiedNetworkError {
  kind: NetworkErrorKind;
  statusCode: number;
  retryable: boolean;
  retryAfterMs: number;
  message: string;
}

export function classifyHttpFailure(
  statusCode: number,
  body: string = '',
  retryAfterHeader: string = ''
): ClassifiedNetworkError {
  if (statusCode === 0) {
    return {
      kind: 'NO_NETWORK',
      statusCode,
      retryable: true,
      retryAfterMs: 5_000,
      message: 'Network connection unavailable',
    };
  }
  if (statusCode === 401) {
    return {
      kind: 'AUTHENTICATION_ERROR',
      statusCode,
      retryable: false,
      retryAfterMs: 0,
      message: 'Invalid username or password',
    };
  }
  if (statusCode === 403) {
    return {
      kind: 'AUTHORIZATION_REQUIRED',
      statusCode,
      retryable: false,
      retryAfterMs: 0,
      message: 'Authorization required for this site resource',
    };
  }
  if (statusCode === 404) {
    return {
      kind: 'NOT_FOUND',
      statusCode,
      retryable: false,
      retryAfterMs: 0,
      message: 'Requested WordPress endpoint was not found',
    };
  }
  if (statusCode === 429) {
    const sec = Number(retryAfterHeader.trim());
    const retryAfterMs = Number.isFinite(sec) && sec > 0 ? Math.min(300_000, sec * 1_000) : 30_000;
    return {
      kind: 'RATE_LIMITED',
      statusCode,
      retryable: true,
      retryAfterMs,
      message: 'Too many requests; retry later',
    };
  }
  if (statusCode >= 500) {
    return {
      kind: 'SERVER_ERROR',
      statusCode,
      retryable: true,
      retryAfterMs: 10_000,
      message: 'Site server returned HTTP ' + String(statusCode),
    };
  }
  if (body.includes('<fault>')) {
    return {
      kind: 'XMLRPC_ERROR',
      statusCode,
      retryable: false,
      retryAfterMs: 0,
      message: 'XML-RPC fault response',
    };
  }
  return {
    kind: 'GENERIC_ERROR',
    statusCode,
    retryable: false,
    retryAfterMs: 0,
    message: 'Unexpected response HTTP ' + String(statusCode),
  };
}

export function normalizeBaseUrl(rawUrl: string): string {
  const clean = rawUrl.trim();
  if (!clean) {
    return '';
  }
  const withScheme = /^https?:\/\//i.test(clean) ? clean : 'https://' + clean;
  return withScheme.replace(/\/+$/, '');
}
