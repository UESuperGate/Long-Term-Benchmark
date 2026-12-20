// Ported from org.wordpress.android.{WordPress, ui.jetpack, ui.jetpackoverlay, ui.jetpackplugininstall, util, viewmodel, viewmodel.helpers}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export type JetpackFeatureOverlayKind = 'stats' | 'notifications' | 'reader' | 'backup';

export interface JetpackPluginInstallState {
  siteId: number;
  installing: boolean;
  installed: boolean;
  errorMessage: string;
}

export function shouldShowJetpackOverlay(isWordPressApp: boolean, alreadyShown: boolean): boolean {
  return isWordPressApp && !alreadyShown;
}

export function initialJetpackInstallState(siteId: number): JetpackPluginInstallState {
  return { siteId, installing: false, installed: false, errorMessage: '' };
}

export class WordPressUtilHelpers {
  static formatRelativeDay(timestampMs: number, nowMs: number = Date.now()): string {
    const diffDays = Math.floor((nowMs - timestampMs) / (24 * 60 * 60 * 1000));
    if (diffDays <= 0) {
      return 'Today';
    }
    if (diffDays === 1) {
      return 'Yesterday';
    }
    return String(diffDays) + ' days ago';
  }

  static isValidHttpUrl(url: string): boolean {
    return /^https?:\/\/[^\s/$.?#].[^\s]*$/i.test(url.trim());
  }
}

export interface ScopedViewModelState {
  scopeKey: string;
  active: boolean;
  errorText: string;
}

export function createScopedViewModelState(scopeKey: string): ScopedViewModelState {
  return { scopeKey: scopeKey.trim(), active: true, errorText: '' };
}
