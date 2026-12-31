import { deviceInfo } from '@kit.BasicServicesKit';
import { SignalStore } from '../preferences/SignalStore';

export const HTTP_CONNECT_TIMEOUT_MS = 30_000;
export const HTTP_READ_TIMEOUT_MS = 30_000;

export const SYNTHETIC_DEPRECATED_HTTP_CODE = 499;
export const SYNTHETIC_TRANSFER_BLOCK_HTTP_CODE = 555;

export function buildStandardUserAgent(appVersion: string): string {
  const apiLevel = deviceInfo.sdkApiVersion;
  return `Signal-Android/${appVersion} Android/${apiLevel}`;
}

export interface HttpRequestContext {
  url: string;
  headers: Record<string, string>;
}

export type HttpInterceptor = (context: HttpRequestContext, next: () => Promise<HttpRequestContext>) => Promise<HttpRequestContext>;

export function userAgentInterceptor(userAgent: string): HttpInterceptor {
  return async (context, next) => {
    context.headers['User-Agent'] = userAgent;
    return next();
  };
}

export function deprecatedClientPreventionInterceptor(): HttpInterceptor {
  return async (context, next) => {
    if (SignalStore.get().misc.isClientDeprecated) {
      throw new Error(`Synthetic HTTP ${SYNTHETIC_DEPRECATED_HTTP_CODE}`);
    }
    return next();
  };
}

export function deviceTransferBlockingInterceptor(): HttpInterceptor {
  return async (context, next) => {
    if (SignalStore.get().misc.isOldDeviceTransferLocked()) {
      throw new Error(`Synthetic HTTP ${SYNTHETIC_TRANSFER_BLOCK_HTTP_CODE}`);
    }
    return next();
  };
}

export function storageServiceSizeLoggingInterceptor(): HttpInterceptor {
  return async (context, next) => {
    if (context.url.includes('/storage/')) {
      console.info(`[StorageService] request ${context.url}`);
    }
    return next();
  };
}

export function remoteDeprecationDetectorInterceptor(signalUrl: string): HttpInterceptor {
  return async (context, next) => {
    const proceeded = await next();
    if (context.url.startsWith(signalUrl) && proceeded.headers['x-signal-deprecated'] === '1') {
      SignalStore.get().misc.isClientDeprecated = true;
    }
    return proceeded;
  };
}

export function composeInterceptors(interceptors: HttpInterceptor[], initial: HttpRequestContext): Promise<HttpRequestContext> {
  let index = 0;
  const dispatch = (): Promise<HttpRequestContext> => {
    if (index >= interceptors.length) {
      return Promise.resolve(initial);
    }
    const interceptor = interceptors[index++];
    return interceptor(initial, dispatch);
  };
  return dispatch();
}