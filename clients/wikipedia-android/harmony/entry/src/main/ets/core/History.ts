import { Article, HistoryPage, htmlText } from './WikiModel';

export interface HistoryGroup { key: string; label: string; entries: HistoryPage[]; }

// Stored source IDs are shared with the pinned Android HistoryEntry.
export enum HistorySource {
  Search = 1,
  InternalLink = 2,
  ExternalLink = 3,
  History = 4,
  LanguageLink = 6,
  Random = 7,
  Places = 9,
  ReadingList = 11,
  FeedMostRead = 14,
  FeedFeatured = 15,
  News = 16,
  AppShortcutRandom = 20,
  AppShortcutContinueReading = 21,
  OnThisDayCard = 23,
  Category = 36,
}

export function feedHistorySource(kind: string): HistorySource {
  switch (kind) {
    case 'featured': return HistorySource.FeedFeatured;
    case 'popular': return HistorySource.FeedMostRead;
    case 'news': return HistorySource.News;
    case 'onthisday': return HistorySource.OnThisDayCard;
    default: return HistorySource.InternalLink;
  }
}

export function historyTitle(page: Article): string {
  return htmlText(page.displayTitle || '').trim() || page.title;
}

// HistoryEntryWithImageDao filters display titles and groups newest visits by the
// device's local calendar day. Search punctuation is literal, not SQL syntax.
export function historyGroups(entries: HistoryPage[], query: string): HistoryGroup[] {
  const needle = query.trim().normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLocaleLowerCase();
  const groups: HistoryGroup[] = [];
  const sorted = entries.slice().sort((a, b) => b.visited - a.visited);
  for (const entry of sorted) {
    const title = historyTitle(entry.page).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLocaleLowerCase();
    if (!title.includes(needle)) continue;
    const date = new Date(entry.visited);
    const key = date.getFullYear() + '-' + (date.getMonth() + 1) + '-' + date.getDate();
    let group = groups.find((item) => item.key === key);
    if (!group) { group = { key, label: date.toLocaleDateString(), entries: [] }; groups.push(group); }
    group.entries.push(entry);
  }
  return groups;
}
