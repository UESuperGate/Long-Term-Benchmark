import { HTTP_HEADER_AUTHORIZATION } from './WpNetworkConstants';
import { WpAuthenticationKind, WpRequestAuth } from './model/WpNetworkTypes';
import { buffer } from '@kit.ArkTS';
import { util } from '@kit.ArkTS';

/**
 * OAuthAuthenticator sends Bearer even when token is empty string.
 * WordPress-Android/networking/OAuthAuthenticator.java:17
 */
export function buildAuthorizationHeader(auth?: WpRequestAuth): Record<string, string> {
  if (auth === undefined || auth.kind === WpAuthenticationKind.NONE) {
    return {};
  }
  if (auth.kind === WpAuthenticationKind.BEARER) {
    const token = auth.bearer?.token ?? '';
    const headers: Record<string, string> = {};
    headers[HTTP_HEADER_AUTHORIZATION] = `Bearer ${token}`;
    return headers;
  }
  if (auth.kind === WpAuthenticationKind.BASIC && auth.basic !== undefined) {
    const raw = `${auth.basic.username}:${auth.basic.password}`;
    const bytes = buffer.from(raw, 'utf-8').buffer;
    const encoded = new util.Base64Helper().encodeToStringSync(new Uint8Array(bytes));
    const headers: Record<string, string> = {};
    headers[HTTP_HEADER_AUTHORIZATION] = `Basic ${encoded}`;
    return headers;
  }
  return {};
}