// Ported from org.wordpress.android.{application_root, designsystem, ui.utils, usecase, ui.deeplinks}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export type AppLifecyclePhase = 'created' | 'foreground' | 'background';

export interface DesignSystemPalette {
  background: string;
  surface: string;
  primaryText: string;
  secondaryText: string;
  accentBlue: string;
  dangerRed: string;
  successGreen: string;
}

export function wordPressPalette(dark: boolean): DesignSystemPalette {
  if (dark) {
    return {
      background: '#101517',
      surface: '#1D2327',
      primaryText: '#F0F0F1',
      secondaryText: '#A7AAAD',
      accentBlue: '#3858E9',
      dangerRed: '#F86368',
      successGreen: '#00A32A',
    };
  }
  return {
    background: '#FFFFFF',
    surface: '#F6F7F7',
    primaryText: '#1D2327',
    secondaryText: '#646970',
    accentBlue: '#2271B1',
    dangerRed: '#D63638',
    successGreen: '#008A20',
  };
}

export type DeepLinkRouteKind = 'post' | 'pages' | 'stats' | 'reader' | 'notifications' | 'unknown';

export interface DeepLinkTarget {
  kind: DeepLinkRouteKind;
  siteId: string;
  postId: string;
  rawUri: string;
}

export function parseWordPressDeepLink(uri: string): DeepLinkTarget {
  const clean = uri.trim();
  if (!clean.toLowerCase().startsWith('wordpress://')) {
    return { kind: 'unknown', siteId: '', postId: '', rawUri: clean };
  }
  const rest = clean.slice('wordpress://'.length);
  const parts = rest.split('?');
  const host = parts[0].replace(/\/+$/, '').toLowerCase();
  const params: Record<string, string> = {};
  if (parts.length > 1) {
    parts[1].split('&').forEach((pair: string) => {
      const idx = pair.indexOf('=');
      if (idx > 0) {
        params[decodeURIComponent(pair.slice(0, idx))] = decodeURIComponent(pair.slice(idx + 1));
      }
    });
  }
  const siteId = params['blogId'] || params['siteId'] || '';
  const postId = params['postId'] || '';
  if (host === 'post' || host === 'viewpost') {
    return { kind: 'post', siteId, postId, rawUri: clean };
  }
  if (host === 'pages') {
    return { kind: 'pages', siteId, postId: '', rawUri: clean };
  }
  if (host === 'stats') {
    return { kind: 'stats', siteId, postId: '', rawUri: clean };
  }
  if (host === 'reader') {
    return { kind: 'reader', siteId, postId, rawUri: clean };
  }
  if (host === 'notifications') {
    return { kind: 'notifications', siteId, postId: '', rawUri: clean };
  }
  return { kind: 'unknown', siteId, postId, rawUri: clean };
}

export class UiStringUtils {
  static truncate(text: string, maxLength: number): string {
    if (maxLength <= 0 || text.length <= maxLength) {
      return text;
    }
    return text.slice(0, Math.max(0, maxLength - 1)) + '…';
  }

  static slugifyTitle(title: string): string {
    return title
      .trim()
      .toLowerCase()
      .replace(/[^a-z0-9\u4e00-\u9fff]+/g, '-')
      .replace(/^-+|-+$/g, '');
  }
}

export interface UseCaseOutcome<T> {
  ok: boolean;
  data: T | null;
  errorMessage: string;
}

export function successOutcome<T>(data: T): UseCaseOutcome<T> {
  return { ok: true, data, errorMessage: '' };
}

export function failureOutcome<T>(errorMessage: string): UseCaseOutcome<T> {
  return { ok: false, data: null, errorMessage };
}
