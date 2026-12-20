// Ported from org.wordpress.android.viewmodel.{pages.*, storage.*, wpwebview.*}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

import { Post, PAGE_STATUS_LABELS } from './Content';

export interface PagesTabSummary {
  label: string;
  index: number;
  count: number;
}

export class PagesListViewModel {
  private selectedFilterIndex: number = 0;
  private searchQuery: string = '';

  filterIndex(): number {
    return this.selectedFilterIndex;
  }

  setFilterIndex(index: number): void {
    if (index >= 0 && index < PAGE_STATUS_LABELS.length) {
      this.selectedFilterIndex = index;
    }
  }

  setSearchQuery(query: string): void {
    this.searchQuery = query;
  }

  filterPages(pages: Post[]): Post[] {
    const q = this.searchQuery.trim().toLowerCase();
    if (!q) {
      return pages.slice();
    }
    return pages.filter((p: Post) => (p.title + ' ' + p.content).toLowerCase().includes(q));
  }
}

export interface MediaStorageQuotaSummary {
  usedBytes: number;
  maxBytes: number;
  usedPercent: number;
  nearLimit: boolean;
  formattedSummary: string;
}

export function summarizeMediaStorage(usedBytes: number, maxBytes: number): MediaStorageQuotaSummary {
  const safeUsed = Math.max(0, usedBytes);
  const safeMax = Math.max(1, maxBytes);
  const pct = Math.min(100, Math.round((safeUsed / safeMax) * 100));
  const usedMb = (safeUsed / (1024 * 1024)).toFixed(1);
  const maxMb = (safeMax / (1024 * 1024)).toFixed(1);
  return {
    usedBytes: safeUsed,
    maxBytes: safeMax,
    usedPercent: pct,
    nearLimit: pct >= 85,
    formattedSummary: usedMb + ' MB of ' + maxMb + ' MB (' + String(pct) + '%)',
  };
}

export interface WPWebViewState {
  url: string;
  title: string;
  loading: boolean;
  canGoBack: boolean;
  canGoForward: boolean;
  authenticatedOrigin: string;
  errorMessage: string;
}

export function createWPWebViewState(url: string, authenticatedOrigin: string = ''): WPWebViewState {
  return {
    url: url.trim(),
    title: '',
    loading: url.trim().length > 0,
    canGoBack: false,
    canGoForward: false,
    authenticatedOrigin: authenticatedOrigin.trim(),
    errorMessage: '',
  };
}

export function shouldAttachSessionAuthHeader(targetUrl: string, authenticatedOrigin: string): boolean {
  if (!targetUrl.startsWith('https://') || !authenticatedOrigin.startsWith('https://')) {
    return false;
  }
  const targetHost = targetUrl.replace(/^https:\/\//i, '').split('/')[0].toLowerCase();
  const originHost = authenticatedOrigin.replace(/^https:\/\//i, '').split('/')[0].toLowerCase();
  return targetHost === originHost;
}
