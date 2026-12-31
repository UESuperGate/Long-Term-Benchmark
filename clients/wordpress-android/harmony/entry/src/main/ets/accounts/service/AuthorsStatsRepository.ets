import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';
import { siteListStore } from '../../persistence/SiteListStore';

export interface AuthorStatRow {
  name: string;
  avatar: string;
  views: number;
  previousViews: number;
}

export interface AuthorsSummary {
  totalViews: number;
  totalChange: number;
  totalChangePercent: number;
  periodLabel: string;
}

interface AuthorViewsRow {
  name: string;
  avatar: string;
  views: number;
}

interface PeriodSpec {
  key: string;
  days: number;
  endDate: string;
}

interface AuthorsStatsQuery {
  period: string;
  date: string;
  num: string;
  summarize: string;
}

interface FetchPeriodResult {
  authors: AuthorViewsRow[];
  authError: boolean;
  networkError: boolean;
}

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

function periodDays(period: string): number {
  if (period === 'today') {
    return 1;
  }
  if (period === 'last_7_days') {
    return 7;
  }
  if (period === 'last_30_days') {
    return 30;
  }
  if (period === 'last_12_months') {
    return 365;
  }
  return 7;
}

export interface AuthorsLoadResult {
  authors: AuthorStatRow[];
  summary: AuthorsSummary;
  authError: boolean;
  networkError: boolean;
}

export class AuthorsStatsRepository {
  private cache: Map<string, AuthorStatRow[]> = new Map();

  async load(period: string, customStart?: number, customEnd?: number): Promise<AuthorsLoadResult> {
    if (!AccountSessionStore.isSignedIn()) {
      const emptySummary: AuthorsSummary = {
        totalViews: 0,
        totalChange: 0,
        totalChangePercent: 0,
        periodLabel: period
      };
      const empty: AuthorsLoadResult = {
        authors: [],
        summary: emptySummary,
        authError: false,
        networkError: false
      };
      return empty;
    }
    const sites = await siteListStore.listSites();
    const selectedId = await AccountSessionStore.getSelectedSiteLocalId();
    const site = sites.find((s) => s.localId === selectedId) ?? sites[0];
    if (site === undefined || site.siteId <= 0) {
      const emptySummary: AuthorsSummary = {
        totalViews: 0,
        totalChange: 0,
        totalChangePercent: 0,
        periodLabel: period
      };
      return {
        authors: [],
        summary: emptySummary,
        authError: false,
        networkError: false
      };
    }
    const normalizedPeriod = this.normalizePeriod(period);
    const cacheKey = `${site.siteId}_${normalizedPeriod.key}`;
    const cached = this.cache.get(cacheKey);
    if (cached !== undefined) {
      return {
        authors: cached,
        summary: this.summarize(cached),
        authError: false,
        networkError: false
      };
    }
    const current = await this.fetchPeriod(site.siteId, normalizedPeriod);
    const previous = await this.fetchPeriod(site.siteId, normalizedPeriod, true);
    if (current.authError) {
      return { authors: [], summary: this.summarize([]), authError: true, networkError: false };
    }
    if (current.networkError) {
      return { authors: [], summary: this.summarize([]), authError: false, networkError: true };
    }
    const merged = this.mergeAuthors(current.authors, previous.authors);
    if (!previous.networkError && !previous.authError) {
      this.cache.set(cacheKey, merged);
    }
    return {
      authors: merged,
      summary: this.summarize(merged),
      authError: false,
      networkError: false
    };
  }

  private normalizePeriod(period: string): PeriodSpec {
    const today = new Date();
    const end = today.toISOString().substring(0, 10);
    const days = periodDays(period);
    const spec: PeriodSpec = { key: period, days: days, endDate: end };
    return spec;
  }

  private async fetchPeriod(siteId: number, period: PeriodSpec, previous: boolean = false): Promise<FetchPeriodResult> {
    const date = period.endDate;
    const query = stringQuery();
    query.period = 'day';
    query.date = date;
    query.num = String(period.days);
    query.summarize = 'true';
    try {
      const response = await wpComRestClient.getV1(`sites/${siteId}/stats/top-authors/`, query);
      if (response.statusCode === 401 || response.statusCode === 403) {
        return { authors: [], authError: true, networkError: false };
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return { authors: [], authError: false, networkError: true };
      }
      const json = JSON.parse(response.body) as Record<string, Record<string, Record<string, Array<Record<string, Object>>>>>;
      const rows = json['data']?.['summary']?.['authors'] ?? [];
      const authors: AuthorViewsRow[] = [];
      for (let i = 0; i < rows.length; i++) {
        const row = rows[i];
        const author: AuthorViewsRow = {
          name: String(row['name'] ?? ''),
          avatar: String(row['avatar'] ?? ''),
          views: Number(row['views'] ?? 0)
        };
        authors.push(author);
      }
      return { authors: authors, authError: false, networkError: false };
    } catch (_e) {
      return { authors: [], authError: false, networkError: true };
    }
  }

  private mergeAuthors(current: AuthorViewsRow[], previous: AuthorViewsRow[]): AuthorStatRow[] {
    const prevMap: Map<string, number> = new Map();
    for (let i = 0; i < previous.length; i++) {
      prevMap.set(previous[i].name, previous[i].views);
    }
    const out: AuthorStatRow[] = [];
    for (let i = 0; i < current.length; i++) {
      const row = current[i];
      const merged: AuthorStatRow = {
        name: row.name,
        avatar: row.avatar,
        views: row.views,
        previousViews: prevMap.get(row.name) ?? 0
      };
      out.push(merged);
    }
    return out;
  }

  private summarize(rows: AuthorStatRow[]): AuthorsSummary {
    let total = 0;
    let prevTotal = 0;
    for (let i = 0; i < rows.length; i++) {
      total += rows[i].views;
      prevTotal += rows[i].previousViews;
    }
    const change = total - prevTotal;
    let percent = 0;
    if (prevTotal > 0) {
      percent = (change / prevTotal) * 100;
    } else if (total > 0) {
      percent = 100;
    }
    const summary: AuthorsSummary = {
      totalViews: total,
      totalChange: change,
      totalChangePercent: percent,
      periodLabel: ''
    };
    return summary;
  }
}

export const authorsStatsRepository: AuthorsStatsRepository = new AuthorsStatsRepository();