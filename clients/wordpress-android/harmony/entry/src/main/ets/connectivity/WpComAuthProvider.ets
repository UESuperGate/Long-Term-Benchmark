import { AccountSessionStore } from '../persistence/AccountSessionStore';
import { WpAuthenticationKind, WpRequestAuth } from './model/WpNetworkTypes';

/**
 * WpComAuthenticationProvider: read bearer token per request; empty token => unauthenticated.
 * WordPress/src/main/java/org/wordpress/android/networking/restapi/WpComAuthenticationProvider.kt:20
 */
export class WpComAuthProvider {
  static resolveAuth(): WpRequestAuth {
    const token = AccountSessionStore.getAccessToken();
    if (token !== undefined && token.length > 0) {
      return {
        kind: WpAuthenticationKind.BEARER,
        bearer: { token }
      };
    }
    return { kind: WpAuthenticationKind.NONE };
  }

  /** wordpress-rs refresh is unsupported for WP.com tokens. */
  static async refresh(): Promise<boolean> {
    return false;
  }

  static resolveSelfHostedBasicAuth(username: string, password: string): WpRequestAuth {
    return {
      kind: WpAuthenticationKind.BASIC,
      basic: { username, password }
    };
  }
}