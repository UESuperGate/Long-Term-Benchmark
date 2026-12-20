// Ported from org.wikipedia.activitytab.*
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).
import { LibraryState } from './WikiModel';

export interface ActivityTabCustomization {
  showReadingHistory: boolean;
  showEditingInsights: boolean;
  showTimeline: boolean;
  showDonationModule: boolean;
}

export interface TimelineEntrySummary {
  source: 'history' | 'saved' | 'contribution';
  title: string;
  language: string;
  timestampMs: number;
  dayKey: string;
}

export interface EditingInsightsSummary {
  totalEdits: number;
  articlesRead: number;
  totalReadingSeconds: number;
  savedCount: number;
}

export function defaultActivityTabCustomization(): ActivityTabCustomization {
  return {
    showReadingHistory: true,
    showEditingInsights: true,
    showTimeline: true,
    showDonationModule: true,
  };
}

export function buildEditingInsights(state: LibraryState, totalEdits: number = 0): EditingInsightsSummary {
  const uniqueTitles = new Set<string>();
  state.history.forEach((h) => uniqueTitles.add(h.page.language + ':' + h.page.title));
  let totalReadingSeconds = 0;
  if (state.pageReadingSeconds) {
    Object.keys(state.pageReadingSeconds).forEach((k: string) => {
      totalReadingSeconds += state.pageReadingSeconds ? (state.pageReadingSeconds[k] || 0) : 0;
    });
  }
  return {
    totalEdits,
    articlesRead: uniqueTitles.size,
    totalReadingSeconds,
    savedCount: state.saved.length,
  };
}

export function buildTimelineSummaries(
  state: LibraryState,
  customization: ActivityTabCustomization = defaultActivityTabCustomization()
): TimelineEntrySummary[] {
  if (!customization.showTimeline) {
    return [];
  }
  const items: TimelineEntrySummary[] = [];
  if (customization.showReadingHistory) {
    state.history.forEach((entry) => {
      const ts = entry.visited || 0;
      items.push({
        source: 'history',
        title: entry.page.title,
        language: entry.page.language,
        timestampMs: ts,
        dayKey: new Date(ts).toISOString().slice(0, 10),
      });
    });
  }
  state.saved.forEach((entry) => {
    const ts = entry.modified || entry.added || 0;
    items.push({
      source: 'saved',
      title: entry.page.title,
      language: entry.page.language,
      timestampMs: ts,
      dayKey: new Date(ts).toISOString().slice(0, 10),
    });
  });
  return items.sort((a: TimelineEntrySummary, b: TimelineEntrySummary) => b.timestampMs - a.timestampMs);
}
