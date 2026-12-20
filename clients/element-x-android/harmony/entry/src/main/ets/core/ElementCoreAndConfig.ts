// Ported from io.element.android.{app, appconfig, appnav, libraries.core, libraries.featureflag, services.*}
// Source boundary: Element X Android v0.5.0 (5a2d19f7f25f470dc0b2a80b1aca2f2f8700f7a6).

export type ElementFeatureFlagKey =
  | 'feature_polls'
  | 'feature_pin_lock'
  | 'feature_location_sharing'
  | 'feature_voice_messages'
  | 'feature_room_directory'
  | 'feature.qr_code_login'
  | 'feature_threads';

export interface ElementAppConfig {
  applicationId: string;
  versionName: string;
  defaultHomeserverUrl: string;
  slidingSyncFallbackRequired: boolean;
  pushDistributorKind: 'hms' | 'fcm' | 'none';
}

export class ElementFeatureFlags {
  private flags: Record<string, boolean> = {
    feature_polls: true,
    feature_pin_lock: true,
    feature_location_sharing: true,
    feature_voice_messages: true,
    feature_room_directory: true,
    // Both frozen 26.05.0 and 26.08.2 expose QR login as an opt-in experiment.
    'feature.qr_code_login': false,
    feature_threads: false,
  };

  isEnabled(key: ElementFeatureFlagKey): boolean {
    return Object.prototype.hasOwnProperty.call(this.flags, key) ? this.flags[key] : false;
  }

  setEnabled(key: ElementFeatureFlagKey, enabled: boolean): void {
    this.flags[key] = enabled;
  }
}

export type AppNavRoute = 'onboarding' | 'login' | 'rooms' | 'timeline' | 'room_details' | 'preferences' | 'lockscreen';

export class AppNavStateCoordinator {
  private stack: AppNavRoute[] = ['onboarding'];

  current(): AppNavRoute {
    return this.stack[this.stack.length - 1];
  }

  navigate(route: AppNavRoute): void {
    if (this.current() !== route) {
      this.stack.push(route);
    }
  }

  pop(): AppNavRoute {
    if (this.stack.length > 1) {
      this.stack.pop();
    }
    return this.current();
  }

  depth(): number {
    return this.stack.length;
  }
}

export interface ClassifiedAppError {
  kind: 'network' | 'auth' | 'crypto' | 'rate_limit' | 'unknown';
  message: string;
  recoverable: boolean;
}

export function classifyMatrixAppError(rawError: string): ClassifiedAppError {
  const lower = rawError.toLowerCase();
  if (lower.includes('429') || lower.includes('limit_exceeded')) {
    return { kind: 'rate_limit', message: rawError, recoverable: true };
  }
  if (lower.includes('m_forbidden') || lower.includes('m_unknown_token') || lower.includes('unauthorized')) {
    return { kind: 'auth', message: rawError, recoverable: false };
  }
  if (lower.includes('decrypt') || lower.includes('megolm') || lower.includes('olm')) {
    return { kind: 'crypto', message: rawError, recoverable: true };
  }
  if (lower.includes('timeout') || lower.includes('network') || lower.includes('connect')) {
    return { kind: 'network', message: rawError, recoverable: true };
  }
  return { kind: 'unknown', message: rawError, recoverable: true };
}

export function defaultElementAppConfig(): ElementAppConfig {
  return {
    applicationId: 'io.element.x.harmony.baseline',
    versionName: '0.5.0-harmony',
    defaultHomeserverUrl: 'https://matrix.org',
    slidingSyncFallbackRequired: true,
    pushDistributorKind: 'hms',
  };
}
