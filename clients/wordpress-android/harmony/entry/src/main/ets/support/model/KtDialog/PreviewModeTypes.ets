/** Mirrors org.wordpress.android.ui.PreviewMode (PreviewMode.kt). */
export type PreviewModeKey = 'MOBILE' | 'TABLET' | 'DESKTOP';

export const PREVIEW_MODE_ORDER: PreviewModeKey[] = ['MOBILE', 'TABLET', 'DESKTOP'];

export function previewModeLabel(mode: PreviewModeKey): Resource {
  if (mode === 'TABLET') {
    return $r('app.string.web_preview_tablet');
  }
  if (mode === 'DESKTOP') {
    return $r('app.string.web_preview_desktop');
  }
  return $r('app.string.web_preview_mobile');
}

/** Android PreviewMode.previewWidth (logical px for WebView layout). */
export function previewModePreviewWidth(mode: PreviewModeKey): number {
  if (mode === 'TABLET') {
    return 800;
  }
  if (mode === 'DESKTOP') {
    return 1200;
  }
  return 400;
}