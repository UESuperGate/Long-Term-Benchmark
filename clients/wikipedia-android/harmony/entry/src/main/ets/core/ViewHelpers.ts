// Ported from org.wikipedia.views.*
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).
import { ImageUrlUtil } from './Util';

export interface SearchProgressState {
  loading: boolean;
  query: string;
  resultCount: number;
  errorMessage: string;
}

export interface ErrorEmptyStateModel {
  visible: boolean;
  title: string;
  message: string;
  canRetry: boolean;
  offline: boolean;
}

export interface ImageLoadDecision {
  shouldLoad: boolean;
  url: string;
  dimInDarkMode: boolean;
  isAnimated: boolean;
}

export function formatSearchProgressState(
  loading: boolean,
  query: string,
  resultCount: number,
  errorMessage: string = ''
): SearchProgressState {
  return { loading, query: query.trim(), resultCount: Math.max(0, resultCount), errorMessage };
}

export function formatErrorViewState(errorMessage: string, offline: boolean): ErrorEmptyStateModel {
  const clean = errorMessage.trim();
  if (!clean && !offline) {
    return { visible: false, title: '', message: '', canRetry: false, offline: false };
  }
  return {
    visible: true,
    title: offline ? 'No internet connection' : 'Unable to load content',
    message: clean || (offline ? 'Saved pages remain available offline.' : 'Tap Retry to try again.'),
    canRetry: true,
    offline,
  };
}

export function resolveImageLoadPolicy(
  url: string,
  loadImages: boolean,
  darkTheme: boolean,
  dimImages: boolean,
  preferredWidth: number = 0
): ImageLoadDecision {
  const cleanUrl = url.trim();
  if (!loadImages || !cleanUrl) {
    return { shouldLoad: false, url: '', dimInDarkMode: false, isAnimated: false };
  }
  const sized = preferredWidth > 0 ? ImageUrlUtil.getUrlForPreferredSize(cleanUrl, preferredWidth) : cleanUrl;
  return {
    shouldLoad: true,
    url: sized,
    dimInDarkMode: darkTheme && dimImages,
    isAnimated: ImageUrlUtil.isGif(sized),
  };
}
