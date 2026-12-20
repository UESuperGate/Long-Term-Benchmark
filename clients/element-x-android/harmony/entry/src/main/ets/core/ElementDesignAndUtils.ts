// Ported from io.element.android.{libraries.designsystem, libraries.matrixui, libraries.dateformatter, libraries.deeplink, libraries.indicator, libraries.network, libraries.ui-strings, libraries.ui-utils, appicon, features.networkmonitor}
// Source boundary: Element X Android v0.5.0 (5a2d19f7f25f).

export interface ElementColorPalette {
  bgCanvasDefault: string;
  bgSubtleSecondary: string;
  textPrimary: string;
  textSecondary: string;
  accentBrand: string;
  textCritical: string;
}

export function elementPalette(dark: boolean): ElementColorPalette {
  if (dark) {
    return {
      bgCanvasDefault: '#121417',
      bgSubtleSecondary: '#1B1D22',
      textPrimary: '#FFFFFF',
      textSecondary: '#8E929F',
      accentBrand: '#0DBD8B',
      textCritical: '#FF5B55',
    };
  }
  return {
    bgCanvasDefault: '#FFFFFF',
    bgSubtleSecondary: '#F4F6FA',
    textPrimary: '#1B1D22',
    textSecondary: '#6F7682',
    accentBrand: '#0DBD8B',
    textCritical: '#D51928',
  };
}

export interface ElementDeepLinkResult {
  kind: 'room' | 'user' | 'permalink' | 'oidc_callback' | 'unknown';
  identifier: string;
  eventId: string;
}

export function parseElementDeepLink(uri: string): ElementDeepLinkResult {
  const clean = uri.trim();
  if (clean.includes('/#/room/') || clean.includes('/#/')) {
    const hashIdx = clean.indexOf('/#/');
    const frag = clean.slice(hashIdx + 3);
    const parts = frag.split('/').filter((s: string) => s.length > 0);
    if (parts.length >= 2 && (parts[0] === 'room' || parts[0].startsWith('!') || parts[0].startsWith('#'))) {
      const target = parts[0] === 'room' ? parts[1] : parts[0];
      const eventId = parts[0] === 'room' ? (parts[2] || '') : (parts[1] || '');
      return { kind: eventId ? 'permalink' : 'room', identifier: decodeURIComponent(target), eventId: decodeURIComponent(eventId) };
    }
    if (parts.length >= 1 && parts[0].startsWith('@')) {
      return { kind: 'user', identifier: decodeURIComponent(parts[0]), eventId: '' };
    }
  }
  if (clean.includes('code=') && clean.includes('state=')) {
    return { kind: 'oidc_callback', identifier: clean, eventId: '' };
  }
  return { kind: 'unknown', identifier: clean, eventId: '' };
}

export class NetworkReachabilityMonitor {
  private online: boolean = true;

  isOnline(): boolean {
    return this.online;
  }

  setOnline(status: boolean): void {
    this.online = status;
  }
}

export function formatRelativeTimestamp(timestampMs: number, nowMs: number = Date.now()): string {
  const diffSec = Math.max(0, Math.floor((nowMs - timestampMs) / 1000));
  if (diffSec < 60) {
    return 'Just now';
  }
  if (diffSec < 3600) {
    return String(Math.floor(diffSec / 60)) + 'm ago';
  }
  if (diffSec < 86400) {
    return String(Math.floor(diffSec / 3600)) + 'h ago';
  }
  return new Date(timestampMs).toISOString().slice(0, 10);
}

export function userInitials(displayName: string, userId: string): string {
  const src = (displayName.trim() || userId.replace(/^@/, '')).trim();
  if (!src) {
    return '?';
  }
  const words = src.split(/\s+/).filter((w: string) => w.length > 0);
  if (words.length >= 2) {
    return (words[0][0] + words[1][0]).toUpperCase();
  }
  return src.slice(0, 2).toUpperCase();
}
