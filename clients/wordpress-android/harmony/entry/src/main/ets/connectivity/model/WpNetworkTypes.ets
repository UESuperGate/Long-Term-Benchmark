export enum WpHttpMethod {
  GET = 'GET',
  POST = 'POST',
  PUT = 'PUT',
  PATCH = 'PATCH',
  DELETE = 'DELETE'
}

export enum WpAuthenticationKind {
  NONE = 'none',
  BEARER = 'bearer',
  BASIC = 'basic'
}

export interface WpBearerCredentials {
  token: string;
}

export interface WpBasicCredentials {
  username: string;
  password: string;
}

export interface WpRequestAuth {
  kind: WpAuthenticationKind;
  bearer?: WpBearerCredentials;
  basic?: WpBasicCredentials;
}

export interface WpHttpRequestOptions {
  method: WpHttpMethod;
  url: string;
  query?: Record<string, string>;
  headers?: Record<string, string>;
  body?: string | Object;
  auth?: WpRequestAuth;
  attachLocale?: boolean;
  timeoutMs?: number;
  maxRetries?: number;
}

export interface WpHttpResponse {
  statusCode: number;
  /** Alias used by migrated repositories (HTTP status). */
  code: number;
  body: string;
  headers: Record<string, string>;
}

export class WpNetworkError extends Error {
  readonly statusCode?: number;
  readonly isAuthFailure: boolean;

  constructor(message: string, statusCode?: number, isAuthFailure: boolean = false) {
    super(message);
    this.statusCode = statusCode;
    this.isAuthFailure = isAuthFailure;
  }
}