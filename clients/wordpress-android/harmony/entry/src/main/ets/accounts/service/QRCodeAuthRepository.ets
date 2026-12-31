import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { parseApiError } from './AccountJsonMapper';

export interface QRValidateResult {
  ok: boolean;
  browser?: string;
  location?: string;
  errorKind?: string;
}

export interface QRAuthResult {
  ok: boolean;
  authenticated: boolean;
}

export interface QRDeepLinkTokens {
  data: string;
  token: string;
}

interface QRCodeValidateBody {
  data: string;
  token: string;
}

function parseFragmentParams(fragment: string): Record<string, string> {
  const params: Record<string, string> = {} as Record<string, string>;
  const trimmed = fragment.startsWith('#') ? fragment.substring(1) : fragment;
  if (trimmed.length === 0) {
    return params;
  }
  const pairs = trimmed.split('&');
  for (let i = 0; i < pairs.length; i++) {
    const pair = pairs[i];
    const eq = pair.indexOf('=');
    if (eq <= 0) {
      continue;
    }
    const key = decodeURIComponent(pair.substring(0, eq));
    const value = decodeURIComponent(pair.substring(eq + 1));
    params[key] = value;
  }
  return params;
}

function parseAppsWordPressHost(uri: string): string | undefined {
  const lower = uri.toLowerCase();
  const marker = 'apps.wordpress.com';
  const idx = lower.indexOf(marker);
  if (idx < 0) {
    return undefined;
  }
  const hashIdx = uri.indexOf('#', idx);
  if (hashIdx < 0) {
    return '';
  }
  return uri.substring(hashIdx);
}

export class QRCodeAuthRepository {
  parseDeepLink(uri: string): QRDeepLinkTokens | undefined {
    try {
      const fragment = parseAppsWordPressHost(uri);
      if (fragment === undefined) {
        return undefined;
      }
      const params = parseFragmentParams(fragment);
      const data = params['data'] ?? '';
      const token = params['token'] ?? '';
      if (data.length === 0 || token.length === 0) {
        return undefined;
      }
      const parsed: QRDeepLinkTokens = { data, token };
      return parsed;
    } catch (_e) {
      return undefined;
    }
  }

  parseScannerText(text: string): QRDeepLinkTokens | undefined {
    if (text.includes('apps.wordpress.com')) {
      return this.parseDeepLink(text);
    }
    return undefined;
  }

  async validate(data: string, token: string): Promise<QRValidateResult> {
    const body: QRCodeValidateBody = { data, token };
    const response = await wpComRestClient.postV2('auth/qr-code/validate/', body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      const message = parseApiError(response.body).toLowerCase();
      if (message.includes('expired')) {
        const expired: QRValidateResult = { ok: false, errorKind: 'expired' };
        return expired;
      }
      if (message.includes('not_authorized') || message.includes('authorization')) {
        const authFailed: QRValidateResult = { ok: false, errorKind: 'auth_failed' };
        return authFailed;
      }
      const invalid: QRValidateResult = { ok: false, errorKind: 'invalid' };
      return invalid;
    }
    const json = JSON.parse(response.body) as Record<string, string | boolean>;
    const validated: QRValidateResult = {
      ok: json['success'] === true,
      browser: String(json['browser'] ?? ''),
      location: String(json['location'] ?? '')
    };
    return validated;
  }

  async authenticate(data: string, token: string): Promise<QRAuthResult> {
    const body: QRCodeValidateBody = { data, token };
    const response = await wpComRestClient.postV2('auth/qr-code/authenticate/', body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      const failed: QRAuthResult = { ok: false, authenticated: false };
      return failed;
    }
    const json = JSON.parse(response.body) as Record<string, boolean>;
    const auth: QRAuthResult = { ok: true, authenticated: json['authenticated'] === true };
    return auth;
  }
}

export const qrCodeAuthRepository: QRCodeAuthRepository = new QRCodeAuthRepository();